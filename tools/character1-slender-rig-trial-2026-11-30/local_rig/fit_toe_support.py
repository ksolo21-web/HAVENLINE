#!/usr/bin/env python3
"""Bounded, copy-only sole support partition fit on the frozen source rig.

Preserve the existing Foot+Toe total and all other bone contributions. On the
low sole only, end the longitudinal Toe transition at the measured Toe pivot
plane instead of 40 mm beyond it. Fade back to the original partition by the
pivot's height. This is a provisional causal experiment, not a rig approval.
"""
from pathlib import Path
import argparse
import hashlib
import json
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB

RIG = ROOT/'local_rig/character1-slender-rig-v05.glb'
RIG_SHA = '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
BASE = ROOT/'evidence/rig_v05/continuous_hip_field/weights.npz'
BASE_SHA = 'ff0bb995b6da7f0c57cf249c29f905edf315a77cdb962efe1e85ac48fcc621a2'
PAYLOAD = ROOT/'local_rig/repaired_rig_v03_correctives/rig.json'
OUT = ROOT/'evidence/rig_v05/toe_support_fit/v01'

def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def smooth(x):
    x = np.clip(x, 0., 1.)
    return x*x*(3.-2.*x)
def write(p, v): Path(p).write_text(json.dumps(v, indent=2, allow_nan=False)+'\n')
def dense(joints, weights, count):
    values = np.zeros((len(joints), count), dtype=np.float64)
    np.add.at(values, (np.arange(len(joints))[:, None], joints), weights)
    return values

def fit_partition(model, joints, weights, joint_names, pivot_positions):
    """Return a new packed skin plus exact row/field scope; never edit inputs."""
    ids = {n:i for i,n in enumerate(joint_names)}
    old = dense(joints, weights, len(joint_names))
    values = old.copy()
    p = model.pos.astype(np.float64)
    touched = np.zeros(len(p), bool)
    metadata = []
    for side, sign in [('L',1), ('R',-1)]:
        foot, toe = ids['Foot.'+side], ids['Toe.'+side]
        pivot = np.asarray(pivot_positions[toe], dtype=np.float64)
        total = old[:, foot]+old[:, toe]
        ratio = np.divide(old[:, toe], total, out=np.zeros(len(p)), where=total>0)
        # The existing toe transition begins at Z=.085. Only its low-sole end
        # moves to the actual Toe pivot plane, Z=.125 for this source.
        proximal_z = .085
        assert pivot[2] > proximal_z
        longitudinal = smooth((p[:,2]-proximal_z)/(pivot[2]-proximal_z))
        # 25 mm vertical fade: the loaded sole is ~58 mm below this pivot.
        # Rows above the pivot, including all upper shaft rows, stay exact.
        fade = 1.-smooth((p[:,1]-(pivot[1]-.025))/.025)
        scope = (sign*p[:,0]>0)&(total>0)&(p[:,1]<pivot[1])&(p[:,2]>proximal_z)
        fitted = ratio+fade*np.maximum(longitudinal-ratio, 0.)
        changed = scope & (fitted>ratio+1e-12)
        values[changed, toe] = total[changed]*fitted[changed]
        values[changed, foot] = total[changed]-values[changed, toe]
        touched |= changed
        metadata.append({'side':side, 'toe_pivot_m':pivot.tolist(),
            'longitudinal_start_z_m':proximal_z,
            'longitudinal_full_toe_z_m':float(pivot[2]),
            'full_sole_fade_below_y_m':float(pivot[1]-.025),
            'zero_sole_fade_at_y_m':float(pivot[1]),
            'intended_changed_rows':int(changed.sum())})
    # Copy every untouched packed row byte-for-byte. On changed rows, keep
    # original live slots where possible; no normalization or truncation.
    out_joints = joints.copy()
    out_weights = weights.copy()
    for row in np.flatnonzero(touched):
        sign = 'L' if p[row,0]>0 else 'R'
        foot, toe = ids['Foot.'+sign], ids['Toe.'+sign]
        available = list(np.flatnonzero(out_weights[row]==0))
        for joint in [foot, toe]:
            slots = np.flatnonzero(out_joints[row]==joint)
            slot = int(slots[0]) if len(slots) else available.pop(0)
            if slot in available: available.remove(slot)
            out_joints[row,slot] = joint
            out_weights[row,slot] = np.float32(values[row,joint])
    actual = dense(out_joints, out_weights, len(joint_names))
    permitted = [ids[n+'.'+s] for n in ['Foot','Toe'] for s in ['L','R']]
    other = np.setdiff1d(np.arange(len(joint_names)), permitted)
    assert np.array_equal(actual[:,other], old[:,other])
    assert np.array_equal(out_joints[~touched],joints[~touched])
    assert np.array_equal(out_weights[~touched],weights[~touched])
    assert np.all(out_weights>=0) and np.isfinite(out_weights).all()
    assert np.max(np.abs(actual.sum(1)-old.sum(1)))<1e-7
    return out_joints,out_weights,touched,metadata,old,actual

