from pathlib import Path
import sys,json,hashlib,numpy as np
H=Path(__file__).resolve().parent;R=H.parents[1];sys.path.insert(0,str(R/'pipeline_tools/deps'));from render_glb import GLB
s=GLB(R/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb');m=GLB(R/'local_rig/character1-slender-rig-v03.glb')
attrs={}
for name,aid in s.primitive['attributes'].items():
 a=s.acc(aid);b=m.acc(m.primitive['attributes'][name]);attrs[name]={'same_shape':a.shape==b.shape,'same_dtype':a.dtype==b.dtype,'array_exact':np.array_equal(a,b),'bytes_exact':a.tobytes()==b.tobytes()}
def rawimg(g,im):
 v=g.j['bufferViews'][im['bufferView']];start=v.get('byteOffset',0);return g.bin[start:start+v['byteLength']]
imgs=[]
for i,(a,b) in enumerate(zip(s.j['images'],m.j['images'])):
 x,y=rawimg(s,a),rawimg(m,b);imgs.append({'index':i,'bytes_exact':x==y,'sha256':hashlib.sha256(x).hexdigest(),'size':len(x)})
r={'source_sha256':hashlib.sha256(s.path.read_bytes()).hexdigest(),'candidate_sha256':hashlib.sha256(m.path.read_bytes()).hexdigest(),'attributes':attrs,'indices_bytes_exact':s.acc(s.primitive['indices']).tobytes()==m.acc(m.primitive['indices']).tobytes(),'materials_exact':s.j['materials']==m.j['materials'],'textures_exact':s.j['textures']==m.j['textures'],'images':imgs,'claim_scope':'Unrepaired fused-hand body trial only; later hand repair has its explicit bounded exception.'}
(H/'source-preservation.json').write_text(json.dumps(r,indent=2)+'\n')
contact=json.loads((H/'contact-temporal-review.json').read_text());intent=json.loads((R/'local_rig/repaired_rig_v01/contact-intent.json').read_text());details={}
for base,duty in [('Walk',.62),('Run',.40)]:
 d=np.load(H/(base.lower()+'-contact-traces.npz'));times=d['times'];period=contact['clips'][base]['duration'];dt=np.diff(times);rows={}
 for side,offset in [('L',0),('R',.5)]:
  p=d[side+'_sole_positions_forward'];sourceids=d[side+'_source_sole_vertices'];heights=p[:,:,1]-contact['ground_y'];phase=(times/period+offset)%1;stance=phase<duty;v=np.diff(p,axis=0)/dt[:,None,None];speed=np.linalg.norm(v[:,:,[0,2]],axis=2);rows[side]=[]
  for eps in [.00025,.0005,.001,.003]:
   valid=(heights[:-1]<=eps)&(heights[1:]<=eps)&(heights[:-1]>=-.001)&(heights[1:]>=-.001)&stance[:-1,None]&stance[1:,None];values=speed[valid]
   worst={'distance':0}
   for j in range(p.shape[1]):
    ix=np.flatnonzero(valid[:,j]);segs=np.split(ix,np.flatnonzero(np.diff(ix)>1)+1) if len(ix) else []
    for seg in segs:
     if len(seg)<2:continue
     a,b=seg[0],seg[-1]+1;dist=float(np.linalg.norm((p[b,j]-p[a,j])[[0,2]]))
     if dist>worst['distance']:worst={'distance':dist,'vertex':int(sourceids[j]),'times':[float(times[a]),float(times[b])],'heights':[float(heights[a,j]),float(heights[b,j])],'max_height_during':float(heights[a:b+1,j].max())}
   rows[side].append({'above_floor_threshold_m':eps,'qualifying_intervals_vertices':int(valid.sum()),'horizontal_velocity_median':float(np.median(values)) if len(values)else None,'horizontal_velocity_p95':float(np.percentile(values,95)) if len(values)else None,'max_contiguous_material_point_drift':worst})
 details[base]=rows
(H/'contact-tolerance-details.json').write_text(json.dumps({'candidate_sha256':r['candidate_sha256'],'method':'Material-point near-contact motion in Forward world space. Thresholds explicitly exclude elevated sole points. Rolling-contact migration must be distinguished from sliding; these measurements are not blanket slip labels.','clips':details},indent=2)+'\n')
print('PRESERVATION',r)
print('TIGHT CONTACT (0.25mm)')
for base,rows in details.items():
 print(base,{s:v[0] for s,v in rows.items()})
print('POSE PARITY')
for base,c in contact['clips'].items():print(base,c['max_forward_inplace_pose_equivalence_error'])
