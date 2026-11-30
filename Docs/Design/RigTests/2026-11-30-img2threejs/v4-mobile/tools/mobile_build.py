"""Coat A MOBILE LOD (Loom, 2026-11-30). Input: work/after_rigged.glb (v3 hand fix; never the Meshy source).
1. Merge prim0 (glove/body) + prim1 (finger side walls) into ONE mesh/material: main atlas UVs squeezed into v<1920/2048,
   wall rects repacked at matching texel density into a 2048x128 strip at the bottom of the atlas.
2. Weld vertices that share position AND identical skin weights (UV seams stay as wedge UVs; cross-finger slit twins,
   which have different weights, stay separate -> fingers stay split, no tearing by construction).
3. Region-budgeted texture-aware quadric decimation (pymeshlab, optimal placement OFF so every kept vertex is an original
   vertex and keeps its exact v3 skin weights/normal): hands, face, belt and body each get their own triangle budget.
Writes mobile_work/mobile_arrays.npz, atlas_{base,mr,nrm}.png, mobile_build_report.json."""
import sys, os, json, pickle, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from mobile_common import *
from hflib import load, hand_mask
import pymeshlab
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
H='/workspace/c1-rig-test/handfix-loom/'; W=H+'work/'; O=H+'mobile_work/'
BUD={'hands':int(os.environ.get('B_HANDS','4400')),'face':int(os.environ.get('B_FACE','2600')),'belt':int(os.environ.get('B_BELT','1200')),'body':int(os.environ.get('B_BODY','16800'))}
AT=2048; MAINH=1920; STRIP=AT-MAINH
rep={'budgets':BUD}
g=GLTF2().load(W+'after_rigged.glb'); b=g.binary_blob()
p0=prim_arrays(g,b,g.meshes[0].primitives[0]); p1=prim_arrays(g,b,g.meshes[0].primitives[1])
n0=len(p0['P'])
# ---- 1. atlas layout ----
walls=pickle.load(open(W+'walls.pkl','rb'))
wb=Image.open(W+'wall_base.png').convert('RGB'); wm=Image.open(W+'wall_mr.png').convert('RGB'); wn=Image.open(W+'wall_nrm.png').convert('RGB')
WS=wb.size[0]; SC=0.25; G=4  # wall atlas 1024 had the glove's 8K texel density -> 0.25 matches the 2048 atlas
uv1=p1['UV'].copy(); rects=[]
for wi,w in enumerate(walls):
    ids=np.unique(np.concatenate([np.array(r) for r in w['rows']]))
    lo=np.floor(uv1[ids].min(0)*WS)-G; hi=np.ceil(uv1[ids].max(0)*WS)+G
    rects.append((wi,ids,lo,hi))
# shelf pack into strip (pixels at 2048)
x=2; y=MAINH+2; rowh=0; place={}
for wi,ids,lo,hi in sorted(rects,key=lambda r:-(r[3][1]-r[2][1])):
    wpx=int(np.ceil((hi[0]-lo[0])*SC)); hpx=int(np.ceil((hi[1]-lo[1])*SC))
    if x+wpx>AT-2: x=2; y+=rowh+2; rowh=0
    assert y+hpx<=AT-1, 'strip overflow'
    place[wi]=(x,y,wpx,hpx); x+=wpx+2; rowh=max(rowh,hpx)
newuv1=np.zeros_like(uv1); owned=np.full(len(uv1),-1)
for wi,ids,lo,hi in rects:
    X,Y,wpx,hpx=place[wi]
    px=uv1[ids]*WS; t=(px-lo)/(hi-lo)
    newuv1[ids]=np.c_[X+t[:,0]*wpx, Y+t[:,1]*hpx]/AT; owned[ids]=wi
