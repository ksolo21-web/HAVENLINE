import sys,pathlib,json,hashlib,math
import numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0,'/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts')
from render_glb import GLB
def images(m):
 d=[]
 for i in m.j.get('images',[]):
  v=m.j['bufferViews'][i['bufferView']];s=v.get('byteOffset',0);b=m.bin[s:s+v['byteLength']];d.append(hashlib.sha256(b).hexdigest())
 return d
def angle(a,b):
 n=np.linalg.norm(a)*np.linalg.norm(b)
 return None if n<1e-12 else float(np.degrees(np.arccos(np.clip(a@b/n,-1,1))))
src=pathlib.Path(sys.argv[1]);ref=pathlib.Path(sys.argv[2]);out=pathlib.Path(sys.argv[3]);out.parent.mkdir(exist_ok=True,parents=True)
m=GLB(src);r=GLB(ref);rest=m.pose()[0];rp=r.pose()[0];lo=rest.min(0);hi=rest.max(0);h=float(hi[1]-lo[1]);names=[m.j['nodes'][i].get('name',str(i)) for i in m.skin['joints']]
d1=cKDTree(rest).query(rp)[0];d2=cKDTree(rp).query(rest)[0]
result={'candidate':{'path':str(src.resolve()),'sha256':hashlib.sha256(src.read_bytes()).hexdigest()},'reference':{'path':str(ref.resolve()),'sha256':hashlib.sha256(ref.read_bytes()).hexdigest()},'inventory':{'vertices':len(m.pos),'triangles':len(m.faces),'joints':names,'clips':[a.get('name') for a in m.j.get('animations',[])],'bounds':[lo.tolist(),hi.tolist()]},'preservation':{'max_nearest_vertex_both_directions':float(max(d1.max(),d2.max())),'same_vertex_count':len(rest)==len(rp),'same_triangle_count':len(m.faces)==len(r.faces),'texture_image_hashes_identical':images(m)==images(r),'images':images(m),'source_images':images(r)},'weights':{'max_sum_error':float(abs(m.weights.sum(1)-1).max()),'min_weight':float(m.weights.min()),'max_weight':float(m.weights.max()),'finite':bool(np.isfinite(m.weights).all()),'joint_weighted_vertex_counts':{n:int(((m.joints==i)&(m.weights>1e-6)).any(1).sum()) for i,n in enumerate(names)}},'clips':[],'limitations':['Contact heights and sole flex are measured physical material regions, not an automatic visual pass.','Complete whole-surface self-intersection scans are not implemented here; corresponding gate remains UNTESTED absent independent evaluator evidence.']}
parts={}
for side,sgn in [('L',1),('R',-1)]:
 ids=np.where((rest[:,0]*sgn>h*.015)&(rest[:,1]<lo[1]+h*.025))[0]
 z=rest[ids,2];qs=np.quantile(z,[.2,.58,.78,.90])
 parts[side]={'sole':ids,'heel':ids[z<qs[0]],'ball':ids[(z>qs[1])&(z<qs[2])],'toe':ids[z>qs[3]]}
result['sole_material_regions']={s:{k:v.tolist() for k,v in ps.items()} for s,ps in parts.items()}
for ai,a in enumerate(m.j.get('animations',[])):
 start=min(float(m.acc(s['input'])[0,0]) for s in a['samplers']);end=m.duration(ai);tt=np.linspace(start,end,max(2,math.ceil((end-start)*120)+1))
 stats=[];joint_tracks=[];pfirst=plast=None
 for t in tt:
  p,n=m.pose(ai,float(t));g=m.globals(ai,float(t));joint_tracks.append(g[m.skin['joints'],:3,3]);item={'t':float(t),'floor_min':float(p[:,1].min())}
  for s,reg in parts.items():
   landmarks={k:p[v].mean(0) for k,v in reg.items() if k!='sole'}
   item[s]={'sole_min':float(p[reg['sole'],1].min()),'sole_max':float(p[reg['sole'],1].max()),'heel':landmarks['heel'].tolist(),'ball':landmarks['ball'].tolist(),'toe':landmarks['toe'].tolist(),'sole_flex_degrees':angle(landmarks['ball']-landmarks['heel'],landmarks['toe']-landmarks['ball'])}
  stats.append(item)
  if pfirst is None:pfirst=p.copy()
  plast=p.copy()
 jt=np.array(joint_tracks);travel=np.median(plast-pfirst,axis=0);travel[1]=0;residual=np.linalg.norm((plast-pfirst)-travel,axis=1)
 velocity=np.diff(jt,axis=0)/np.diff(tt)[:,None,None];acceleration=np.diff(velocity,axis=0)/(tt[1]-tt[0])
 c={'name':a.get('name'),'start':start,'end':end,'sample_hz':120,'sample_count':len(tt),'floor_min':min(x['floor_min'] for x in stats),'floor_max_of_frame_minima':max(x['floor_min'] for x in stats),'estimated_horizontal_travel':travel.tolist(),'loop_aligned_vertex_max':float(residual.max()),'max_joint_velocity':float(np.linalg.norm(velocity,axis=2).max()),'max_joint_acceleration':float(np.linalg.norm(acceleration,axis=2).max()) if len(acceleration) else None,'measurements':stats}
 for s in parts:
  flex=[x[s]['sole_flex_degrees'] for x in stats if x[s]['sole_flex_degrees'] is not None]
  c[s+'_sole_flex_range']=[min(flex),max(flex)] if flex else None
 result['clips'].append(c)
out.write_text(json.dumps(result,indent=2));print(json.dumps({k:v for k,v in result.items() if k not in ['sole_material_regions','clips']}));print(json.dumps({'clips':[{k:v for k,v in c.items() if k!='measurements'} for c in result['clips']]}))
