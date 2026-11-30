"""Crowd atlas re-bake that matches Warden crowd_check.py's sampling: every covered crowd texel's rest-pose 3D point ->
closest hero surface point (candidates = first 6 triangles of each of the 8 nearest hero vertices, plain distance, no
normal penalty) -> hero base colour at that UV with NEAREST texel, read from the DECODED hero GLB texture. Gutters are
filled by push-pull (smooth, VRAM block-compression friendly). MR is sampled the same way from the hero MR atlas.
usage: crowd_rebake.py crowd_arrays.npz tmp_crowd.glb hero.glb hero_mr.png out_dir [RES]"""
import sys, os, numpy as np; sys.path.insert(0,'/workspace/warden-c1v4m/v6-prestage'); from wlib import Rig, closest_on_tris
from scipy.spatial import cKDTree; from PIL import Image, ImageDraw
ca,cg,hg,hmr,od=sys.argv[1:6]; RES=int(sys.argv[6]) if len(sys.argv)>6 else 1024; os.makedirs(od,exist_ok=True)
A=np.load(ca); H=Rig(hg); C=Rig(cg); HP=H.skin({}); CP=C.skin({})
assert len(CP)==len(A['P']) and np.array_equal(C.F,A['F'])
UV=A['UV'].astype(np.float64); F=A['F']
idimg=Image.new('I',(RES,RES),-1); d=ImageDraw.Draw(idimg)
for f,(a,b,c) in enumerate(F): d.polygon([tuple(UV[a]*RES),tuple(UV[b]*RES),tuple(UV[c]*RES)],fill=int(f))
fid=np.asarray(idimg).astype(np.int64); cov=fid>=0
ys,xs=np.nonzero(cov); ff=fid[ys,xs]
SUB=[(0.5,0.5)]+([(0.2,0.2),(0.8,0.2),(0.2,0.8),(0.8,0.8)] if os.environ.get('SUB') else [])
def texel_points(ox,oy):
    q=np.c_[(xs+ox)/RES,(ys+oy)/RES]
    t=UV[F[ff]]; v0=t[:,1]-t[:,0]; v1=t[:,2]-t[:,0]; v2=q-t[:,0]
    den=v0[:,0]*v1[:,1]-v1[:,0]*v0[:,1]; den[np.abs(den)<1e-14]=1e-14
    bb=(v2[:,0]*v1[:,1]-v1[:,0]*v2[:,1])/den; cc=(v0[:,0]*v2[:,1]-v2[:,0]*v0[:,1])/den
    bb=np.clip(bb,0,1); cc=np.clip(cc,0,1); s_=bb+cc; o=s_>1; bb[o]/=s_[o]; cc[o]/=s_[o]; aa=1-bb-cc
    return aa[:,None]*CP[F[ff,0]]+bb[:,None]*CP[F[ff,1]]+cc[:,None]*CP[F[ff,2]]
def hero_uv(pts):
    # --- identical candidate search to crowd_check.py ---
    used=np.unique(H.F); kd=cKDTree(HP[used]); _,nn=kd.query(pts,k=8); nn=used[nn]
    v2f=[[] for _ in range(len(HP))]
    for fi,f in enumerate(H.F):
        for v in f: v2f[v].append(fi)
    best=np.full(len(pts),np.inf); huv=np.zeros((len(pts),2))
    for k in range(8):
        for slot in range(6):
            fidh=np.array([v2f[v][slot] if slot<len(v2f[v]) else v2f[v][0] for v in nn[:,k]])
            T=HP[H.F[fidh]]; qq=closest_on_tris(pts,T[:,0],T[:,1],T[:,2]); dd=np.linalg.norm(qq-pts,axis=1)
            e0=T[:,1]-T[:,0]; e1=T[:,2]-T[:,0]; e2=qq-T[:,0]; d00=(e0*e0).sum(1); d01=(e0*e1).sum(1); d11=(e1*e1).sum(1); d20=(e2*e0).sum(1); d21=(e2*e1).sum(1)
            dn=np.maximum(d00*d11-d01*d01,1e-20); b1=(d11*d20-d01*d21)/dn; b2=(d00*d21-d01*d20)/dn; b0=1-b1-b2
            UVt=H.UV[H.F[fidh]]; uvq=b0[:,None]*UVt[:,0]+b1[:,None]*UVt[:,1]+b2[:,None]*UVt[:,2]
            m=dd<best; best[m]=dd[m]; huv[m]=uvq[m]
    return huv,best
def samp(T,uv):
    hh,ww=T.shape[:2]; x=np.clip((uv[:,0]%1)*ww,0,ww-1).astype(int); y=np.clip((uv[:,1]%1)*hh,0,hh-1).astype(int); return T[y,x]
TH=H.basecolor(); TM=np.asarray(Image.open(hmr).convert('RGB')).astype(float)
cols=[];mrs=[]
for ox,oy in SUB:
    huv,best=hero_uv(texel_points(ox,oy)); cols.append(samp(TH,huv)); mrs.append(samp(TM,huv))
cols=np.stack(cols,1); mrs=np.stack(mrs,1)  # (n,k,3)
agree=(np.abs(cols[:,:,None,:]-cols[:,None,:,:]).max(3)<=60).sum(2)   # (n,k)
pick=agree.argmax(1); n=np.arange(len(cols))
base=np.zeros((RES,RES,3)); mr=np.zeros((RES,RES,3)); base[ys,xs]=cols[n,pick]; mr[ys,xs]=mrs[n,pick]
def pushpull(img,w):
    if img.shape[0]<=1: return img
    c=img*w[...,None]; h=img.shape[0]//2
    cs=c.reshape(h,2,h,2,3).sum((1,3)); ws=w.reshape(h,2,h,2).sum((1,3))
    low=np.where(ws[...,None]>0,cs/np.maximum(ws,1e-9)[...,None],0); low=pushpull(low,(ws>0).astype(float))
    return np.where(w[...,None]>0,img,np.repeat(np.repeat(low,2,0),2,1))
base=pushpull(base,cov.astype(float)); mr=pushpull(mr,cov.astype(float))
Image.fromarray(np.clip(np.round(base),0,255).astype(np.uint8)).save(od+'/atlas_base.png')
Image.fromarray(np.clip(np.round(mr),0,255).astype(np.uint8)).resize((RES//2,RES//2),Image.LANCZOS).save(od+'/atlas_mr.png')
Image.fromarray(np.full((64,64,3),(128,128,255),np.uint8)).save(od+'/atlas_nrm.png')
print('covered',int(cov.sum()),'dist mm p50/p99/max',np.round(np.percentile(best,[50,99,100])*1000,2))
