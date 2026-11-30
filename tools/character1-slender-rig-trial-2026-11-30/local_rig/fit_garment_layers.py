#!/usr/bin/env python3
"""Virtual layer-aware garment skin trials on the declared closure prototype."""
from pathlib import Path
import sys,json,hashlib,gzip,os
from types import SimpleNamespace
import numpy as np
from scipy.spatial.transform import Rotation as R
ROOT=Path(__file__).resolve().parents[1];sys.path[:0]=[str(ROOT/'pipeline_tools'),str(ROOT/'pipeline_tools/deps')]
from render_glb import GLB,render,sheet
import triangle_collision as C

def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def dense(j,w,count):
 d=np.zeros((len(j),count));np.add.at(d,(np.arange(len(j))[:,None],j),w);return d

def main():
 version=sys.argv[1] if len(sys.argv)>1 else 'v03_closed';path=ROOT/'evidence/garment_seam_proposal'/version;geo=np.load(path/'geometry.npz');out=path/'motion';out.mkdir(exist_ok=True)
 m=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb');newmodel=GLB(path/'garment-separated-source-prototype.glb');names=[m.j['nodes'][j]['name'] for j in m.skin['joints']];ids={n:i for i,n in enumerate(names)};baseline=dense(m.joints,m.weights,len(names));comb=baseline.copy()
 for filename in ['evidence/rig_v05/limb_weight_fit/proposal-0.18-0.npz','evidence/rig_v05/knee_midbend_fit/weights-0.14.npz','evidence/rig_v05/boot_blend_fit-0.715/weights-0.17.npz']:
  a=np.load(ROOT/filename);proposal=dense(a['joints'],a['weights'],len(names));changed=np.max(np.abs(proposal-baseline),axis=1)>1e-7;comb[changed]=proposal[changed]
 donor=geo['donor'];weights=np.zeros((len(donor),len(names)));old=donor>=0;weights[old]=comb[donor[old]];weights[~old,ids['Hips']]=1;pos=geo['positions'].astype(float);faces=geo['faces'];layer=geo['layer'];x,y,z=pos.T
 coat=(layer==1)&(y<.14)&(np.abs(x)<.32);amount=smooth((.13-y)/.20);left=smooth((x+.06)/.12);front=smooth(z/.11);back=smooth(-z/.11);cw=np.zeros_like(weights);cw[:,ids['Hips']]=1-amount*(front+back)
 for side,sw in [('L',left),('R',1-left)]:cw[:,ids['FrontHem.'+side]]=amount*front*sw;cw[:,ids['BackHem.'+side]]=amount*back*sw
 weights[coat]=cw[coat]
 # The trouser waist now has its own continuous support, rather than sharing
 # a vertex with a differently moving coat hem. Continue up to the closed cap.
 pants=(layer==2);region=smooth((y+.24)/.06)*pants;act=smooth((.07-y)/.24);side=smooth((x+.045)/.09);pw=np.zeros_like(weights);pw[:,ids['Hips']]=1-act;pw[:,ids['UpperLeg.L']]=act*side;pw[:,ids['UpperLeg.R']]=act*(1-side);weights=weights*(1-region[:,None])+pw*region[:,None]
 joint=np.argsort(weights,axis=1)[:,-4:][:,::-1];weight=np.take_along_axis(weights,joint,axis=1);discard=1-weight.sum(1);weight/=weight.sum(1,keepdims=True);np.savez_compressed(out/'weights.npz',joints=joint.astype(np.uint16),weights=weight.astype(np.float32));affected=((y>-.30)&(y<.17)&(np.abs(x)<.33))[faces].any(1);anims={a['name']:i for i,a in enumerate(m.j['animations'])};rows=[];views=[];os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
 for name,t in [('Rest',0),('Run',.20),('Run',.60),('Walk',.30),('Walk',.72)]:
  if name=='Rest':posed=pos;normal=newmodel.norm
  else:
   glob=m.globals(anims[name],t)[m.skin['joints']].copy()
   for side in ['L','R']:
    a=glob[ids['UpperLeg.'+side]];b=glob[ids['LowerLeg.'+side]];mid=glob[ids['KneeSupport.'+side]];delta=R.from_matrix(a[:3,:3].T@b[:3,:3]);mid[:3,:3]=a[:3,:3]@R.from_rotvec(.5*delta.as_rotvec()).as_matrix();mid[:3,3]=b[:3,3]
   mats=glob@m.ibm;blend=np.einsum('vk,vkij->vij',weight,mats[joint]);posed=np.einsum('vij,vj->vi',blend[:,:3,:3],pos)+blend[:,:3,3];normal=np.einsum('vij,vj->vi',blend[:,:3,:3],newmodel.norm);normal/=np.maximum(np.linalg.norm(normal,axis=1)[:,None],1e-30)
  events,stats=C.scan(posed,faces,affected);categorized={}
  for e in events.values():
   a,b=e['face_a'],e['face_b'];key=('source' if a<185450 else 'added')+str(layer[faces[a,0]])+'_'+('source' if b<185450 else 'added')+str(layer[faces[b,0]]);categorized[key]=categorized.get(key,0)+1
  edges=np.unique(np.sort(np.concatenate([faces[affected][:,[0,1]],faces[affected][:,[1,2]],faces[affected][:,[2,0]]]),axis=1),axis=0);rl=np.linalg.norm(pos[edges[:,0]]-pos[edges[:,1]],axis=1);pl=np.linalg.norm(posed[edges[:,0]]-posed[edges[:,1]],axis=1);eligible=rl>=.001;ratio=pl[eligible]/rl[eligible];row={'clip':name,'time':t,'affected_events':len(events),'categories':categorized,'edge_ratio_min':float(ratio.min()),'edge_ratio_max':float(ratio.max()),'edge_max_extension_m':float((pl-rl).max()),'collision_stats':stats};rows.append(row);print(json.dumps(row),flush=True)
  with gzip.open(out/f'{name}-{t:.4f}-events.json.gz','wt') as f:json.dump(list(events.values()),f)
  np.savez_compressed(out/f'{name}-{t:.4f}-posed.npz',positions=posed,normals=normal)
  proxy=SimpleNamespace(path=newmodel.path,faces=faces,norm=normal,uv=newmodel.uv,tex=newmodel.tex,pose=lambda *args,pp=posed,nn=normal,**kwargs:(pp,nn))
  for angle,elevation in [(0,0),(-90,0),(180,0),(0,-35)]:
   file=out/f'{name}-{t:.4f}-{angle}-{elevation}.png';center=np.array([0,-.13,0]) if name=='Rest' else posed[np.flatnonzero((abs(x)<.03)&(abs(y)<.05))].mean(0)+[0,-.10,0];render(proxy,file,angle=angle,elevation=elevation,center=center,span=.85,size=(850,850),caption=f'UNAPPROVED separated layer trial | {name} {t:.3f} | {angle}/{elevation}');views.append(file)
  (out/'report.json').write_text(json.dumps({'status':'VIRTUAL_BUILDER_TRIAL_ONLY','prototype_sha256':hashlib.sha256(newmodel.path.read_bytes()).hexdigest(),'max_packed_weight_discard':float(discard.max()),'affected_faces':int(affected.sum()),'poses':rows},indent=2)+'\n')
 sheet(views,out/'motion-contact-sheet.jpg',columns=4,thumb=(400,400))

if __name__=='__main__':main()
