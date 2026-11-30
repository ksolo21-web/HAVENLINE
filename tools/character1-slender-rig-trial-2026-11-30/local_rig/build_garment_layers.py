#!/usr/bin/env python3
"""Bounded garment separation prototype; preserves every existing rest triangle.

The source seam is copied/reindexed, never deleted. Explicit internal coat
lining and upper trouser walls close each layer. A layer ID prevents deliberate
coincident seam positions from being welded back together by bind preparation.
This is a builder prototype, not an approved asset.
"""
from pathlib import Path
import sys,json,hashlib,copy,struct,os
from types import SimpleNamespace
import numpy as np
from scipy.optimize import isotonic_regression
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT/'pipeline_tools'),str(ROOT/'pipeline_tools/deps')]
from inspect_glb_source import SourceGLB
from render_glb import GLB,render,sheet
import triangle_collision as C

def smooth(t):
 t=np.clip(t,0,1);return t*t*(3-2*t)

def radial_limit(tri,heights,angles):
 """First positive source-coat ray crossing at the actual height/azimuth."""
 e1=tri[:,1]-tri[:,0];e2=tri[:,2]-tri[:,0];lo=tri[:,:,1].min(1);hi=tri[:,:,1].max(1);result=[]
 for y,a in zip(heights,angles):
  selected=(lo<=y)&(hi>=y);v0=tri[selected,0];ee1=e1[selected];ee2=e2[selected];direction=np.array([np.cos(a),0,np.sin(a)]);h=np.cross(direction,ee2);det=np.einsum('ij,ij->i',ee1,h);valid=np.abs(det)>1e-12;inv=np.divide(1.,det,out=np.zeros_like(det),where=valid);s=np.array([0.,y,0.])-v0;u=inv*np.einsum('ij,ij->i',s,h);q=np.cross(s,ee1);v=inv*(q@direction);t=inv*np.einsum('ij,ij->i',ee2,q);valid&=(u>=-1e-8)&(v>=-1e-8)&(u+v<=1+1e-8)&(t>0)
  result.append(float(t[valid].min()) if valid.any() else np.nan)
 return np.array(result)

def topology(pos,faces,layers):
 _,inv=np.unique(np.column_stack((pos,layers)),axis=0,return_inverse=True);f=inv[faces];raw=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);edges=np.sort(raw,axis=1);u,ix,c=np.unique(edges,axis=0,return_inverse=True,return_counts=True);sg=np.where(raw[:,0]<raw[:,1],1,-1);net=np.bincount(ix,weights=sg,minlength=len(u));duplicate=np.unique(np.sort(f,axis=1),axis=0,return_counts=True)[1]
 return {'referenced_vertices':int(len(np.unique(f))),'boundary_edges':int((c==1).sum()),'nonmanifold_edges':int((c>2).sum()),'orientation_conflicts':int(((c==2)&(net!=0)).sum()),'collapsed_faces':int((np.diff(np.sort(f,axis=1),axis=1)==0).any(1).sum()),'duplicate_faces':int((duplicate-1).sum())}

