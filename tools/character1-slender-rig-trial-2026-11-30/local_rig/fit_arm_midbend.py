#!/usr/bin/env python3
"""Source-space shoulder/elbow support trial; unchanged source and clip paths."""
from pathlib import Path
import sys,json,gzip,os
from types import SimpleNamespace
import numpy as np
from scipy.spatial.transform import Rotation as R
ROOT=Path(__file__).resolve().parents[1];sys.path[:0]=[str(ROOT/'local_rig'),str(ROOT/'pipeline_tools'),str(ROOT/'pipeline_tools/deps')]
import fit_moderate_run as J
import triangle_collision as C
from render_glb import render,sheet

def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)

def main():
 out=ROOT/'evidence/rig_v05/arm_midbend_fit_v04';out.mkdir(exist_ok=True);motion=J.JogMotion();m=motion.model;prior=np.load(ROOT/'evidence/rig_v05/continuous_hip_field_v02/weights.npz');n=len(m.pos);names=[j['name'] for j in motion.js]+['ElbowMid.L','ElbowMid.R'];ids={s:i for i,s in enumerate(names)};base=np.zeros((n,len(names)));np.add.at(base,(np.arange(n)[:,None],prior['joints']),prior['weights']);dense=base.copy();x,y,z=m.pos.T
 # The old support followed the full upper arm and extended near the elbow.
 # Its new half-shoulder semantics must not be applied to those old distal
 # weights. Restore their upper-arm support before assigning the new field.
 for side in ['L','R']:
  dense[:,ids['UpperArm.'+side]]+=dense[:,ids['SleeveSupport.'+side]];dense[:,ids['SleeveSupport.'+side]]=0
  # The measured upper sleeve ends below the high collar. Old heat weights
  # still placed 40-58% upper-arm mass on adjacent collar rows at Y~.552,
  # stretching those source folds when the arms lowered. Smoothly transfer
  # that misplaced arm support to the upper chest over the actual collar.
  collar=smooth((y-.46)/.10)*(1-smooth((np.abs(x)-.30)/.12));group=[ids[v+'.'+side] for v in ['Clavicle','UpperArm','Forearm','Hand']];moved=dense[:,group]*collar[:,None];dense[:,group]-=moved;dense[:,ids['UpperChest']]+=moved.sum(1)
 for side,sg in [('L',1),('R',-1)]:
  sx=sg*x
  group=[ids[v] for v in ['Hips','Spine','Chest','UpperChest','Clavicle.'+side,'UpperArm.'+side,'SleeveSupport.'+side]];mass=dense[:,group].sum(1);a=smooth((sx-.13)/.10);b=smooth((sx-.23)/.10);strength=smooth((sx-.10)/.06)*(1-smooth((sx-.33)/.06))*smooth((y-.27)/.08)*(1-smooth((y-.49)/.06));new=np.zeros_like(dense)
  for name,w in [('UpperChest',1-a),('SleeveSupport.'+side,a*(1-b)),('UpperArm.'+side,a*b)]:new[:,ids[name]]=mass*w
  dense[:,group]*=1-strength[:,None];dense+=new*strength[:,None]
  group=[ids[v+'.'+side] for v in ['UpperArm','SleeveSupport','Forearm']];mass=dense[:,group].sum(1);upper=ids['UpperArm.'+side];support=ids['SleeveSupport.'+side];share=np.divide(dense[:,support],dense[:,upper]+dense[:,support],out=np.zeros(n),where=(dense[:,upper]+dense[:,support])>1e-12);a=smooth((sx-.335)/.10);b=smooth((sx-.435)/.10);strength=smooth((sx-.30)/.06)*(1-smooth((sx-.53)/.06))*smooth((y-.22)/.06);new=np.zeros_like(dense);new[:,upper]=mass*(1-a)*(1-share);new[:,support]=mass*(1-a)*share;new[:,ids['ElbowMid.'+side]]=mass*a*(1-b);new[:,ids['Forearm.'+side]]=mass*a*b;dense[:,group]*=1-strength[:,None];dense+=new*strength[:,None]
 changed=np.max(np.abs(dense-base),axis=1)>1e-12;joint=np.argsort(dense,axis=1)[:,-4:][:,::-1];weight=np.take_along_axis(dense,joint,axis=1);discard=dense.sum(1)-weight.sum(1)
 # This particular overlapping shoulder control needs a bounded four-slot
 # approximation. Retain the discarded mass and measure the actual posed
 # approximation error; it must not be reported as an exact support transfer.
 np.savez_compressed(out/'unpacked-field.npz',weights=dense,discarded_mass=discard)
 weight/=weight.sum(1,keepdims=True);joint[~changed]=prior['joints'][~changed];weight[~changed]=prior['weights'][~changed];weight=weight.astype(np.float32).astype(float);np.savez_compressed(out/'weights.npz',joints=joint.astype(np.uint16),weights=weight.astype(np.float32),changed=changed,joint_names=np.array(names));affected=(changed | (dense[:,ids['SleeveSupport.L']]>0) | (dense[:,ids['SleeveSupport.R']]>0))[m.faces].any(1);ibm=np.concatenate([m.ibm,np.tile(np.eye(4),(2,1,1))]);defs=[]
 for i,side in enumerate(['L','R']):
  anchor=motion.rest[motion.ids['Forearm.'+side]];ibm[78+i,:3,3]=-anchor;defs.append({'name':'ElbowMid.'+side,'parent':motion.ids['Forearm.'+side],'rest_translation':anchor.tolist(),'rest_rotation':[0,0,0,1],'rest_scale':[1,1,1],'deform':True,'corrective_support':True,'purpose':'Half-world-rotation support at the measured elbow'})
 (out/'added-joints.json').write_text(json.dumps(defs,indent=2)+'\n');keys=np.load(ROOT/'evidence/rig_v05/moderate_run_fit/trial_01/motion-keys.npz');anims={a['name']:i for i,a in enumerate(m.j['animations'])};rows=[];views=[];os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
 for clip,time in [('Run',0.),('Run',.1),('Run',.2),('Run',.4),('Run',.6),('Run',.7),('Walk',0.),('Walk',.3),('Walk',.6),('Walk',.72),('HandRanges',8.4)]:
  if clip=='Run':q,t=J.interpolate_keys(keys['Run_times'],keys['Run_rotations'],keys['Run_translations'],time);g=J.globals_from_keys(motion,q,t)
  else:g=m.globals(anims[clip],time)[m.skin['joints']].copy()
  glob=np.concatenate([g,np.tile(np.eye(4),(2,1,1))])
  for side in ['L','R']:
   for first,last,target in [('Clavicle','UpperArm','SleeveSupport'),('UpperArm','Forearm','ElbowMid'),('UpperLeg','LowerLeg','KneeSupport')]:
    a=glob[ids[first+'.'+side]];b=glob[ids[last+'.'+side]];mid=glob[ids[target+'.'+side]];delta=R.from_matrix(a[:3,:3].T@b[:3,:3]);mid[:3,:3]=a[:3,:3]@R.from_rotvec(.5*delta.as_rotvec()).as_matrix();mid[:3,3]=b[:3,3]
  mats=glob@ibm;blend=np.einsum('vk,vkij->vij',weight,mats[joint]);posed=np.einsum('vij,vj->vi',blend[:,:3,:3],m.pos)+blend[:,:3,3];normal=np.einsum('vij,vj->vi',blend[:,:3,:3],m.norm);normal/=np.maximum(np.linalg.norm(normal,axis=1)[:,None],1e-30);unpacked=np.zeros_like(posed)
  for j in range(len(names)):
   ix=dense[:,j]>0
   if ix.any():unpacked[ix]+=dense[ix,j,None]*(m.pos[ix]@mats[j,:3,:3].T+mats[j,:3,3])
  error=np.linalg.norm(unpacked-posed,axis=1);events,stats=C.scan(posed,m.faces,affected);row={'clip':clip,'time':time,'affected_events':len(events),'four_slot_max_error_m':float(error.max()),'four_slot_max_error_row':int(np.argmax(error)),'stats':stats,'top_events':sorted(events.values(),key=lambda e:e['intersection_length_m'],reverse=True)[:20]};rows.append(row);print(json.dumps({k:v for k,v in row.items() if k not in ['stats','top_events']}),flush=True)
  with gzip.open(out/f'{clip}-{time:.6f}-events.json.gz','wt') as f:json.dump(list(events.values()),f)
  np.savez_compressed(out/f'{clip}-{time:.6f}-posed.npz',positions=posed,normals=normal)
  (out/'report.json').write_text(json.dumps({'status':'UNAPPROVED_VIRTUAL_SUPPORT_TRIAL','joint_count':len(names),'changed_rows':int(changed.sum()),'affected_faces':int(affected.sum()),'max_packing_discard':float(discard.max()),'poses':rows},indent=2)+'\n')
  if clip=='Run' and time in [0.,.4]:
   proxy=SimpleNamespace(path=m.path,faces=m.faces,norm=normal,uv=m.uv,tex=m.tex,pose=lambda *args,pp=posed,nn=normal,**kwargs:(pp,nn))
   for angle in [0,-90,180,90]:
    file=out/f'{clip}-{time:.2f}-{angle}.png';render(proxy,file,angle=angle,center=np.array([0,.32,0]),span=1.25,size=(950,800),caption=f'Arm half-angle trial | {clip} {time:.2f} | {angle}');views.append(file)
 if views:sheet(views,out/'arm-eight-views.jpg',columns=4,thumb=(475,400))

if __name__=='__main__':main()
