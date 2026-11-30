"""Independent source-to-visible-cap attribution; diagnostic renders only."""
from pathlib import Path
from types import SimpleNamespace
import hashlib,json,os,sys
import numpy as np
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,render,sheet
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
SRC=ROOT/'local_rig/character1-slender-rig-v07.glb';SHA='7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
assert hashlib.sha256(SRC.read_bytes()).hexdigest()==SHA
m=GLB(SRC);base=GLB(ROOT/'local_rig/hand_repair_candidate_v02.glb');original=GLB(ROOT/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb')
assert np.array_equal(m.pos,base.pos) and np.array_equal(m.faces,base.faces) and np.array_equal(m.uv,base.uv) and np.array_equal(m.norm,base.norm)
a=np.load(ROOT/'local_rig/hand_repair_append_arrays_v02.npz')
nret=len(original.faces)-len(a['removed_face_ids'])
capfaces=nret+np.flatnonzero(a['new_face_is_inner_wall']);caprows=np.unique(m.faces[capfaces])
scope=json.loads((ROOT/'local_rig/hand_repair_scope_v02.json').read_text())
ai=next(i for i,x in enumerate(m.j['animations'])if x['name']=='FingerProbe');p,n=m.pose(ai,7.1)
peak=json.loads((ROOT/'evidence/rig_v07/finger_probe_combined_peak/manifest.json').read_text())
out=HERE/'cap_attribute_trace';out.mkdir(parents=True,exist_ok=True)
faces=np.arange(m.faces.size,dtype=np.uint32).reshape(-1,3);uv=np.full((m.faces.size,2),.5,dtype=np.float32)
for f in capfaces:uv[3*f:3*f+3,0]=.125
tex=np.empty((4,12,3),np.uint8);tex[:]=[170,170,170];tex[:,:4]=[35,220,225]
proxy=SimpleNamespace(path=m.path,faces=faces,uv=uv,tex=tex,pose=lambda *a,**kw:(p[m.faces].reshape(-1,3),n[m.faces].reshape(-1,3)))
renders=[];pixels=[]
def pixel_face(camera,xy):
    az,el=np.radians([camera['angle'],camera['elevation']]);direction=np.array([np.sin(az)*np.cos(el),np.sin(el),np.cos(az)*np.cos(el)])
    right=np.cross([0,1,0],direction);right/=np.linalg.norm(right);up=np.cross(direction,right);c=np.array(camera['center_m']);scale=(1100-65)/camera['span_m']
    screen=np.column_stack(((p-c)@right*scale+550,-(p-c)@up*scale+550,-(p-c)@direction));tr=screen[m.faces];q=np.asarray(xy)+.5
    ids=np.flatnonzero(np.all(tr[:,:,:2].min(1)<=q,axis=1)&np.all(tr[:,:,:2].max(1)>=q,axis=1));tri=tr[ids]
    x,y=q;aa,bb,cc=tri[:,0,:2],tri[:,1,:2],tri[:,2,:2]
    den=(bb[:,1]-cc[:,1])*(aa[:,0]-cc[:,0])+(cc[:,0]-bb[:,0])*(aa[:,1]-cc[:,1])
    safe=np.abs(den)>1e-15;ids=ids[safe];tri=tri[safe];aa=aa[safe];bb=bb[safe];cc=cc[safe];den=den[safe]
    w0=((bb[:,1]-cc[:,1])*(x-cc[:,0])+(cc[:,0]-bb[:,0])*(y-cc[:,1]))/den
    w1=((cc[:,1]-aa[:,1])*(x-cc[:,0])+(aa[:,0]-cc[:,0])*(y-cc[:,1]))/den
    bary=np.column_stack((w0,w1,1-w0-w1));inside=np.all(bary>=-1e-10,axis=1)
    ids=ids[inside];tri=tri[inside];bary=bary[inside]
    if not len(ids):return {'pixel_xy':xy,'surface':None}
    z=np.einsum('ij,ij->i',bary,tri[:,:,2]);j=int(np.argmin(z));f=int(ids[j]);b=bary[j];rows=m.faces[f];is_cap=bool(f in capfaces)
    return {'pixel_xy':xy,'face':f,'is_appended_cap':is_cap,'rows':rows.tolist(),'pixel_barycentric':b.tolist(),'posed_position_m':(b@p[rows]).tolist(),'rest_positions_m':m.pos[rows].tolist(),'uv':m.uv[rows].tolist(),'normals_rest':m.norm[rows].tolist(),'source_face_id':int(a['new_face_source_ids'][f-nret])if f>=nret else 'retained_original'}
for capture in peak['captures']:
    side,view=capture['side'],capture['view'];camera=capture['camera'];f=out/f'{side}-{view}-cap-cyan.png'
    render(proxy,f,angle=camera['angle'],elevation=camera['elevation'],center=np.array(camera['center_m']),span=camera['span_m'],size=(1100,1100),caption=f'v07 FingerProbe7.1 | {side} {view} | appended inner walls cyan')
    renders.append(f)
    if view=='palmar':
        coordinates={'L':[(770,471),(768,624),(752,745),(803,638),(813,765)],'R':[(346,467),(338,603),(362,750),(280,635),(300,770)]}[side]
        pixels.append({'side':side,'view':view,'traces':[pixel_face(camera,xy)for xy in coordinates]})
sheet(renders,out/'six-cap-attribution-views.jpg',columns=3,thumb=(500,500))
slotdata=[]
for slot in scope['slots']:
    u=np.array(slot['authored_cap_uv'],np.float32)
    mask=np.all(m.uv[caprows]==u,axis=1);rows=caprows[mask]
    fs=capfaces[np.all(np.isin(m.faces[capfaces],rows),axis=1)]
    slotdata.append({'slot':slot['name'],'uv':u.tolist(),'uv_source_original_vertex':slot['uv_sample_original_vertex'],'cap_rows':len(rows),'cap_faces':len(fs),'face_ids':fs.tolist(),'unique_cap_uv_count':len(np.unique(m.uv[rows],axis=0)),'unique_authored_normal_count':len(np.unique(m.norm[rows],axis=0))})
data={'candidate_sha256':SHA,'repaired_source_sha256':hashlib.sha256(base.path.read_bytes()).hexdigest(),'original_source_sha256':hashlib.sha256(original.path.read_bytes()).hexdigest(),'geometry_normal_uv_arrays_exact_to_repair_v02':True,'retained_original_face_count':nret,'cap_face_count':len(capfaces),'cap_row_count':len(caprows),'unique_cap_uv_count':len(np.unique(m.uv[caprows],axis=0)),'cap_attribute_origin':'Added repair sidewalls, every slot is mapped to one exact UV sample from an original brown-glove vertex; this does not provide spatial texture variation. Normals are authored wall normals, not a separate material.','slots':slotdata,'pixel_surface_traces':pixels,'captures':[{'path':str(f.relative_to(ROOT)),'sha256':hashlib.sha256(f.read_bytes()).hexdigest()}for f in renders],'limits':'Diagnostic colors identify actual added surfaces. They do not change geometry, establish an ideal cap shape, or prove an attribute-only repair will pass. Pixel barycentric traces use the same orthographic projection with float64 triangle containment.','candidate_unchanged':hashlib.sha256(SRC.read_bytes()).hexdigest()==SHA}
(out/'cap-attribute-provenance.json').write_text(json.dumps(data,indent=2)+'\n')
print(json.dumps({'cap_faces':len(capfaces),'cap_rows':len(caprows),'unique_uvs':len(np.unique(m.uv[caprows],axis=0)),'traces':pixels},indent=2))
