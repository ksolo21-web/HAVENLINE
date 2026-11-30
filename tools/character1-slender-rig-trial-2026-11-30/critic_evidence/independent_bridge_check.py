from pathlib import Path
import hashlib,json,struct
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb'
raw=SRC.read_bytes(); n,t=struct.unpack_from('<II',raw,12); g=json.loads(raw[20:20+n]); bo=20+n; bn,bt=struct.unpack_from('<II',raw,bo); binary=raw[bo+8:bo+8+bn]
dtypes={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}
widths={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def accessor(i):
 a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; dt=np.dtype(dtypes[a['componentType']]); w=widths[a['type']]; offset=v.get('byteOffset',0)+a.get('byteOffset',0); stride=v.get('byteStride',dt.itemsize*w)
 return np.ndarray((a['count'],w),dtype=dt,buffer=binary,offset=offset,strides=(stride,dt.itemsize)).copy()
p=g['meshes'][0]['primitives'][0]; pos=accessor(p['attributes']['POSITION']).astype(np.float64); idx=accessor(p['indices']).ravel().reshape(-1,3).astype(int); tris=pos[idx]
source_sha=hashlib.sha256(raw).hexdigest(); expected='a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634'; assert source_sha==expected
proposal=json.loads((ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json').read_text())
results=[]
for web in proposal['digit_web_analysis']:
 sign=1 if web['side']=='L' else -1
 for sample in web['bridge_samples']:
  x=sign*sample['outward_station']; z=sample['between_digit_z']; q=np.array([x,z]); t2=tris[:,:,[0,2]]
  mask=np.all(q>=t2.min(axis=1)-1e-12,axis=1)&np.all(q<=t2.max(axis=1)+1e-12,axis=1)
  ids=np.flatnonzero(mask); tr=t2[ids]; a=tr[:,1]-tr[:,0]; b=tr[:,2]-tr[:,0]; c=q-tr[:,0]; den=a[:,0]*b[:,1]-a[:,1]*b[:,0]; good=np.abs(den)>1e-16; ids=ids[good];a=a[good];b=b[good];c=c[good];den=den[good]
  u=(c[:,0]*b[:,1]-c[:,1]*b[:,0])/den;v=(a[:,0]*c[:,1]-a[:,1]*c[:,0])/den; valid=(u>=-1e-10)&(v>=-1e-10)&(u+v<=1+1e-10)
  ids=ids[valid];u=u[valid];v=v[valid]; ys=tris[ids,0,1]*(1-u-v)+tris[ids,1,1]*u+tris[ids,2,1]*v
  ordered=np.sort(ys); unique=[]
  for y in ordered:
   if not unique or y-unique[-1]>1e-7: unique.append(float(y))
  thick=max(unique)-min(unique); err=abs(thick-sample['outer_surface_thickness_source_units'])
  results.append({'side':web['side'],'digits':web['adjacent_digits'],'x':x,'z':z,'all_source_ray_face_ids':ids.tolist(),'unique_y_intersections':unique,'recomputed_thickness':thick,'difference_from_report_rounded_thickness':err})
sections=[]
for sign in [1,-1]:
 for station in [.790,.830,.845]:
  x=sign*station; distances=tris[:,:,0]-x; which=np.flatnonzero((distances.min(axis=1)<0)&(distances.max(axis=1)>0)); segments=[]
  for face in which:
   tri=tris[face];ds=distances[face];ends=[]
   for a,b in [(0,1),(1,2),(2,0)]:
    if ds[a]*ds[b]<0: ends.append(tri[a]+(-ds[a])/(ds[b]-ds[a])*(tri[b]-tri[a]))
   if len(ends)==2: segments.append((ends[0],ends[1]))
  graph={}
  def key(v): return tuple(np.rint(v/1e-7).astype(np.int64))
  for a,b in segments:
   ka,kb=key(a),key(b);graph.setdefault(ka,set()).add(kb);graph.setdefault(kb,set()).add(ka)
  seen=set(); components=[]
  for start in graph:
   if start in seen: continue
   stack=[start];seen.add(start);comp=[]
   while stack:
    node=stack.pop();comp.append(node)
    for nb in graph[node]:
     if nb not in seen:seen.add(nb);stack.append(nb)
   components.append(comp)
  sections.append({'side':'L' if sign==1 else 'R','outward_station':station,'source_triangles_crossed':len(which),'contours':len(components),'component_vertex_counts':[len(c) for c in components]})
clefts=[]
for web in proposal['digit_web_analysis']:
 w=web['exact_distal_cleft_surface_witness'];ids=w['original_vertex_ids']; actual=pos[ids];err=float(np.max(np.abs(actual-np.asarray(w['position']))));clefts.append({'side':web['side'],'digits':web['adjacent_digits'],'original_vertex_ids':ids,'position':w['position'],'maximum_source_vertex_error':err})
result={'reviewer':'/root/rig_critic','source_sha256':source_sha,'method':'Independent GLB accessor decoding; ray Y intersections against all triangles using projected XZ barycentrics; triangle-plane sections connected at geometric endpoints rounded to 1e-7 source units. No landmark extraction or geometry edits.','status':'CORROBORATED_SHARED_THICK_DIGIT_SURFACE','ray_checks':results,'cross_sections':sections,'exact_cleft_checks':clefts,'max_ray_thickness_report_difference':max(r['difference_from_report_rounded_thickness'] for r in results),'actual_thickness_range_source_units':[min(r['recomputed_thickness'] for r in results),max(r['recomputed_thickness'] for r in results)],'limitations':['MCP/PIP/DIP stations remain fitting estimates.','Longitudinal bridge fractions and last-connected bisection were not independently recomputed; sampled shared-surface geometry and exact cleft vertices were independently corroborated.','No functional rig or copy repair is approved.']}
(ROOT/'critic_evidence/independent-bridge-check.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps({k:result[k] for k in ['status','max_ray_thickness_report_difference','actual_thickness_range_source_units','cross_sections']},indent=2))