def build():
    assert sha(RIG)==RIG_SHA and sha(BASE)==BASE_SHA
    assert not (OUT/'weights.npz').exists(), 'Frozen output exists; use a new version.'
    OUT.mkdir(parents=True,exist_ok=True)
    model=GLB(RIG);base=np.load(BASE)
    names=[model.j['nodes'][j]['name'] for j in model.skin['joints']]
    # Inverse bind matrices are authoritative exact source pivot positions.
    rest=np.linalg.inv(model.ibm)[:,:3,3]
    jj,ww,touched,regions,old,new=fit_partition(model,base['joints'],base['weights'],names,rest)
    referenced=np.zeros(len(model.pos),bool);referenced[np.unique(model.faces)]=True
    affected=touched[model.faces].any(1)
    np.savez_compressed(OUT/'weights.npz',joints=jj,weights=ww)
    np.savez_compressed(OUT/'scope.npz',changed_rows=np.flatnonzero(touched),affected_faces=np.flatnonzero(affected),
                        positions=model.pos[touched],old_weights=old[touched],new_weights=new[touched])
    ids={n:i for i,n in enumerate(names)}
    total_errors=[]
    for side in ['L','R']:
        cols=[ids['Foot.'+side],ids['Toe.'+side]]
        total_errors.append(float(np.max(np.abs(new[:,cols].sum(1)-old[:,cols].sum(1)))))
    old_witnesses=[94367,95706,96087,96239,96595,96596,96938,97787]
    witnesses=[]
    for row in old_witnesses:
        side='L' if model.pos[row,0]>0 else 'R'
        witnesses.append({'source_accessor_row':row,'side':side,'position_m':model.pos[row].tolist(),
            'old_toe_fraction':float(old[row,ids['Toe.'+side]]),
            'new_toe_fraction':float(new[row,ids['Toe.'+side]]),
            'old_foot_fraction':float(old[row,ids['Foot.'+side]]),
            'new_foot_fraction':float(new[row,ids['Foot.'+side]])})
    report={'status':'PROVISIONAL_WEIGHT_FIELD_REQUIRES_MOTION_RETEST',
        'rig_sha256':RIG_SHA,'input_weights_sha256':BASE_SHA,'weights_sha256':sha(OUT/'weights.npz'),
        'geometry_and_motion_unchanged_by_this_build':True,
        'method':'Sole-only Foot/Toe partition ending at measured Toe pivot plane; original partition above pivot preserved. C1 longitudinal/vertical fades. No new joints and no normalization or weight truncation.',
        'changed_accessor_rows':int(touched.sum()),'referenced_changed_rows':int((touched&referenced).sum()),
        'affected_triangle_count':int(affected.sum()),'changed_bounds_min_m':model.pos[touched].min(0).tolist(),
        'changed_bounds_max_m':model.pos[touched].max(0).tolist(),
        'all_non_foot_toe_dense_columns_exact':True,'all_untouched_packed_rows_exact':True,
        'maximum_foot_plus_toe_total_rounding_residual_magnitude':max(total_errors),
        'maximum_total_weight_sum_change':float(np.max(np.abs(new.sum(1)-old.sum(1)))),
        'maximum_weight_sum_error_from_one':float(np.max(np.abs(new.sum(1)-1.))),
        'regions':regions,'prior_actual_contact_rows':witnesses,
        'limitations':['This field changes deformation, not rest geometry. It needs actual shape, contact, strain and collision review before integration.',
                       'The underlying continuous-hip-v01 skin is an unapproved preview. Apply this isolated partition function to the later current skin; do not overwrite unrelated skin columns with this whole NPZ.']}
    write(OUT/'report.json',report)
    assert sha(RIG)==RIG_SHA and sha(BASE)==BASE_SHA
    print(json.dumps(report,indent=2))

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('stage',choices=['build']);args=ap.parse_args()
    build()