def main():
 out=ROOT/'evidence/garment_seam_proposal/v03_closed';out.mkdir(parents=True,exist_ok=True)
 source=ROOT/'local_rig/hand_repair_candidate_v02.glb';sourcehash=hashlib.sha256(source.read_bytes()).hexdigest();src=SourceGLB(source);model=GLB(source);oldpos=model.pos.astype(np.float32);oldnorm=model.norm.astype(np.float32);olduv=model.uv.astype(np.float32);oldfaces=model.faces.astype(np.int64)
 proposal=np.load(ROOT/'evidence/garment_seam_proposal/v01/proposal.npz');wp=proposal['positions'];wt=proposal['triangles'];loop=proposal['loop_0'];facelayer=proposal['face_layer'];inverse=proposal['original_to_unique'];n=len(oldpos);N=len(loop);loopset=set(map(int,loop))
 oldlayer=np.ones(n,np.uint8);oldlayer[np.unique(oldfaces[facelayer==0])]=2;seamrows=np.flatnonzero(np.isin(inverse,loop));oldlayer[seamrows]=1
 # Only source accessor rows actually used on the trouser side are copied.
 pantsused=np.unique(oldfaces[facelayer==0]);duplicate=np.intersect1d(seamrows,pantsused);dupmap=np.arange(n,dtype=np.int64);dupmap[duplicate]=n+np.arange(len(duplicate));faces=oldfaces.copy();faces[facelayer==0]=dupmap[faces[facelayer==0]]
 positions=[oldpos,oldpos[duplicate]];normals=[oldnorm,oldnorm[duplicate]];uvs=[olduv,olduv[duplicate]];layers=[oldlayer,np.full(len(duplicate),2,np.uint8)];donor=[np.arange(n,dtype=np.int64),duplicate];addedfaces=[];addedlabels=[];extensions=[];ray_misses=[];count=n+len(duplicate)
 # Existing source UV whose base colour is a dark navy: keep all texture bytes.
 tex=model.tex.astype(float);target=np.array([28,43,57]);dist=((tex[...,:3]-target)**2).sum(2);ty,tx=np.unravel_index(np.argmin(dist),dist.shape);constantuv=np.array([(tx+.5)/tex.shape[1],1-(ty+.5)/tex.shape[0]],np.float32)
 a=np.unwrap(np.arctan2(wp[loop,2],wp[loop,0]));direction=1 if np.median(np.diff(a))>0 else -1;mon=direction*a;epsilon=.001;fixed=isotonic_regression(mon-np.arange(N)*epsilon).x+np.arange(N)*epsilon;fixed*=direction;r0=np.linalg.norm(wp[loop][:,[0,2]],axis=1);coat_tri=wp[wt[facelayer==1]].astype(float)
 # Find the directed source coat boundary so every newly joined face has
 # opposite edge winding. This also handles a clockwise/anticlockwise loop.
 firsta,firstb=map(int,loop[:2]);incident=np.flatnonzero((np.isin(wt,[firsta,firstb]).sum(1)==2)&(facelayer==1));assert len(incident)==1
 t=wt[incident[0]];coat_forward=any(int(t[k])==firsta and int(t[(k+1)%3])==firstb for k in range(3))
 for label,code,top,shrink in [('coat_lining',1,.14,.18),('trouser_continuation',2,.10,.25)]:
  rows=[]
  for v in loop:
   candidates=np.flatnonzero(inverse==v)
   if code==1:use=candidates[np.isin(candidates,np.unique(oldfaces[facelayer==1]))][0]
   else:use=dupmap[candidates[np.isin(candidates,pantsused)][0]]
   rows.append(int(use))
  rings=[np.asarray(rows,np.int64)];ringpos=[wp[loop].astype(float)]
  for alpha in np.r_[.005,.015,.035,np.linspace(0,1,17)[1:]]:
   y=(1-alpha)*wp[loop,1]+alpha*top
   # Both layers use the same source-derived height coordinate. The trouser
   # wall moves further inward from the common seam, without two unrelated
   # angular/vertical loft parameterizations crossing each other.
   coat_alpha=(y-wp[loop,1])/(.14-wp[loop,1]);angle=(1-smooth(coat_alpha))*a+smooth(coat_alpha)*fixed;limit=radial_limit(coat_tri,y,angle)
   missing=~np.isfinite(limit)
   if missing.any():
    # Immediately above a slanted seam edge a horizontal ray can leave the
    # open source partition. Use its exact seam radius only for this collar;
    # the complete authored triangles still undergo the full collision gate.
    if alpha>.04:raise RuntimeError(f'No source coat radial surface for {label} at {alpha}')
    ray_misses.append({'layer':label,'alpha':float(alpha),'loop_rows':np.flatnonzero(missing).tolist(),'fallback':'Exact local seam radius before inward collar displacement'});limit[missing]=r0[missing]
   collar=.004*(1-np.exp(-coat_alpha/.01));gap=.006*smooth(coat_alpha/.20)
   radius=np.minimum(r0*(1-.18*coat_alpha)-collar,limit-gap)
   if code==2:radius-=.008*(1-np.exp(-coat_alpha/.015))
   q=np.column_stack((radius*np.cos(angle),y,radius*np.sin(angle))).astype(np.float32);rid=np.arange(count,count+N,dtype=np.int64);count+=N;rings.append(rid);ringpos.append(q);positions.append(q);normals.append(np.zeros_like(q));uvs.append(np.tile(constantuv,(N,1)));layers.append(np.full(N,code,np.uint8));donor.append(np.full(N,-1,np.int64))
  center=np.array([[0,top,0]],np.float32);centerid=count;count+=1;positions.append(center);normals.append(np.zeros_like(center));uvs.append(constantuv[None]);layers.append(np.array([code],np.uint8));donor.append(np.array([-1],np.int64))
  start=len(addedfaces);forward=coat_forward if code==1 else not coat_forward
  for low,high in zip(rings[:-1],rings[1:]):
   for j in range(N):
    k=(j+1)%N;pair=[[int(low[k]),int(low[j]),int(high[j])],[int(low[k]),int(high[j]),int(high[k])]]
    if not forward:pair=[f[::-1] for f in pair]
    addedfaces.extend(pair)
  for j in range(N):
   k=(j+1)%N;f=[int(rings[-1][k]),int(rings[-1][j]),centerid];addedfaces.append(f if forward else f[::-1])
  addedlabels.extend([code]*(len(addedfaces)-start));extensions.append({'name':label,'layer':code,'first_added_face':start,'face_count':len(addedfaces)-start,'ring_ids':np.stack(rings).tolist(),'ceiling_y':top,'center_row':centerid})
 pos=np.vstack(positions);normal=np.vstack(normals);uv=np.vstack(uvs);layer=np.concatenate(layers);donors=np.concatenate(donor);extra=np.asarray(addedfaces,np.int64);allfaces=np.vstack((faces,extra));tri=pos[extra];fn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);assert np.linalg.norm(fn,axis=1).min()>1e-14
 # Original and exact duplicate normals remain unchanged. New wall normals
 # are the area-weighted normal of only their declared authored triangles.
 acc=np.zeros_like(pos,dtype=float)
 for k in range(3):np.add.at(acc,extra[:,k],fn)
 authored=donors<0;normal[authored]=(acc[authored]/np.linalg.norm(acc[authored],axis=1)[:,None]).astype(np.float32)
 topo=topology(pos,allfaces,layer);assert all(topo[k]==0 for k in ['boundary_edges','nonmanifold_edges','orientation_conflicts','collapsed_faces','duplicate_faces']),topo
 np.savez_compressed(out/'geometry.npz',positions=pos,normals=normal,uvs=uv,faces=allfaces,layer=layer,donor=donors,source_face_layer=facelayer,added_face_layer=np.asarray(addedlabels,np.uint8),duplicated_source_rows=duplicate,rewired_source_faces=np.flatnonzero(np.any(faces!=oldfaces,axis=1)))
 (out/'extensions.json').write_text(json.dumps(extensions,indent=2)+'\n');(out/'collar-ray-misses.json').write_text(json.dumps(ray_misses,indent=2)+'\n')
 # Preserve source BIN and accessor prefixes; preserve original face order.
 doc=copy.deepcopy(src.j);binary=bytearray(src.binary);prim=doc['meshes'][0]['primitives'][0]
 def append(values,type_,component,target):
  nonlocal binary
  binary.extend(b'\0'*(-len(binary)%4));offset=len(binary);raw=values.tobytes();binary.extend(raw);doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(raw),'target':target});access={'bufferView':len(doc['bufferViews'])-1,'componentType':component,'count':int(len(values)),'type':type_}
  if type_=='VEC3':access.update(min=values.min(0).tolist(),max=values.max(0).tolist())
  doc['accessors'].append(access);return len(doc['accessors'])-1
 for name,values,kind in [('POSITION',pos,'VEC3'),('NORMAL',normal,'VEC3'),('TEXCOORD_0',uv,'VEC2')]:prim['attributes'][name]=append(values.astype('<f4'),kind,5126,34962)
 prim['attributes']['_GARMENT_LAYER']=append(layer[:,None],'SCALAR',5121,34962);prim['indices']=append(allfaces.astype('<u4').reshape(-1,1),'SCALAR',5125,34963);doc['buffers'][0]['byteLength']=len(binary);doc.setdefault('extras',{})['garmentSeparation']={'status':'UNAPPROVED_PROTOTYPE','sourceSha256':sourcehash,'everySourceFaceRestTrianglePreserved':True,'sourceFaceOrderPreserved':True,'deliberateCoincidentSeamUsesLayerAttribute':True,'addedFaces':len(extra)};jb=json.dumps(doc,separators=(',',':')).encode();jb+=b' '*(-len(jb)%4);binary.extend(b'\0'*(-len(binary)%4));body=struct.pack('<II',len(jb),0x4e4f534a)+jb+struct.pack('<II',len(binary),0x004e4942)+binary;glb=out/'garment-separated-source-prototype.glb';glb.write_bytes(struct.pack('<4sII',b'glTF',2,len(body)+12)+body)
 affected=np.arange(len(allfaces))>=len(oldfaces);events,stats=C.scan(pos.astype(np.float64),allfaces,affected);added_events=[e for e in events.values() if e['affected_face_a'] or e['affected_face_b']]
 report={'status':'UNAPPROVED_STATIC_PROTOTYPE','source_sha256':sourcehash,'prototype_sha256':hashlib.sha256(glb.read_bytes()).hexdigest(),'original_source_faces':len(oldfaces),'existing_face_positions_exact':bool(np.array_equal(pos[faces],oldpos[oldfaces])),'existing_face_normals_exact':bool(np.array_equal(normal[faces],oldnorm[oldfaces])),'existing_face_uvs_exact':bool(np.array_equal(uv[faces],olduv[oldfaces])),'original_accessor_prefix_exact':all(np.array_equal(x[:n],y) for x,y in [(pos,oldpos),(normal,oldnorm),(uv,olduv)]),'duplicated_source_rows':len(duplicate),'appended_wall_rows':int(authored.sum()),'appended_faces':len(extra),'topology_by_declared_layer':topo,'added_face_collision_events':len(added_events),'collision_stats':stats,'added_face_events':added_events,'constant_uv_for_new_walls':constantuv.tolist(),'sampled_new_wall_basecolor':tex[ty,tx].tolist(),'source_unchanged':hashlib.sha256(source.read_bytes()).hexdigest()==sourcehash}
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items() if k!='added_face_events'}),flush=True)
 os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so');m=GLB(glb);files=[]
 for name,angle,elevation in [('front',0,0),('right',-90,0),('back',180,0),('left',90,0),('under_front',0,-45),('under_back',180,-45)]:
  path=out/(name+'.png');render(m,path,angle=angle,elevation=elevation,center=np.array([0,.015,0]),span=.68,size=(900,850),caption='UNAPPROVED separated garment | '+name);files.append(path)
 sheet(files,out/'closed-source-six-views.jpg',columns=3,thumb=(450,425))

if __name__=='__main__':main()
