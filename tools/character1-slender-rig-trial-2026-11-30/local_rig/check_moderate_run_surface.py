#!/usr/bin/env python3
"""Complete-surface diagnostic poses of the isolated improved-run proposal."""
from pathlib import Path
import sys,json,gzip,hashlib
import numpy as np
from scipy.spatial.transform import Rotation as R
ROOT=Path(__file__).resolve().parents[1];sys.path[:0]=[str(ROOT/'local_rig'),str(ROOT/'pipeline_tools')]
import fit_moderate_run as J
import triangle_collision as C

def main():
 midcoat='--midcoat' in sys.argv;trial=ROOT/'evidence/rig_v05/moderate_run_fit/trial_01';out=trial/('surface_midcoat' if midcoat else 'surface');out.mkdir(exist_ok=True);motion=J.JogMotion();keys=np.load(trial/'motion-keys.npz');report=[];m=motion.model;coat=np.load(ROOT/'evidence/rig_v05/garment_builder_review/virtual_support/C_virtual_weight_field.npz');inv=coat['original_to_unique'];free=(inv>=0)&coat['free_mask'][np.maximum(inv,0)];coatfaces=free[m.faces].any(1);weightspath=J.WEIGHTS
 if midcoat:
  weightspath=ROOT/'evidence/rig_v05/run_posture_midcoat_fit/combined-virtual-weights.npz';w=np.load(weightspath);motion.preview_joints=w['joints'];motion.preview_weights=w['weights']
 # This is a diagnostic subset. Full120Hz/transition review follows only if
 # these extrema and phase samples avoid the known structural failures.
 for time in np.arange(0,.80001,.05):
  q,t=J.interpolate_keys(keys['Run_times'],keys['Run_rotations'],keys['Run_translations'],float(time));g=J.globals_from_keys(motion,q,t)
  if midcoat:
   h=g[motion.ids['Hips']]
   for side in ['L','R']:
    u=g[motion.ids['UpperLeg.'+side]];mid=g[motion.ids['FrontHem.'+side]];delta=R.from_matrix(h[:3,:3].T@u[:3,:3]);mid[:3,:3]=h[:3,:3]@R.from_rotvec(.5*delta.as_rotvec()).as_matrix();mid[:3,3]=u[:3,3]
  p=J.skin(motion,g);events,stats=C.scan(p,m.faces,np.ones(len(m.faces),bool));coat_events=[e for e in events.values() if coatfaces[e['face_a']] or coatfaces[e['face_b']]];row={'time':float(time),'all_surface_events':len(events),'coat_events':len(coat_events),'top_coat':sorted(coat_events,key=lambda e:e['intersection_length_m'],reverse=True)[:12],'stats':stats};report.append(row)
  with gzip.open(out/f'Run-{time:.6f}.json.gz','wt') as f:json.dump(list(events.values()),f)
  (out/'report.json').write_text(json.dumps({'status':'BUILDER_DIAGNOSTIC_NOT_FULL_CYCLE','rig_sha256':J.sha(J.RIG),'keys_sha256':J.sha(trial/'motion-keys.npz'),'weights_sha256':J.sha(weightspath),'halfangle_coat':midcoat,'poses':report},indent=2)+'\n');print(json.dumps({k:v for k,v in row.items() if k not in ['top_coat','stats']}),flush=True)

if __name__=='__main__':main()