assert (owned>=0).all(), 'wall vertex without wall'
rep['wall_strip_rects_px']={int(k):v for k,v in place.items()}
newuv0=p0['UV'].copy(); newuv0[:,1]*=MAINH/AT
def compose(main,wall,size):
    s=size/AT; out=Image.new('RGB',(size,size))
    out.paste(main.resize((size,int(round(MAINH*s))),Image.LANCZOS),(0,0))
    strip=Image.new('RGB',(size,size-int(round(MAINH*s))))
    # fill strip background with dilated wall colour average so mip bleeding stays leather-coloured
    strip.paste(tuple(int(c) for c in np.array(wall).reshape(-1,3).mean(0)),[0,0,strip.size[0],strip.size[1]])
    out.paste(strip,(0,int(round(MAINH*s))))
    for wi,ids,lo,hi in rects:
        X,Y,wpx,hpx=place[wi]
        crop=wall.crop((int(lo[0]*wall.size[0]/WS),int(lo[1]*wall.size[0]/WS),int(hi[0]*wall.size[0]/WS),int(hi[1]*wall.size[0]/WS)))
        out.paste(crop.resize((max(1,int(round(wpx*s))),max(1,int(round(hpx*s)))),Image.LANCZOS),(int(round(X*s)),int(round(Y*s))))
    return out
imgs=[Image.open(__import__('io').BytesIO(view(g,b,im.bufferView))).convert('RGB') for im in g.images[:3]]  # 0 normal,1 base,2 MR
BASE_SZ=int(os.environ.get('BASE_SZ','2048')); AUX_SZ=int(os.environ.get('AUX_SZ','1024'))
compose(imgs[1],wb,BASE_SZ).save(O+'atlas_base_orange.png')  # recolor_trim.py -> atlas_base.png; compose(imgs[2],wm,AUX_SZ).save(O+'atlas_mr.png'); compose(imgs[0],wn,AUX_SZ).save(O+'atlas_nrm.png')
basefull=np.asarray(imgs[1].resize((1024,1024),Image.BILINEAR)).astype(float)
# ---- 2. merged + welded mesh ----
P=np.r_[p0['P'],p1['P']].astype(np.float32); N=np.r_[p0['N'],p1['N']]; UV=np.r_[newuv0,newuv1].astype(np.float32)
J=np.r_[p0['J'],p1['J']]; Wt=np.r_[p0['W'],p1['W']]; F=np.r_[p0['F'],p1['F']+n0]
o=np.argsort(-Wt,1); Js=np.take_along_axis(J.astype(np.int32),o,1); Ws=np.take_along_axis(Wt,o,1); Js[Ws==0]=-1
key=np.c_[P.view(np.int32),Js,Ws.view(np.int32)]
_,wid,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel()
nw=len(wid); Pw=P[wid].astype(np.float64)
rep['merged']={'vertices':int(len(P)),'welded_vertices':int(nw),'triangles':int(len(F))}
# ---- regions ----
m=load(W+'after_rigged.glb'); assert len(m.P)==len(P)
hand=hand_mask(m,'Left',1)|hand_mask(m,'Right',1)
headb=[m.nm.index(n) for n in ('Head','HeadTop_End')]
face=np.isin(m.dom,headb)&(m.P[:,2]>-0.02)&(m.P[:,1]<1.80)
uvp=np.clip((np.r_[p0['UV'],np.zeros((len(p1['P']),2))]*1023).astype(int),0,1023); col=basefull[uvp[:,1],uvp[:,0]]
brown=(col[:,0]>col[:,1]+12)&(col[:,1]>col[:,2]+4)&(col.sum(1)<420)
belt=brown&(m.P[:,1]>0.93)&(m.P[:,1]<1.13)&~hand&(np.arange(len(P))<n0)
reg_v=np.zeros(len(P),int); reg_v[belt]=2; reg_v[face]=1; reg_v[hand]=3   # 0 body,1 face,2 belt,3 hands
reg_f=np.max(reg_v[F],1)
rep['region_triangles_in']={k:int((reg_f==i).sum()) for i,k in enumerate(['body','face','belt','hands'])}
# ---- 3. decimation ----
Fw=inv[F]; wedge=UV[F].reshape(-1,2).astype(np.float64)
idc=np.zeros((nw,4)); idv=np.arange(nw)
idc[:,0]=(idv&255)/255.0; idc[:,1]=((idv>>8)&255)/255.0; idc[:,2]=((idv>>16)&255)/255.0; idc[:,3]=1.0
# binary PLY with vertex colour (= welded id), per-face quality (= region) and per-face wedge texcoords + a texture
# (pymeshlab's array constructor cannot set wedge texture indices; its PLY reader can)
def write_ply(path,V,Fi,ids,fq,wuv):
    vt=np.dtype([('x','<f8'),('y','<f8'),('z','<f8'),('red','u1'),('green','u1'),('blue','u1'),('alpha','u1')])
    va=np.zeros(len(V),vt); va['x'],va['y'],va['z']=V.T; va['red']=ids&255; va['green']=(ids>>8)&255; va['blue']=(ids>>16)&255; va['alpha']=255
    ft=np.dtype([('n','u1'),('i','<i4',3),('tn','u1'),('t','<f4',6),('quality','<f4')])
    fa=np.zeros(len(Fi),ft); fa['n']=3; fa['i']=Fi; fa['tn']=6; fa['t']=wuv.reshape(-1,6); fa['quality']=fq
    hdr=("ply\nformat binary_little_endian 1.0\ncomment TextureFile atlas_base.png\n"
         f"element vertex {len(V)}\nproperty double x\nproperty double y\nproperty double z\nproperty uchar red\nproperty uchar green\nproperty uchar blue\nproperty uchar alpha\n"
         f"element face {len(Fi)}\nproperty list uchar int vertex_indices\nproperty list uchar float texcoord\nproperty float quality\nend_header\n")
    with open(path,'wb') as f: f.write(hdr.encode()); f.write(va.tobytes()); f.write(fa.tobytes())
