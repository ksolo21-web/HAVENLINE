#!/usr/bin/env python3
"""Fit one continuous hip bend field across the fused garment/pants surface.

The source has close folded surfaces. A color/graph-specific influence change
can fold those layers against one another. This trial uses shared source-space
coordinates for both surfaces, with a broad transverse transition above the
crotch and each leg's own support below it. No geometry or motion changes.
"""
from pathlib import Path
import sys,json,gzip,hashlib,os
from types import SimpleNamespace
import numpy as np
ROOT=Path(__file__).resolve().parents[1];sys.path[:0]=[str(ROOT/'local_rig'),str(ROOT/'pipeline_tools'),str(ROOT/'pipeline_tools/deps')]
import fit_moderate_run as J
import triangle_collision as C
from render_glb import render,sheet

def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)

def main():
 out=ROOT/'evidence/rig_v05/continuous_hip_field_v02';out.mkdir(exist_ok=True);motion=J.JogMotion();m=motion.model;p=m.pos;x,y,z=p.T;n=len(p);base=np.zeros((n,len(motion.js)));np.add.at(base,(np.arange(n)[:,None],motion.preview_joints),motion.preview_weights);weights=base.copy();strength=smooth((y+.28)/.10)*(1-smooth((y-.10)/.08))*(np.abs(x)<.32);region=strength>0;a=smooth((.12-y)/.33);width=.045+.115*smooth((y+.24)/.15);left=smooth((x+width)/(2*width));hipgroup=[i for i,j in enumerate(motion.js) if j['name'] in ['Hips','Spine','Chest','UpperChest','UpperLeg.L','UpperLeg.R','FrontHem.L','FrontHem.R','BackHem.L','BackHem.R']];total=weights[:,hipgroup].sum(1);weights[np.ix_(region,hipgroup)]=0
 for name,v in [('Hips',1-a),('UpperLeg.L',a*left),('UpperLeg.R',a*(1-left))]:weights[region,motion.ids[name]]=total[region]*v[region]
 weights=base*(1-strength[:,None])+weights*strength[:,None]
 ji=np.argsort(weights,axis=1)[:,-4:][:,::-1];ww=np.take_along_axis(weights,ji,axis=1);discard=weights.sum(1)-ww.sum(1);assert discard.max()<1e-8,float(discard.max());ww/=ww.sum(1,keepdims=True)
 # Preserve unaffected packed slots exactly, then evaluate the same float32
 # values that the exporter will use rather than their pre-pack precursor.
 ji[~region]=motion.preview_joints[~region];ww[~region]=motion.preview_weights[~region];ww=ww.astype(np.float32).astype(float);motion.preview_joints=ji;motion.preview_weights=ww;np.savez_compressed(out/'weights.npz',joints=ji.astype(np.uint16),weights=ww.astype(np.float32),region=region);affected=region[m.faces].any(1);keys=np.load(ROOT/'evidence/rig_v05/moderate_run_fit/trial_01/motion-keys.npz');rows=[];views=[];os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
 for time in [0.,.10,.20,.25,.40,.60,.65]:
  q,t=J.interpolate_keys(keys['Run_times'],keys['Run_rotations'],keys['Run_translations'],time);g=J.globals_from_keys(motion,q,t);posed,norm=J.skin(motion,g,normals=True);events,stats=C.scan(posed,m.faces,affected);row={'time':time,'affected_events':len(events),'stats':stats,'top_events':sorted(events.values(),key=lambda e:e['intersection_length_m'],reverse=True)[:15]};rows.append(row)
  with gzip.open(out/f'Run-{time:.6f}-events.json.gz','wt') as f:json.dump(list(events.values()),f)
  np.savez_compressed(out/f'Run-{time:.6f}-posed.npz',positions=posed,normals=norm)
  (out/'report.json').write_text(json.dumps({'status':'UNAPPROVED_VIRTUAL_FIELD','geometry_changed':False,'motion_keys_sha256':J.sha(ROOT/'evidence/rig_v05/moderate_run_fit/trial_01/motion-keys.npz'),'max_packing_discard':float(discard.max()),'changed_rows':int(np.max(np.abs(weights-base),axis=1).astype(bool).sum()),'affected_faces':int(affected.sum()),'poses':rows},indent=2)+'\n');print(json.dumps({'time':time,'affected_events':len(events)}),flush=True)
  if time in [.20,.60]:
   proxy=SimpleNamespace(path=m.path,faces=m.faces,norm=norm,uv=m.uv,tex=m.tex,pose=lambda *args,pp=posed,nn=norm,**kwargs:(pp,nn))
   for angle in [0,-90,180,90]:
    file=out/f'Run-{time:.2f}-{angle}.png';render(proxy,file,angle=angle,center=np.array([0,-.13,0]),span=.82,size=(850,850),caption=f'Continuous hip field trial | Run {time:.2f} | {angle}');views.append(file)
 if views:sheet(views,out/'eight-views.jpg',columns=4,thumb=(400,400))

if __name__=='__main__':main()
