"""Crowd LOD v3 (Loom v5b): decimate + clean UV + texture bake. Fixes Warden v5 #1 (shattered crowd textures, 13 zero-UV tris).
1. Welded hero mesh decimated per region (pymeshlab quadric, optimal placement OFF: every kept vertex is an original hero
   vertex -> exact rest position, normal and skin weights on the same 66-bone skeleton).
2. New UV atlas with xatlas (free, MIT): charts cut by xatlas, packed at RES with PAD px padding -> no triangle spans two
   islands and no zero-area UV triangles (any left are reported).
3. Bake: every covered texel's 3D point on the crowd surface is projected to the closest point of the HERO surface and the
   hero base-colour / metallic-roughness atlases are sampled bilinearly at that hero UV. Gutters are then filled by
   nearest-island dilation (VRAM block-compression safe). Normal map: flat (tangent frames differ; crowd is far camera).
usage: crowd_bake.py <hero arrays.npz> <hero atlas dir> <out arrays.npz> <out atlas dir> <report.json>
env C_HANDS C_FACE C_BELT C_BODY, RES (1024), PAD (4)"""
import sys, os, json, numpy as np, pymeshlab, xatlas
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt
A=dict(np.load(sys.argv[1])); HD=sys.argv[2].rstrip('/')+'/'; OD=sys.argv[4].rstrip('/')+'/'; os.makedirs(OD,exist_ok=True)
P,N,UV,J,W,F,wel,rf=A['P'].astype(np.float64),A['N'],A['UV'].astype(np.float64),A['J'],A['W'],A['F'],A['welded'],A['region_f']
BUD={'hands':int(os.environ.get('C_HANDS','1450')),'face':int(os.environ.get('C_FACE','1050')),'belt':int(os.environ.get('C_BELT','400')),'body':int(os.environ.get('C_BODY','5300'))}
RES=int(os.environ.get('RES','1024')); PAD=int(os.environ.get('PAD','4'))
_,first=np.unique(wel,return_index=True); nw=wel.max()+1; rep_v=np.full(nw,-1); rep_v[wel[first]]=first
Fw=wel[F]; keep=(Fw[:,0]!=Fw[:,1])&(Fw[:,1]!=Fw[:,2])&(Fw[:,0]!=Fw[:,2])
used_w=np.unique(Fw[keep]); remap=np.full(nw,-1); remap[used_w]=np.arange(len(used_w)); Pw=P[rep_v[used_w]]
m=pymeshlab.Mesh(vertex_matrix=Pw,face_matrix=remap[Fw[keep]].astype(np.int32),v_color_matrix=np.c_[(used_w&255)/255,((used_w>>8)&255)/255,((used_w>>16)&255)/255,np.ones(len(used_w))],f_scalar_array=rf[keep].astype(np.float64))
ms=pymeshlab.MeshSet(); ms.add_mesh(m)
for rid,name in [(0,'body'),(2,'belt'),(1,'face'),(3,'hands')]:
    fq=ms.current_mesh().face_scalar_array(); n_r=int((fq==rid).sum())
    if n_r<=BUD[name]: continue
    ms.compute_selection_by_condition_per_face(condselect=f'(fq == {rid})')
    ms.meshing_decimation_quadric_edge_collapse(targetfacenum=BUD[name],qualitythr=0.4,preserveboundary=True,boundaryweight=2.0,optimalplacement=False,preservenormal=True,preservetopology=True,planarquadric=False,selected=True)
    ms.set_selection_none()
cm=ms.current_mesh(); Fo=cm.face_matrix(); fq=cm.face_scalar_array().astype(np.int8); col=cm.vertex_color_matrix()
wid=np.rint(col[:,0]*255).astype(int)+(np.rint(col[:,1]*255).astype(int)<<8)+(np.rint(col[:,2]*255).astype(int)<<16)
sv=rep_v[wid]; assert np.abs(cm.vertex_matrix()-P[sv]).max()<1e-5
# collapse 3D-degenerate slivers (area < 0.01 mm^2) by merging their shortest edge, so xatlas cannot emit zero-area UVs
Pq=P[sv]; nsl=0
for it in range(5):
    X3=Pq[Fo]; a3=0.5*np.linalg.norm(np.cross(X3[:,1]-X3[:,0],X3[:,2]-X3[:,0]),axis=1); bad=np.where(a3<1e-8)[0]
    if not len(bad): break
    rm=np.arange(len(Pq))
    for f in bad:
        e=[(Fo[f,0],Fo[f,1]),(Fo[f,1],Fo[f,2]),(Fo[f,2],Fo[f,0])]; x,y=min(e,key=lambda e_:np.linalg.norm(Pq[e_[0]]-Pq[e_[1]])); rm[y]=rm[x]; nsl+=1
    Fo=rm[Fo]; ok=(Fo[:,0]!=Fo[:,1])&(Fo[:,1]!=Fo[:,2])&(Fo[:,0]!=Fo[:,2]); Fo=Fo[ok]; fq=fq[ok]
