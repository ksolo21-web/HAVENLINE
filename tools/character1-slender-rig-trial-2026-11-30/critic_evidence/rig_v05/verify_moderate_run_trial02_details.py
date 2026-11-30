"""Independent trial02 contact-handoff and simultaneous-support context."""
import json
import hashlib
import numpy as np
from verify_moderate_run import Evaluator,ROOT,HERE

DIR=ROOT/'evidence/rig_v05/moderate_run_fit/trial_02'
OUT=HERE/'moderate_run_trial_02'
keys=DIR/'motion-keys.npz';skin=ROOT/'evidence/rig_v05/continuous_hip_field/weights.npz'
assert hashlib.sha256(keys.read_bytes()).hexdigest()=='c0eb8731936c9bc3c7dfa70f69dc4b0176e91db0314af5cdb30fb2b2cd703c9f'
e=Evaluator(keys,skin)
data=np.load(OUT/'sampled-boot-positions.npz')
report=json.loads((OUT/'independent-kinematics-contact.json').read_text())
builder=json.loads((DIR/'actual-material-contact.json').read_text())
out={'same_absolute_minimum_material_intervals':{},'uniform_translation_lower_bounds':{},'loop_velocity_observations':[]}
for side,record in report['contact'].items():
    intervals=[]
    for sample in record['toeoff_samples']:
        if not intervals or intervals[-1]['row']!=sample['lowest_material_row']:
            intervals.append({'row':sample['lowest_material_row'],'times_s':[sample['time_s']]})
        else:intervals[-1]['times_s'].append(sample['time_s'])
    for group in intervals:
        ii=[int(np.argmin(abs(data['times']-t))) for t in group['times_s']]
        j=int(np.flatnonzero(data['rows']==group['row'])[0]);p=data['positions'][ii,j]
        group['horizontal_displacement_from_first_m']=float(np.linalg.norm(p[:,[0,2]]-p[0,[0,2]],axis=1).max())
        group['minimum_floor_clearance_m']=float(p[:,1].min()+.9519140124320984)
        group['maximum_floor_clearance_m']=float(p[:,1].max()+.9519140124320984)
        group['time_range_s']=[group['times_s'][0],group['times_s'][-1]]
        del group['times_s']
    out['same_absolute_minimum_material_intervals'][side]=intervals
    witness=builder['sides'][side]['uniform_translation_contact_lower_bound']
    pair=np.asarray(witness['source_rows']);t0,t1=witness['witness_times_s']
    p0=e.posed(e.world('RunForward',t0),pair);p1=e.posed(e.world('RunForward',t1),pair)
    relative=abs(float((p1[0,2]-p1[1,2])-(p0[0,2]-p0[1,2])))
    within=[]
    selected=(data['times']>=witness['common_contact_time_range_s'][0]-1e-10)&(data['times']<=witness['common_contact_time_range_s'][1]+1e-10)
    bootj=[int(np.flatnonzero(data['rows']==row)[0]) for row in pair]
    side_sign=1 if side=='L' else -1
    sole=(e.model.pos[data['rows'],1]<-.90)&(e.model.pos[data['rows'],0]*side_sign>0)
    heights=data['positions'][selected,:,1];low=heights[:,sole].min(1)
    maxoffset=float((heights[:,bootj]-low[:,None]).max())
    assert maxoffset<=.0002+1e-10
    out['uniform_translation_lower_bounds'][side]={'rows':pair.tolist(),'witness_times_s':[t0,t1],'common_contact_time_range_s':witness['common_contact_time_range_s'],'maximum_height_above_actual_minimum_m':maxoffset,'relative_z_change_m':relative,'minimum_possible_maximum_material_z_range_under_common_translation_m':relative/2,'difference_from_builder_m':abs(relative/2-witness['lower_bound_on_maximum_material_z_range_m']),'interpretation':'Triangle-inequality lower bound for these two simultaneously near-contact material rows with their relative deformation held fixed. This does not declare a universal physical slip tolerance.'}
rows=data['rows'];p0=e.posed(e.world('Run',0),rows);pend=e.posed(e.world('Run',e.period),rows)
for h in [1e-4,1e-5]:
    outgoing=(e.posed(e.world('Run',h),rows)-p0)/h
    incoming=(pend-e.posed(e.world('Run',e.period-h),rows))/h
    difference=np.linalg.norm(outgoing-incoming,axis=1);index=int(np.argmax(difference))
    out['loop_velocity_observations'].append({'one_sided_step_s':h,'maximum_actual_boot_material_velocity_difference_m_s':float(difference[index]),'source_row':int(rows[index]),'interpretation':'Finite one-sided derivative comparison of actual exported-style interpolation; differences include finite-step curvature and stored float32 tangent precision. Not a full acceleration or runtime-transition test.'})
(OUT/'contact-handoff-and-lower-bound-context.json').write_text(json.dumps(out,indent=2)+'\n')
print(json.dumps(out,indent=2))
