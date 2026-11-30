#!/usr/bin/env python3
"""Dense and retained-range clearance checks for the continuous hip proposal."""
from pathlib import Path
import sys,json,gzip
import numpy as np
from scipy.spatial.transform import Rotation as R
ROOT=Path(__file__).resolve().parents[1];sys.path[:0]=[str(ROOT/'local_rig'),str(ROOT/'pipeline_tools')]
import fit_moderate_run as J
import triangle_collision as C

def main():
 dense='--dense' in sys.argv;version='continuous_hip_field_v02' if '--v02' in sys.argv else 'continuous_hip_field';out=ROOT/'evidence/rig_v05'/version/('dense' if dense else 'retained_range');out.mkdir(exist_ok=True);motion=J.JogMotion();m=motion.model;weightsfile=out.parent/'weights.npz';w=np.load(weightsfile);motion.preview_joints=w['joints'];motion.preview_weights=w['weights'];keys=np.load(ROOT/'evidence/rig_v05/moderate_run_fit/trial_01/motion-keys.npz');region=w['region'];affected=region[m.faces].any(1);anims={a['name']:i for i,a in enumerate(m.j['animations'])};edges=np.unique(np.sort(np.concatenate([m.faces[affected][:,[0,1]],m.faces[affected][:,[1,2]],m.faces[affected][:,[2,0]]]),axis=1),axis=0);restlen=np.linalg.norm(m.pos[edges[:,0]]-m.pos[edges[:,1]],axis=1);eligible=restlen>=.001;report=[]
 inventory=([('Run',float(t)) for t in np.linspace(0,.8,193)]+[('Walk',float(t)) for t in np.linspace(0,1.2,289)]) if dense else [('OldRunDeep',.2),('OldRunDeep',.6),('Walk',.30),('Walk',.72)]
 for number,(clip,time) in enumerate(inventory):
  if clip=='Run':q,t=J.interpolate_keys(keys['Run_times'],keys['Run_rotations'],keys['Run_translations'],time);g=J.globals_from_keys(motion,q,t)
  else:
   g=m.globals(anims['Run' if clip=='OldRunDeep' else clip],time)[m.skin['joints']].copy()
   for side in ['L','R']:
    a=g[motion.ids['UpperLeg.'+side]];b=g[motion.ids['LowerLeg.'+side]];mid=g[motion.ids['KneeSupport.'+side]];delta=R.from_matrix(a[:3,:3].T@b[:3,:3]);mid[:3,:3]=a[:3,:3]@R.from_rotvec(.5*delta.as_rotvec()).as_matrix();mid[:3,3]=b[:3,3]
  p=J.skin(motion,g);events,stats=C.scan(p,m.faces,affected);length=np.linalg.norm(p[edges[:,0]]-p[edges[:,1]],axis=1);ratio=length[eligible]/restlen[eligible];ext=length-restlen;ix=int(np.argmax(ext));row={'clip':clip,'time':time,'affected_events':len(events),'edge_ratio_min':float(ratio.min()),'edge_ratio_max':float(ratio.max()),'max_edge_extension_m':float(ext[ix]),'max_extension_edge':edges[ix].tolist(),'degenerate_pairs_unclassified':stats['degenerate_pairs_unclassified']};report.append(row)
  if events:
   with gzip.open(out/f'{clip}-{time:.6f}-events.json.gz','wt') as f:json.dump(list(events.values()),f)
  (out/'report.json').write_text(json.dumps({'status':'IN_PROGRESS' if number+1<len(inventory) else 'COMPLETE_BUILDER_MECHANICAL_CHECK','required_poses':len(inventory),'completed_poses':len(report),'weights_sha256':J.sha(weightsfile),'keys_sha256':J.sha(ROOT/'evidence/rig_v05/moderate_run_fit/trial_01/motion-keys.npz'),'rate_hz':240 if dense else None,'affected_faces':int(affected.sum()),'total_faces':len(m.faces),'poses':report},indent=2)+'\n')
  if events or number%20==0 or number+1==len(inventory):print(json.dumps({'completed':len(report),'required':len(inventory),**row}),flush=True)

if __name__=='__main__':main()