# per-vertex normal: hero rest normal of the representative split vertex
Vp=P[sv].astype(np.float32); Vn=N[sv].astype(np.float32)
po=xatlas.PackOptions(); po.resolution=RES; po.padding=PAD; po.bilinear=True; po.bruteForce=False
co=xatlas.ChartOptions()
atlas=xatlas.Atlas(); atlas.add_mesh(Vp,Fo.astype(np.uint32),Vn); atlas.generate(co,po)
vmap,idx,uvs=atlas[0]
Pn=Vp[vmap]; Nn=Vn[vmap]; S=sv[vmap]; Fn=idx.astype(np.int64)
# xatlas uv origin bottom-left in [0,1]; glTF uv origin top-left: flip v
UVn=np.c_[uvs[:,0],1-uvs[:,1]].astype(np.float64)
# ---- bake ----
hero_base=np.asarray(Image.open(HD+'atlas_base.png').convert('RGB')).astype(np.float32)
hero_mr=np.asarray(Image.open(HD+'atlas_mr.png').convert('RGB')).astype(np.float32)
def bilinear(img,uv):
    h,w=img.shape[:2]; x=np.clip(uv[:,0]*w-0.5,0,w-1.001); y=np.clip(uv[:,1]*h-0.5,0,h-1.001)
    x0=np.floor(x).astype(int); y0=np.floor(y).astype(int); fx=(x-x0)[:,None]; fy=(y-y0)[:,None]
    return img[y0,x0]*(1-fx)*(1-fy)+img[y0,x0+1]*fx*(1-fy)+img[y0+1,x0]*(1-fx)*fy+img[y0+1,x0+1]*fx*fy
# texel -> (face, barycentric) by rasterising face ids
idimg=Image.new('I',(RES,RES),-1); d=ImageDraw.Draw(idimg)
for f,(a,b,c) in enumerate(Fn): d.polygon([tuple(UVn[a]*RES),tuple(UVn[b]*RES),tuple(UVn[c]*RES)],fill=int(f))
fid=np.asarray(idimg).astype(np.int64); cov=fid>=0
ys,xs=np.nonzero(cov); ff=fid[ys,xs]; q=np.c_[(xs+0.5)/RES,(ys+0.5)/RES]
t=UVn[Fn[ff]]; v0=t[:,1]-t[:,0]; v1=t[:,2]-t[:,0]; v2=q-t[:,0]
den=v0[:,0]*v1[:,1]-v1[:,0]*v0[:,1]; den[np.abs(den)<1e-14]=1e-14
bb=(v2[:,0]*v1[:,1]-v1[:,0]*v2[:,1])/den; cc=(v0[:,0]*v2[:,1]-v2[:,0]*v0[:,1])/den
bb=np.clip(bb,0,1); cc=np.clip(cc,0,1); s_=bb+cc; over=s_>1; bb[over]/=s_[over]; cc[over]/=s_[over]; aa=1-bb-cc
X=aa[:,None]*Pn[Fn[ff,0]]+bb[:,None]*Pn[Fn[ff,1]]+cc[:,None]*Pn[Fn[ff,2]]
NX=aa[:,None]*Nn[Fn[ff,0]]+bb[:,None]*Nn[Fn[ff,1]]+cc[:,None]*Nn[Fn[ff,2]]
# closest hero triangle: candidates = triangles incident to the K nearest hero vertices; prefer same-facing normals
FH=F; HN=np.cross(P[FH[:,1]]-P[FH[:,0]],P[FH[:,2]]-P[FH[:,0]]); HN/=np.linalg.norm(HN,axis=1,keepdims=True)+1e-12
inc=[[] for _ in range(len(P))]
for f,(a,b,c) in enumerate(FH): inc[a].append(f); inc[b].append(f); inc[c].append(f)
tree=cKDTree(P); K=int(os.environ.get('KNN','16')); _,nn=tree.query(X,k=K)
MAXC=int(os.environ.get('MAXC','128')); cand=np.full((len(X),MAXC),-1)
for i in range(len(X)):
    s=list(dict.fromkeys(f for v in nn[i] for f in inc[v]))[:MAXC]; cand[i,:len(s)]=s
