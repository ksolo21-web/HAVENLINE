from pathlib import Path
import sys,json,hashlib
import numpy as np
H=Path(__file__).resolve().parent;R=H.parents[1];sys.path.insert(0,str(R/'pipeline_tools/deps'))
from render_glb import GLB
paths={'source':R/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb','repair':R/'local_rig/hand_repair_candidate_v02.glb','rig':R/'local_rig/character1-slender-rig-v05.glb'}
expected={'source':'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634','repair':'fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929','rig':'52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'}
models={}
for k,p in paths.items():
 assert hashlib.sha256(p.read_bytes()).hexdigest()==expected[k],k
 models[k]=GLB(p)
s,m,r=models['source'],models['repair'],models['rig'];n=len(s.pos)
fm=np.load(R/'local_rig/hand_repair_candidate_v02.repair-face-map.npz');keep=fm['retained_source_face_ids'];drop=fm['removed_source_face_ids'];scope=json.loads((R/'local_rig/hand_repair_scope_v02.json').read_text())
def inside(p):
 out=np.zeros(p.shape[:-1],bool)
 for b in scope['regions']:out|=((p>=np.array(b['bounds_min'])-1e-7)&(p<=np.array(b['bounds_max'])+1e-7)).all(-1)
 return out
attrs={}
for a,aid in s.primitive['attributes'].items():
 x=s.acc(aid);y=m.acc(m.primitive['attributes'][a]);z=r.acc(r.primitive['attributes'][a]);attrs[a]={'all_original_rows_bytes_exact':x.tobytes()==y[:len(x)].tobytes(),'repair_to_rig_all_rows_bytes_exact':y.tobytes()==z.tobytes()}
def imbytes(g,i):
 v=g.j['bufferViews'][g.j['images'][i]['bufferView']];o=v.get('byteOffset',0);return g.bin[o:o+v['byteLength']]
images=[]
for i in range(len(s.j['images'])):
 a,b,c=[imbytes(x,i) for x in [s,m,r]];images.append({'index':i,'source_repair_rig_identical':a==b==c,'sha256':hashlib.sha256(a).hexdigest()})
def topology(g):
 u,inv=np.unique(g.pos,axis=0,return_inverse=True);f=inv[g.faces];edges=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);oriented=edges[:,0]<edges[:,1];edges.sort(1);e,ix,c=np.unique(edges,axis=0,return_inverse=True,return_counts=True);polarity=np.bincount(ix,weights=np.where(oriented,1,-1));cross=np.cross(g.pos[g.faces[:,1]]-g.pos[g.faces[:,0]],g.pos[g.faces[:,2]]-g.pos[g.faces[:,0]]);area=np.linalg.norm(cross,axis=1)*.5;sf=np.sort(f,axis=1)
 return {'referenced_welded_vertices':int(len(np.unique(f))),'faces':len(f),'boundary_edges':int((c==1).sum()),'nonmanifold_edges':int((c>2).sum()),'inconsistent_two_face_orientation':int(((c==2)&(polarity!=0)).sum()),'collapsed_faces':int(((f[:,0]==f[:,1])|(f[:,0]==f[:,2])|(f[:,1]==f[:,2])).sum()),'zero_area_faces':int((area==0).sum()),'duplicate_geometric_faces':int(len(sf)-len(np.unique(sf,axis=0))),'minimum_area':float(area.min())}
newfaces=m.faces[len(keep):];removedp=s.pos[s.faces[drop]];newp=m.pos[newfaces]
result={'hashes':expected,'source_unchanged':True,'attributes':attrs,'face_map_partition_exact':np.array_equal(np.sort(np.r_[keep,drop]),np.arange(len(s.faces))),'retained_original_face_triplets_exact':np.array_equal(m.faces[:len(keep)],s.faces[keep]),'all_removed_triangles_inside_hand_bounds':bool(inside(removedp).all()),'all_added_triangles_inside_hand_bounds':bool(inside(newp).all()),'all_original_outside_faces_retained':bool(np.isin(np.flatnonzero(~inside(s.pos[s.faces]).all(1)),keep).all()),'all_appended_positions_inside_hand_bounds':bool(inside(m.pos[n:]).all()),'repair_to_rig_faces_bytes_exact':m.faces.tobytes()==r.faces.tobytes(),'counts':{'source_vertices':n,'appended_vertices':len(m.pos)-n,'removed_faces':len(drop),'retained_faces':len(keep),'added_faces':len(newfaces)},'actual_affected_bounds':{'removed_original_faces':[removedp.min((0,1)).tolist(),removedp.max((0,1)).tolist()],'added_faces':[newp.min((0,1)).tolist(),newp.max((0,1)).tolist()]},'material_metadata':{k:s.j.get(k)==m.j.get(k)==r.j.get(k) for k in ['materials','textures','samplers']},'images':images,'source_topology':topology(s),'repair_topology':topology(m),'static_visual_review':{'actual_views_inspected':14,'sheets':['evidence/hand_repair/v02/L_before_after.jpg','evidence/hand_repair/v02/R_before_after.jpg','evidence/hand_repair/v02/full_front_before_after.jpg'],'finding':'Original glove outer length, bulk, texture, thumb, palm, wrist and cuff remain recognizable and matched; three narrow brown inner-walled slots per hand are visible. New sidewalls are intentionally authored using original atlas; global geometry parity is not claimed.','articulation_status':'UNTESTED_IN_STATIC_REVIEW'},'not_approved':['motion/function','self-intersection clearance','render-engine material fidelity']}
result['bind_rest_pose_max_error_m']=float(np.linalg.norm(r.pose()[0]-m.pose()[0],axis=1).max());result['static_visual_review']['reuse_basis']='Exact v02 static source arrays/materials preserved in v05; current bind-rest error separately evaluated.'
checks=[result['bind_rest_pose_max_error_m']<1e-6,result['face_map_partition_exact'],result['retained_original_face_triplets_exact'],result['all_removed_triangles_inside_hand_bounds'],result['all_added_triangles_inside_hand_bounds'],result['all_original_outside_faces_retained'],result['all_appended_positions_inside_hand_bounds'],result['repair_to_rig_faces_bytes_exact'],*result['material_metadata'].values(),*[v for a in attrs.values() for v in a.values()],*[x['source_repair_rig_identical'] for x in images]]
t=result['repair_topology'];checks.extend(t[k]==0 for k in ['boundary_edges','nonmanifold_edges','inconsistent_two_face_orientation','collapsed_faces','zero_area_faces','duplicate_geometric_faces'])
result['static_bounded_preservation_and_topology_pass']=all(checks);result['whole_rig_approved']=False
(H/'bounded-repair-independent-verification.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps({'static_gate':result['static_bounded_preservation_and_topology_pass'],'counts':result['counts'],'topology':t,'bounds':result['actual_affected_bounds']}),flush=True)
