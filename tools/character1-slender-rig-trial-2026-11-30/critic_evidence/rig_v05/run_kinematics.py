"""Read-only run-style measurements from the frozen v05 export."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB

path = ROOT / 'local_rig/character1-slender-rig-v05.glb'
digest = hashlib.sha256(path.read_bytes()).hexdigest()
assert digest == '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
model = GLB(path)
floor = -0.9519140124320984
ids = {n.get('name'): i for i, n in enumerate(model.j['nodes'])}
animations = {a['name']: i for i, a in enumerate(model.j['animations'])}
duration = model.duration(animations['Run'])
times = np.linspace(0, duration, round(duration*240)+1)
rest = model.globals()
hip_rest = float(rest[ids['Hips'], 1, 3] - floor)
reference = json.loads((ROOT / 'local_rig/repaired_rig_v03_correctives/contact-intent.json').read_text())
intent_match = []
for i, sample in enumerate(reference['Run']['samples']):
    for side, offset in [('L', 0.), ('R', .5)]:
        phase = (i/(len(reference['Run']['samples'])-1) + offset) % 1.
        intent_match.append(bool(sample[side]['stance']) == (phase < .4))
assert all(intent_match), 'Declared stance interval differs from the frozen contact intent.'

rows = []
used = np.unique(model.faces)
boot_ids = {side: used[(model.pos[used, 1] < -.60) & (model.pos[used, 0]*sign > 0)]
            for side, sign in [('L', 1), ('R', -1)]}
surface_rows = []
for index, time in enumerate(times):
    world = model.globals(animations['Run'], float(time))
    hips = world[ids['Hips'], :3, 3]
    chest = world[ids['UpperChest'], :3, 3]
    axis = chest - hips
    row = {'time_s': float(time), 'cycle_phase': float(time/duration),
           'hips_height_m': float(hips[1]-floor),
           'trunk_forward_lean_deg': float(np.degrees(np.arctan2(axis[2], axis[1]))),
           'hips_position': hips.tolist(), 'sides': {}}
    for side, offset in [('L', 0.), ('R', .5)]:
        hip, knee, ankle, toe = [world[ids[name+'.'+side], :3, 3]
                                 for name in ['UpperLeg', 'LowerLeg', 'Foot', 'Toe']]
        upper, lower = hip-knee, ankle-knee
        cosine = np.dot(upper, lower)/(np.linalg.norm(upper)*np.linalg.norm(lower))
        flexion = 180. - np.degrees(np.arccos(np.clip(cosine, -1., 1.)))
        thigh = knee-hip
        phase = (time/duration + offset) % 1.
        row['sides'][side] = {
            'local_phase': float(phase), 'stance_intent': bool(phase < .4),
            'knee_flexion_deg': float(flexion),
            'thigh_forward_from_vertical_down_deg': float(np.degrees(np.arctan2(thigh[2], -thigh[1]))),
            'knee_minus_hip_height_m': float(knee[1]-hip[1]),
            'hip_height_m': float(hip[1]-floor), 'ankle_joint_height_m': float(ankle[1]-floor),
            'hip_to_ankle_distance_m': float(np.linalg.norm(ankle-hip)),
            'upper_segment_length_m': float(np.linalg.norm(upper)),
            'lower_segment_length_m': float(np.linalg.norm(lower)),
            'hip': hip.tolist(), 'knee': knee.tolist(), 'ankle': ankle.tolist(), 'toe_pivot': toe.tolist()}
    rows.append(row)
    if index % 4 == 0:
        positions, _ = model.pose(animations['Run'], float(time))
        surface_rows.append({'time_s': float(time), 'cycle_phase': float(time/duration),
                             'boot_minimum_height_m': {side: float(positions[vertices, 1].min()-floor)
                                                       for side, vertices in boot_ids.items()}})


def extrema(values, selected=None):
    values = np.asarray(values)
    pick = np.arange(len(values)-1) if selected is None else np.flatnonzero(selected)
    low = pick[np.argmin(values[pick])]
    high = pick[np.argmax(values[pick])]
    return {'minimum': float(values[low]), 'minimum_time_s': float(times[low]),
            'maximum': float(values[high]), 'maximum_time_s': float(times[high]),
            'median': float(np.median(values[pick]))}


summary = {'hips_height_m': extrema([r['hips_height_m'] for r in rows]),
           'trunk_forward_lean_deg': extrema([r['trunk_forward_lean_deg'] for r in rows]),
           'sides': {}}
for side in ['L', 'R']:
    values = [r['sides'][side] for r in rows]
    stance = np.array([r['stance_intent'] for r in values])
    stance[-1] = False
    swing = ~np.array([r['stance_intent'] for r in values])
    swing[-1] = False
    summary['sides'][side] = {
        'stance_knee_flexion_deg': extrema([r['knee_flexion_deg'] for r in values], stance),
        'swing_knee_flexion_deg': extrema([r['knee_flexion_deg'] for r in values], swing),
        'thigh_forward_from_vertical_down_deg': extrema([r['thigh_forward_from_vertical_down_deg'] for r in values]),
        'knee_minus_hip_height_m': extrema([r['knee_minus_hip_height_m'] for r in values]),
        'ankle_joint_height_m': extrema([r['ankle_joint_height_m'] for r in values]),
        'segment_lengths_rest_m': [float(np.linalg.norm(rest[ids[a+'.'+side], :3, 3]-rest[ids[b+'.'+side], :3, 3]))
                                   for a,b in [('UpperLeg','LowerLeg'),('LowerLeg','Foot')]],
        'sampled_maximum_actual_boot_clearance_m': max(r['boot_minimum_height_m'][side] for r in surface_rows),
        'sampled_minimum_actual_boot_clearance_m': min(r['boot_minimum_height_m'][side] for r in surface_rows)}
travel = model.globals(animations['RunForward'], duration)[ids['Root'], :3, 3] - model.globals(animations['RunForward'], 0.)[ids['Root'], :3, 3]
summary['forward_root_displacement_m'] = travel.tolist()
summary['mean_forward_speed_m_s'] = float(travel[2]/duration)
record = {'candidate_sha256': digest, 'source_floor_y_m': floor, 'duration_s': duration,
          'rest_hips_height_m': hip_rest, 'kinematic_sample_count': len(rows),
          'kinematic_rate_hz': (len(rows)-1)/duration, 'surface_sample_count': len(surface_rows),
          'stance_definition': 'Per-leg local phase [0,.4), verified against all97 frozen intent samples; opposite leg offset.5.',
          'angle_definition': 'Knee flexion =180deg minus hip-knee-ankle included angle. 0deg is straight. Measured exported joint centers, not a clinical normal-range standard.',
          'boot_region_definition': 'All referenced rest-space vertices below Y=-.60, separated by original X sign. Exact skinned minimum Y against fixed original floor; no frame-height correction.',
          'scope': 'Run kinematics/style diagnosis; not full motion, physical stability, contact/sliding or release approval.',
          'summary': summary, 'kinematic_rows': rows, 'surface_rows': surface_rows}
(HERE/'run-kinematics.json').write_text(json.dumps(record, indent=2)+'\n')

phase = times/duration
plt.rcParams.update({'font.size':10, 'axes.spines.top':False, 'axes.spines.right':False})
fig, axes = plt.subplots(2,2,figsize=(12,8),sharex=True,constrained_layout=True)
fig.suptitle('Frozen v05 run — measured joint centers and actual boot surfaces', fontsize=15)
ax=axes[0,0]
ax.plot(phase, [r['hips_height_m'] for r in rows], color='#386ea8', linewidth=2)
ax.axhline(hip_rest, color='#555555', linestyle='--', label='Rest hips')
ax.set_title('Pelvis height above the fixed floor');ax.set_ylabel('Metres');ax.legend()
for side,color in [('L','#3276b5'),('R','#d15c36')]:
    axes[0,1].plot(phase,[r['sides'][side]['knee_flexion_deg'] for r in rows],color=color,label=side,linewidth=2)
    axes[1,0].plot(phase,[r['sides'][side]['thigh_forward_from_vertical_down_deg'] for r in rows],color=color,label=side,linewidth=2)
    axes[1,1].plot([r['cycle_phase'] for r in surface_rows],[r['boot_minimum_height_m'][side] for r in surface_rows],color=color,label=side,linewidth=2)
axes[0,1].set_title('Knee flexion (0° = straight)');axes[0,1].set_ylabel('Degrees');axes[0,1].legend()
axes[1,0].set_title('Thigh angle from vertical down');axes[1,0].set_ylabel('Degrees');axes[1,0].axhline(90,color='#777777',linestyle='--',label='Horizontal thigh')
axes[1,1].set_title('Actual lowest boot surface');axes[1,1].set_ylabel('Metres above floor');axes[1,1].axhline(0,color='#555555',linewidth=1)
for ax in axes.flat:
    ax.set_xlim(0,1);ax.grid(alpha=.18)
for ax in axes[1]:ax.set_xlabel('Run cycle phase')
fig.savefig(HERE/'run-kinematics.png',dpi=160)
plt.close(fig)
print(json.dumps({'rest_hips_height_m':hip_rest,'sample_count':len(rows),'summary':summary},indent=2))