def closest(Pq,a,b,c):
    # Ericson closest point on triangle, vectorised; returns point and barycentrics
    ab=b-a; ac=c-a; ap=Pq-a
    d1=(ab*ap).sum(1); d2=(ac*ap).sum(1)
    bp=Pq-b; d3=(ab*bp).sum(1); d4=(ac*bp).sum(1); cp=Pq-c; d5=(ab*cp).sum(1); d6=(ac*cp).sum(1)
    va=d3*d6-d5*d4; vb=d5*d2-d1*d6; vc=d1*d4-d3*d2
    den=va+vb+vc; den[np.abs(den)<1e-18]=1e-18; v=vb/den; w=vc/den; u=1-v-w
    bary=np.c_[u,v,w]
    r=d1<=0; r&=d2<=0; bary[r]=[1,0,0]
    r2=(d3>=0)&(d4<=d3); bary[r2]=[0,1,0]
    r3=(d6>=0)&(d5<=d6); bary[r3]=[0,0,1]
    m_=(vc<=0)&(d1>=0)&(d3<=0)&~(r|r2|r3); tt=d1[m_]/(d1[m_]-d3[m_]+1e-18); bary[m_]=np.c_[1-tt,tt,np.zeros_like(tt)]
    m_=(vb<=0)&(d2>=0)&(d6<=0)&~(r|r2|r3); tt=d2[m_]/(d2[m_]-d6[m_]+1e-18); bary[m_]=np.c_[1-tt,np.zeros_like(tt),tt]
    m_=(va<=0)&((d4-d3)>=0)&((d5-d6)>=0)&~(r|r2|r3); tt=(d4[m_]-d3[m_])/((d4[m_]-d3[m_])+(d5[m_]-d6[m_])+1e-18); bary[m_]=np.c_[np.zeros_like(tt),1-tt,tt]
    bary=np.clip(bary,0,1); bary/=bary.sum(1,keepdims=True)
    return bary[:,0:1]*a+bary[:,1:2]*b+bary[:,2:3]*c,bary
best=np.full(len(X),np.inf); bf=np.zeros(len(X),int); bbar=np.zeros((len(X),3))
for k in range(MAXC):
    ok=cand[:,k]>=0
    if not ok.any(): break
    f=cand[ok,k]; pt,bar=closest(X[ok],P[FH[f,0]],P[FH[f,1]],P[FH[f,2]])
    dist=np.linalg.norm(pt-X[ok],axis=1)+0.004*(1-np.clip((HN[f]*NX[ok]).sum(1)/(np.linalg.norm(NX[ok],axis=1)+1e-12),-1,1))  # penalise back-facing hits
    better=dist<best[ok]; ii=np.where(ok)[0][better]
    best[ii]=dist[better]; bf[ii]=f[better]; bbar[ii]=bar[better]
huv=(bbar[:,:,None]*UV[FH[bf]]).sum(1)
base=np.zeros((RES,RES,3),np.float32); mr=np.zeros((RES,RES,3),np.float32)
base[ys,xs]=bilinear(hero_base,huv); mr[ys,xs]=bilinear(hero_mr,huv)
# gutter fill: nearest covered texel (whole atlas, so block compression never mixes in black)
_,(iy,ix)=distance_transform_edt(~cov,return_indices=True)
base=base[iy,ix]; mr=mr[iy,ix]
Image.fromarray(np.clip(base,0,255).astype(np.uint8)).save(OD+'atlas_base.png')
Image.fromarray(np.clip(mr,0,255).astype(np.uint8)).resize((RES//2,RES//2),Image.LANCZOS).save(OD+'atlas_mr.png')
Image.fromarray(np.full((64,64,3),(128,128,255),np.uint8)).save(OD+'atlas_nrm.png')   # flat, 64 px
t=UVn[Fn]*RES; ar=0.5*np.abs((t[:,1,0]-t[:,0,0])*(t[:,2,1]-t[:,0,1])-(t[:,2,0]-t[:,0,0])*(t[:,1,1]-t[:,0,1]))
out=dict(P=Pn,N=Nn,UV=UVn.astype(np.float32),J=J[S],W=W[S],F=Fn,src=A['src'][S],welded=wel[S],region_f=fq)
np.savez(sys.argv[3],**out)
rep={'slivers_collapsed':nsl,'method':'welded quadric decimation (optimal placement off) + xatlas UV + closest-point bake from hero atlas + nearest-island gutter fill',
 'budgets':BUD,'in_tris':int(len(F)),'out_tris':int(len(Fn)),'out_verts':int(len(Pn)),'region_tris':{n:int((fq==i).sum()) for i,n in enumerate(['body','face','belt','hands'])},
 'atlas_res':RES,'padding_px':PAD,'charts':int(atlas.chart_count),'atlas_utilization':float(atlas.utilization),
 'uv_area_lt_0.01px2':int((ar<0.01).sum()),'uv_area_lt_0.5px2':int((ar<0.5).sum()),
 'bake_dist_mm':{'p50':round(float(np.median(best)*1000),2),'p99':round(float(np.percentile(best,99)*1000),2),'max':round(float(best.max()*1000),2)},'covered_texels':int(cov.sum())}
far=best>0.02; rep['far_texels_gt20mm']=int(far.sum()); rep['far_texel_regions']={n:int((far&(fq[ff]==i)).sum()) for i,n in enumerate(['body','face','belt','hands'])}
json.dump(rep,open(sys.argv[5],'w'),indent=1); print(rep)
