#!/usr/bin/env python3
"""Propose an existing-edge garment seam; do not mutate or export geometry.

All source triangles and attributes are retained. A proposal is not permission
to hide holes: actual closure, underside appearance and posed clearance remain
separate gates before a split can be accepted.
"""
from pathlib import Path
import sys,json,hashlib,os
from types import SimpleNamespace
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import maximum_flow,connected_components
from PIL import Image,ImageDraw,ImageFont
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,render,sheet

def main():
 source=ROOT/'local_rig/hand_repair_candidate_v02.glb';frozen=hashlib.sha256(source.read_bytes()).hexdigest();m=GLB(source);bind=np.load(ROOT/'local_rig/repaired_rig_v03_correctives/bind_mesh.npz');p=bind['positions'];tri=bind['triangles'];cent=p[tri].mean(1);nfaces=len(tri);color=np.load(ROOT/'evidence/garment_fit/coat_hem_control_mask.npz');rgb=color['sampled_rgb'];coatseed=np.zeros(len(p),bool);coatseed[color['coat_seed_welded_ids']]=True;pantsseed=np.zeros(len(p),bool);pantsseed[color['pants_seed_welded_ids']]=True
 raw_edges=np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),axis=1);face_ids=np.tile(np.arange(nfaces),3);order=np.lexsort((raw_edges[:,1],raw_edges[:,0]));edges=raw_edges[order];incident=face_ids[order];assert np.all(edges[0::2]==edges[1::2]);pairs=incident.reshape(-1,2);edges=edges[0::2]
 band=(cent[:,1]>-.16)&(cent[:,1]<.13)&(np.abs(cent[:,0])<.32);nodes=np.flatnonzero(band);inv=np.full(nfaces,-1,np.int64);inv[nodes]=np.arange(len(nodes));src=len(nodes);sink=src+1;rr=[];cc=[];vv=[]
 face_rgb=rgb[tri].mean(1);length=np.linalg.norm(p[edges[:,0]]-p[edges[:,1]],axis=1);contrast=np.linalg.norm(face_rgb[pairs[:,0]]-face_rgb[pairs[:,1]],axis=1);capacity=np.maximum(1,np.rint(length*1e6*(.12+.88*np.exp(-8*contrast)))).astype(np.int64)
 for pair,cap in zip(pairs,capacity):
  a,b=map(int,pair)
  if not(band[a] or band[b]):continue
  na=int(inv[a]) if band[a] else (src if cent[a,1]>.0 else sink);nb=int(inv[b]) if band[b] else (src if cent[b,1]>.0 else sink)
  if na!=nb:rr.extend([na,nb]);cc.extend([nb,na]);vv.extend([int(cap),int(cap)])
 cscore=coatseed[tri[nodes]].sum(1);pscore=pantsseed[tri[nodes]].sum(1)
 for k,f in enumerate(nodes):
  hardcoat=cent[f,1]>.075 or (cscore[k]>=2 and pscore[k]==0)
  hardpants=cent[f,1]<-.14 or (pscore[k]>=2 and cscore[k]==0)
  if hardcoat and not hardpants:rr.append(src);cc.append(k);vv.append(100000000)
  elif hardpants and not hardcoat:rr.append(k);cc.append(sink);vv.append(100000000)
 graph=coo_matrix((np.asarray(vv,np.int64),(rr,cc)),shape=(sink+1,sink+1)).tocsr();flow=maximum_flow(graph,src,sink);res=(graph-flow.flow).tocsr();seen=np.zeros(sink+1,bool);seen[src]=True;stack=[src]
 while stack:
  a=stack.pop()
  for j in range(res.indptr[a],res.indptr[a+1]):
   b=int(res.indices[j])
   if res.data[j]>0 and not seen[b]:seen[b]=True;stack.append(b)
 layer=(cent[:,1]>.0).astype(np.uint8);layer[nodes]=seen[:len(nodes)].astype(np.uint8)
 # Preserve only the main upper-body and lower-body components. Tiny texture
 # label islands must not become accidental holes or disconnected patches.
 changes=[]
 for value,seed in [(1,int(np.argmax(cent[:,1]))),(0,int(np.argmin(cent[:,1])))]:
  selected=np.flatnonzero(layer==value);mapping=np.full(nfaces,-1,np.int64);mapping[selected]=np.arange(len(selected));e=pairs[(layer[pairs]==value).all(1)];adj=coo_matrix((np.ones(len(e)*2),(np.r_[mapping[e[:,0]],mapping[e[:,1]]],np.r_[mapping[e[:,1]],mapping[e[:,0]]])),shape=(len(selected),len(selected))).tocsr();count,labels=connected_components(adj,directed=False);main=labels[mapping[seed]];small=selected[labels!=main];layer[small]=1-value;changes.append({'layer':value,'component_count_before':int(count),'reassigned_texture_island_faces':len(small)})
 cut=layer[pairs[:,0]]!=layer[pairs[:,1]];boundary=edges[cut];neighbors={}
 for a,b in boundary:neighbors.setdefault(int(a),[]).append(int(b));neighbors.setdefault(int(b),[]).append(int(a))
 bad={str(k):len(v) for k,v in neighbors.items() if len(v)!=2};loops=[];unused=set(neighbors)
 if not bad:
  while unused:
   start=min(unused);loop=[start];prior=None;now=start
   while True:
    candidates=[v for v in neighbors[now] if v!=prior];nxt=candidates[0]
    if nxt==start:break
    if nxt in loop:raise RuntimeError('Non-simple loop')
    loop.append(nxt);prior,now=now,nxt
   unused.difference_update(loop);loops.append(np.array(loop,np.int64))
 out=ROOT/'evidence/garment_seam_proposal/v01';out.mkdir(parents=True,exist_ok=True);arrays={'positions':p,'triangles':tri,'original_to_unique':bind['original_to_unique'],'face_layer':layer,'boundary_edges':boundary}
 for i,l in enumerate(loops):arrays['loop_'+str(i)]=l
 np.savez_compressed(out/'proposal.npz',**arrays);report={'status':'PROPOSAL_ONLY_NOT_EXPORTED_OR_APPROVED','source_sha256':frozen,'all_source_faces_retained':True,'all_original_attributes_unmodified':True,'coat_faces':int((layer==1).sum()),'pants_faces':int((layer==0).sum()),'texture_island_cleanup':changes,'cut_edges':len(boundary),'boundary_vertex_degree_failures':bad,'loops':[{'vertices':len(l),'length_m':float(np.linalg.norm(p[l]-p[np.roll(l,-1)],axis=1).sum()),'bounds':[p[l].min(0).tolist(),p[l].max(0).tolist()]} for l in loops],'limits':['The seam may be visible from underside views; no hidden-surface claim.','No rows have been duplicated and no faces rewired yet.','A future split requires separate layer-aware weights, explicit closure/lining design, actual underside poses and full collision checks.']};(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report),flush=True)
 os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so');pos=m.pos[m.faces].reshape(-1,3);normal=m.norm[m.faces].reshape(-1,3);palette=np.array([[[175,70,225],[40,245,140]]],np.uint8);uv=np.column_stack(((np.repeat(layer,3)+.5)/2,np.full(len(pos),.5)));proxy=SimpleNamespace(path=source,faces=np.arange(len(pos),dtype=np.uint32).reshape(-1,3),norm=normal,uv=uv,tex=palette,pose=lambda *args,**kwargs:(pos,normal));files=[]
 for name,angle,elevation in [('front',0,0),('right',-90,0),('back',180,0),('left',90,0),('under_front',0,-40),('under_back',180,-40)]:
  kw=dict(angle=angle,elevation=elevation,center=np.array([0,-.02,0]),span=.65,size=(900,850));a=render(m,out/(name+'-source.png'),caption='Actual source surface | '+name,**kw);b=render(proxy,out/(name+'-labels.png'),caption='Proposed seam partition | '+name,**kw);im=Image.blend(a,b,.55);draw=ImageDraw.Draw(im);draw.rectangle((0,0,900,48),fill='#121a25');draw.text((15,13),'PROPOSAL | coat green / trousers purple | '+name,fill='white',font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18));path=out/(name+'-overlay.png');im.save(path);files.append(path)
 sheet(files,out/'seam-six-views.jpg',columns=3,thumb=(450,425));assert hashlib.sha256(source.read_bytes()).hexdigest()==frozen
if __name__=='__main__':main()