write_ply('/tmp/c1_merged_welded.ply',Pw,Fw.astype(np.int32),np.arange(nw),reg_f.astype(np.float32),wedge.astype(np.float32))
ms=pymeshlab.MeshSet(); ms.load_new_mesh('/tmp/c1_merged_welded.ply')
print('loaded',ms.current_mesh().vertex_number(),ms.current_mesh().face_number(),flush=True)
order=[(0,'body'),(2,'belt'),(1,'face'),(3,'hands')]
for rid,name in order:
    cm=ms.current_mesh(); fq=cm.face_scalar_array(); cur=int((fq==rid).sum()); tot=cm.face_number()
    tgt=BUD[name]  # with selected=True the target counts selected faces only
    if cur<=BUD[name]: continue
    ms.compute_selection_by_condition_per_face(condselect=f'(fq == {rid})')
    ms.meshing_decimation_quadric_edge_collapse_with_texture(targetfacenum=int(tgt),qualitythr=0.5,extratcoordw=1.0,preserveboundary=True,boundaryweight=2.0,optimalplacement=False,preservenormal=True,planarquadric=False,selected=True)
    ms.set_selection_none()
    fq2=ms.current_mesh().face_scalar_array(); print(name,cur,'target',tgt,'->',ms.current_mesh().face_number(),{i:int((fq2==i).sum()) for i in range(4)},flush=True)
cm=ms.current_mesh()
V=cm.vertex_matrix(); C=cm.vertex_color_matrix(); Fo=cm.face_matrix(); WT=cm.wedge_tex_coord_matrix(); fq=cm.face_scalar_array()
ids=np.rint(C[:,0]*255).astype(int)+(np.rint(C[:,1]*255).astype(int)<<8)+(np.rint(C[:,2]*255).astype(int)<<16)
# identity by exact position (vcg moves a surviving vertex onto an ORIGINAL position but does not keep its colour);
# coincident welded vertices (slit twins of different fingers) are resolved by the dominant finger of the neighbours
from collections import defaultdict
pk=defaultdict(list)
for i,pp in enumerate(map(bytes,np.ascontiguousarray(Pw).view(np.uint8).reshape(nw,-1))): pk[pp].append(i)
cand=[pk[bytes(pp)] for pp in np.ascontiguousarray(V,dtype=np.float64).view(np.uint8).reshape(len(V),-1)]
assert all(len(c)>0 for c in cand), 'vertex not at an original position'
fing_of_bone=np.full(len(m.nm),-1)
for i,n in enumerate(m.nm):
    for k,f in enumerate(['Thumb','Index','Middle','Ring','Pinky']):
        if 'Hand'+f in n: fing_of_bone[i]=k+(5 if n.startswith('Right') else 0)
wdom=fing_of_bone[J[wid,0]] if False else fing_of_bone[np.take_along_axis(J[wid].astype(int),np.argmax(Wt[wid],1)[:,None],1)[:,0]]
ids=np.array([c[0] for c in cand]); amb=np.array([len(c)>1 for c in cand])
nbr=defaultdict(set)
for f in Fo:
    for i_ in range(3): nbr[f[i_]].update(f)
