"""Triangulated checks on the default forester's mounted Godot harvesting poses."""
from pathlib import Path
import os,json,struct,ctypes,hashlib
import numpy as np
import sys
folder=Path(sys.argv[1]); parent=Path('/dev/shm/t09-fuel-audio/game'); native=json.loads((folder/'Native.json').read_text())
pointer=np.ctypeslib.ndpointer(dtype=np.float64,ndim=3,flags='C_CONTIGUOUS')
dll=ctypes.CDLL('/dev/shm/t09-fuel/critic/cross.so');dll.pairs.argtypes=[pointer,ctypes.c_int,pointer,ctypes.c_int];dll.pairs.restype=ctypes.c_int
class GLB:
 def __init__(self,path):
  raw=path.read_bytes();size=struct.unpack_from('<I',raw,12)[0];self.j=json.loads(raw[20:20+size]);self.bin=raw[28+size:];self.sha=hashlib.sha256(raw).hexdigest()
 def acc(self,key):
  a=self.j['accessors'][key];b=self.j['bufferViews'][a['bufferView']];types={5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'};dt=np.dtype(types[a['componentType']]);w={'SCALAR':1,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.ndarray((a['count'],w),dt,self.bin,a.get('byteOffset',0)+b.get('byteOffset',0),strides=(b.get('byteStride',w*dt.itemsize),dt.itemsize))
def occurs(body,tool,blo,bhi,tlo,thi):
 if not len(body) or not len(tool):return False
 keep=((blo<=thi.max(0))&(bhi>=tlo.min(0))).all(1)
 if not keep.any():return False
 ok=((tlo<=bhi[keep].max(0))&(thi>=blo[keep].min(0))).all(1)
 if not ok.any():return False
 t=np.ascontiguousarray(tool[ok],dtype='float64');b=np.ascontiguousarray(body[keep],dtype='float64')
 return bool(dll.pairs(t,len(t),b,len(b)))
asset=lambda key:parent/key.removeprefix('res://')
body=GLB(asset(native['body'])); skin=body.j['skins'][0];bones=[body.j['nodes'][k]['name'] for k in skin['joints']];order=[native['bones'].index(k) for k in bones]
v=[];idx=[];weight=[];joints=[]
for prim in body.j['meshes'][0]['primitives']:
 attrs=prim['attributes']; offsets=sum(len(x) for x in v);pts=body.acc(attrs['POSITION']);v.append(pts);idx.append(offsets+body.acc(prim['indices']).reshape(-1,3).astype(int));weight.append(body.acc(attrs['WEIGHTS_0']));joints.append(body.acc(attrs['JOINTS_0']))
v=np.vstack(v);idx=np.vstack(idx);joints=np.vstack(joints);weight=np.vstack(weight);mat=body.acc(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
q=np.c_[v,np.ones(len(v))];rest=np.einsum('nkij,nj->nki',mat[joints],q)*weight[:,:,None]
dominant=np.argmax((weight[:,:,None]*(joints[:,:,None]==np.arange(len(bones))[None,None,:])).sum(axis=1)[idx].sum(axis=1),axis=1)
groups={'left_glove':(dominant==bones.index('Palm.L')),'right_glove':(dominant==bones.index('Palm.R'))}
groups['rest_of_body']=~(groups['left_glove']|groups['right_glove'])
report={'body_asset':native['body'],'body_sha256':body.sha,'body_triangles':len(idx),'face_partition':{n:int(k.sum()) for n,k in groups.items()},'source_scene':native['game_scene'],'method':'Skin matrices and rendered GLB inverse bind poses. Each triangle is assigned to the joint with the highest total skin weight across all three vertices. Every indexed triangle and the entire solid prop are covered. Proper edge-over-triangle crossing tests, including both directions. An incidental coplanar touch alone is not counted.','sample_hz':120,'results':{}}
for action,path in native['tool_sources'].items():
 tool=GLB(asset(path)); prim=tool.j['meshes'][0]['primitives'][0]; ti=tool.acc(prim['indices']).reshape(-1,3);tp=tool.acc(prim['attributes']['POSITION'])[ti].astype(float);center=tp.mean(1)
 top=(center[:,1]>.45); parts={'whole':np.ones(len(ti),dtype=bool),'head':top,'shaft_at_hands':((center[:,1]>.0-1.05)&(center[:,1]<.36))}
 tlo=tp.min(1);thi=tp.max(1)
 bank={k:(tp[v],tlo[v],thi[v]) for k,v in parts.items()}
 shape=np.fromfile(folder/(action+'.bin'),'<f4').reshape(-1,2+len(order)*12); rows=shape[:,2:].reshape(-1,len(order),4,3).transpose(0,1,3,2)[:,order]
 obs={'left_glove_on_shaft':[],'right_glove_on_shaft':[],'non_glove_intersections':[],'tool_head_hits_glove':[]}; detail={}
 for i,pose in enumerate(rows):
  actor=np.einsum('nkij,nkj->ni',pose[joints],rest); drawn=actor[idx];lo=drawn.min(1);hi=drawn.max(1)
  def hit(mask,section):return occurs(drawn[mask],bank[section][0],lo[mask],hi[mask],bank[section][1],bank[section][2])
  for name in ('left_glove','right_glove'):
   if hit(groups[name],'shaft_at_hands'):obs[name+'_on_shaft'].append(i)
   if hit(groups[name],'head'):obs['tool_head_hits_glove'].append(i)
  if hit(groups['rest_of_body'],'whole'):
   obs['non_glove_intersections'].append(i)
   for j,bone in enumerate(bones):
    if bone in ('Palm.R','Palm.L'):continue
    if hit(dominant==j,'whole'):detail.setdefault(bone,[]).append(i)
 details={k:[round(float(shape[i,1]),4) for i in ids] for k,ids in detail.items()}
 row={'tool':path,'sha256':tool.sha,'prop_triangles':len(ti),'phase_range':[float(shape[0,1]),float(shape[-1,1])],'samples':len(shape),'triangle_y_section_tool_local':{'head':'>0.45 m','two_hand_shaft_band':'-1.05 to +0.36 m'},'counts':{k:len(set(x)) for k,x in obs.items()},'off_glove_bones_and_phases':details,'non_gripping_phase_by_hand':{n:[round(float(shape[k,1]),4)for k in range(len(shape)) if k not in obs[n+'_on_shaft']] for n in ('left_glove','right_glove')}}
 row['pass']=len(obs['left_glove_on_shaft'])==len(shape)==len(obs['right_glove_on_shaft']) and not obs['non_glove_intersections'] and not obs['tool_head_hits_glove'];report['results'][action]=row
 print(action,row['counts'],row['pass'],flush=True)
(folder/'Full-mesh-contact.json').write_text(json.dumps(report,indent=2)+'\n')
