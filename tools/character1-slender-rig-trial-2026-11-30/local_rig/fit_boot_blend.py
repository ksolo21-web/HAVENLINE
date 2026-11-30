#!/usr/bin/env python3
"""Test boot-shaft blend width without changing the foot path or sole weights."""
from pathlib import Path
import sys,json,hashlib,gzip
import numpy as np
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'pipeline_tools'));sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
from offline_transition_mixer import OfflineMixer
import triangle_collision as C
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
boot_start=float(sys.argv[1]) if len(sys.argv)>1 else .69
candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';out=ROOT/('evidence/rig_v05/boot_blend_fit' if boot_start==.69 else f'evidence/rig_v05/boot_blend_fit-{boot_start}');out.mkdir(parents=True,exist_ok=True);m=GLB(candidate);names=[m.j['nodes'][j]['name'] for j in m.skin['joints']];ids={n:i for i,n in enumerate(names)};base=np.zeros((len(m.pos),len(names)));np.add.at(base,(np.arange(len(m.pos))[:,None],m.joints),m.weights);x,y,z=m.pos.T;anims={a['name']:i for i,a in enumerate(m.j['animations'])};mixer=OfflineMixer(m);samples=[('Rest',0,m.globals(),m.pose()[0])]
for first,second in [('Walk','Run'),('Run','Walk')]:
 for phase in [0,.5]:
  e=mixer.evaluate(first,second,phase,.125);samples.append((first+'_to_'+second+f'_phase{phase}',.125,e['global'],e['positions']))
for name,t in [('Run',.2),('Run',.6),('Walk',.3),('Walk',.72)]:samples.append((name,t,m.globals(anims[name],t),m.pose(anims[name],t)[0]))
reports=[]
for width in ([.15,.18,.205] if boot_start==.69 else [.15,.17,.18]):
 dense=base.copy()
 for side,sg in [('L',1),('R',-1)]:
  mask=(sg*x>0)&(y<-.69);fa=smooth((-y-boot_start)/width);ta=smooth((z-.085)/.08)*(1-smooth((y+.84)/.04));dense[mask]=0;dense[mask,ids['LowerLeg.'+side]]=1-fa[mask];dense[mask,ids['Foot.'+side]]=fa[mask]*(1-ta[mask]);dense[mask,ids['Toe.'+side]]=fa[mask]*ta[mask]
 ji=np.argsort(dense,axis=1)[:,-4:][:,::-1];ww=np.take_along_axis(dense,ji,axis=1);ww/=ww.sum(1,keepdims=True);affected=(m.pos[m.faces][:,:,1]<-.69).any(1);rows=[]
 for name,t,g,oldp in samples:
  mats=g[m.skin['joints']]@m.ibm;b=np.einsum('vk,vkij->vij',ww,mats[ji]);p=np.einsum('vij,vj->vi',b[:,:3,:3],m.pos)+b[:,:3,3];events,stats=C.scan(p,m.faces,affected);top=sorted(events.values(),key=lambda e:(e['coplanar_overlap_area_m2'],e['intersection_length_m']),reverse=True)[:12];row={'clip_or_transition':name,'time':t,'boot_affected_surface_events':len(events),'sole_position_change_max':float(np.linalg.norm(p[y<-.90]-oldp[y<-.90],axis=1).max()),'minimum_ground_delta':float(p[np.unique(m.faces),1].min()-m.pos[:,1].min()),'top_witnesses':top};rows.append(row);print(json.dumps({'width':width,**{k:v for k,v in row.items() if k!='top_witnesses'}}),flush=True)
 np.savez_compressed(out/f'weights-{width}.npz',joints=ji.astype(np.uint16),weights=ww.astype(np.float32));reports.append({'width':width,'poses':rows});(out/'report.json').write_text(json.dumps({'candidate_sha256':hashlib.sha256(candidate.read_bytes()).hexdigest(),'scope':'Virtual boot-shaft weights only, tested against full model at four gait and four blended poses. Original sole/Toe weights and all motion retained. No final approval.','results':reports},indent=2)+'\n')