for it in range(3):
    for v in np.where(amb)[0]:
        fs=[wdom[ids[u]] for u in nbr[v] if u!=v and not amb[u]] or [wdom[ids[u]] for u in nbr[v] if u!=v]
        fs=[x for x in fs if x>=0]
        if fs:
            maj=max(set(fs),key=fs.count); best=[c for c in cand[v] if wdom[c]==maj]
            if best: ids[v]=best[0]
rep['ambiguous_coincident_vertices_resolved']=int(amb.sum())
err=np.abs(V-Pw[ids]).max(); rep['id_roundtrip_max_pos_err_m']=float(err); assert err<1e-9
rep['region_triangles_out']={k:int((fq==i).sum()) for i,k in enumerate(['body','face','belt','hands'])}
# ---- 4. corner UVs from the ORIGINAL vertices (meshlab's wedge UVs are unreliable after collapses across seams):
# original UV islands (faces connected through shared unwelded vertices); each output face takes the island that all
# three corners belong to (ties -> nearest to meshlab's wedge uv); a corner outside it takes the island vertex nearest in 3D.
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
nv=len(P); rows=np.repeat(np.arange(len(F)),3); A_=coo_matrix((np.ones(len(rows)),(rows,F.ravel())),shape=(len(F),nv)).tocsr()
_,lab=connected_components(A_.T@A_ if False else coo_matrix((np.ones(len(F)*2),(np.r_[F[:,0],F[:,1]],np.r_[F[:,1],F[:,2]])),shape=(nv,nv)),directed=False)
isl=lab  # per original vertex island id
orig_of={}
for v in range(nv): orig_of.setdefault(inv[v],[]).append(v)
wuv=WT.reshape(-1,3,2).astype(np.float64)
from scipy.spatial import cKDTree
isl_trees={}
corner_src=np.zeros((len(Fo),3),int); straddle=0
for fi,f in enumerate(Fo):
    cs=[orig_of[ids[v]] for v in f]
    sets=[set(isl[c]) for c in cs]; common=sets[0]&sets[1]&sets[2]
    if common: I=min(common,key=lambda I_: sum(np.abs(UV[[c for c in cs[k] if isl[c]==I_][0]]-wuv[fi,k]).sum() for k in range(3)))
    else:
        straddle+=1; cnt={}
        for st in sets:
            for I_ in st: cnt[I_]=cnt.get(I_,0)+1
        I=max(cnt,key=cnt.get)
    opts=[]
    for k in range(3):
        c=[x for x in cs[k] if isl[x]==I]
        if not c:
            if I not in isl_trees: iv=np.where(isl==I)[0]; isl_trees[I]=(iv,cKDTree(P[iv]))
            iv,t=isl_trees[I]; c=[iv[t.query(P[cs[k][0]])[1]]]
        opts.append(c)
    if all(len(o)==1 for o in opts): corner_src[fi]=[o[0] for o in opts]
    else:  # an island that wraps onto itself: pick the combination with the smallest UV perimeter
        best=None
        for a_ in opts[0]:
            for b_ in opts[1]:
                for c_ in opts[2]:
                    per=np.linalg.norm(UV[a_]-UV[b_])+np.linalg.norm(UV[b_]-UV[c_])+np.linalg.norm(UV[c_]-UV[a_])
                    if best is None or per<best[0]: best=(per,(a_,b_,c_))
        corner_src[fi]=best[1]
rep['faces_straddling_uv_seams']=straddle
# output vertices = unique (welded id, source original vertex); position from the welded vertex, UV/normal from source
key2=np.c_[ids[Fo].ravel(),corner_src.ravel()]; uk,oinv=np.unique(key2,axis=0,return_inverse=True); oinv=oinv.ravel()
ow=uk[:,0]; src=uk[:,1]; ouv=UV[src]
Fout=oinv.reshape(-1,3)
out=dict(P=Pw[ow].astype(np.float32),N=N[src],UV=ouv,J=J[wid[ow]],W=Wt[wid[ow]],F=Fout,src=src,welded=ow,region_f=fq.astype(np.int8))
# uv fidelity: wedge uv vs src uv (decimation keeps wedge uvs of kept vertices)
np.savez(O+'mobile_arrays.npz',**out)
rep['out']={'vertices':int(len(src)),'triangles':int(len(Fout))}
json.dump(rep,open(O+'mobile_build_report.json','w'),indent=1); print(json.dumps(rep)[:1500])
