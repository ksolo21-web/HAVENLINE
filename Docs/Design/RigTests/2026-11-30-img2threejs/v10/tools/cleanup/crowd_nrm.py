"""Crowd LOD tangents + normal map baked from the hero's interpolated surface normal (so the low-poly crowd shades like
the hero). usage: crowd_nrm.py crowd_arrays.npz hero_arrays.npz out_arrays.npz out_nrm.png RES [GFLIP]"""
import sys, numpy as np; from PIL import Image, ImageDraw; from scipy.spatial import cKDTree
sys.path.insert(0,'/workspace/warden-c1v4m/v6-prestage'); from wlib import closest_on_tris
C=dict(np.load(sys.argv[1])); Hh=np.load(sys.argv[2]); RES=int(sys.argv[5]); GF=-1.0 if len(sys.argv)>6 and sys.argv[6]=='1' else 1.0
P=C['P'].astype(np.float64); N=C['N'].astype(np.float64); UV=C['UV'].astype(np.float64); F=C['F']
N/=np.linalg.norm(N,axis=1,keepdims=True)
# per-face dP/du, dP/dv
e1=P[F[:,1]]-P[F[:,0]]; e2=P[F[:,2]]-P[F[:,0]]; d1=UV[F[:,1]]-UV[F[:,0]]; d2=UV[F[:,2]]-UV[F[:,0]]
r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; r=np.where(np.abs(r)<1e-14,1e-14,r)
Tu=(e1*d2[:,1:2]-e2*d1[:,1:2])/r[:,None]; Tv=(e2*d1[:,0:1]-e1*d2[:,0:1])/r[:,None]
T=np.zeros_like(P); Bv=np.zeros_like(P)
for k in range(3): np.add.at(T,F[:,k],Tu); np.add.at(Bv,F[:,k],Tv)
T-=N*(T*N).sum(1,keepdims=True); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-12
Bup=-Bv*GF   # image-up = -v (glTF uv origin top-left)
w=np.sign((np.cross(N,T)*Bup).sum(1)); w[w==0]=1
C['T']=np.c_[T,w].astype(np.float32)
# texel -> crowd point / TBN
idimg=Image.new('I',(RES,RES),-1); d=ImageDraw.Draw(idimg)
for f,(a,b,c) in enumerate(F): d.polygon([tuple(UV[a]*RES),tuple(UV[b]*RES),tuple(UV[c]*RES)],fill=int(f))
fid=np.asarray(idimg).astype(np.int64); cov=fid>=0; ys,xs=np.nonzero(cov); ff=fid[ys,xs]; q=np.c_[(xs+0.5)/RES,(ys+0.5)/RES]
t=UV[F[ff]]; v0=t[:,1]-t[:,0]; v1=t[:,2]-t[:,0]; v2=q-t[:,0]; den=v0[:,0]*v1[:,1]-v1[:,0]*v0[:,1]; den[np.abs(den)<1e-14]=1e-14
bb=np.clip((v2[:,0]*v1[:,1]-v1[:,0]*v2[:,1])/den,0,1); cc=np.clip((v0[:,0]*v2[:,1]-v2[:,0]*v0[:,1])/den,0,1); s=bb+cc; o=s>1; bb[o]/=s[o]; cc[o]/=s[o]; aa=1-bb-cc
I=lambda X: aa[:,None]*X[F[ff,0]]+bb[:,None]*X[F[ff,1]]+cc[:,None]*X[F[ff,2]]
X=I(P); n=I(N); n/=np.linalg.norm(n,axis=1,keepdims=True); tt=I(T); tt-=n*(tt*n).sum(1,keepdims=True); tt/=np.linalg.norm(tt,axis=1,keepdims=True)+1e-12
wf=w[F[ff,0]]; bt=np.cross(n,tt)*wf[:,None]
# hero closest point (16 nearest verts' incident faces), prefer same-facing
HP=Hh['P'].astype(np.float64); HN=Hh['N'].astype(np.float64); HF=Hh['F']
inc=[[] for _ in range(len(HP))]
for fi,(a,b,c) in enumerate(HF): inc[a].append(fi); inc[b].append(fi); inc[c].append(fi)
used=np.unique(HF); _,nn=cKDTree(HP[used]).query(X,k=8); nn=used[nn]; best=np.full(len(X),np.inf); hn=n.copy()
for k in range(8):
    for slot in range(6):
        fh=np.array([inc[v][slot] if slot<len(inc[v]) else inc[v][0] for v in nn[:,k]])
        Tq=HP[HF[fh]]; qq=closest_on_tris(X,Tq[:,0],Tq[:,1],Tq[:,2])
        e0=Tq[:,1]-Tq[:,0]; e1_=Tq[:,2]-Tq[:,0]; e2_=qq-Tq[:,0]; a00=(e0*e0).sum(1); a01=(e0*e1_).sum(1); a11=(e1_*e1_).sum(1); a20=(e2_*e0).sum(1); a21=(e2_*e1_).sum(1)
        dn=np.maximum(a00*a11-a01*a01,1e-20); b1=(a11*a20-a01*a21)/dn; b2=(a00*a21-a01*a20)/dn; b0=1-b1-b2
        nh=b0[:,None]*HN[HF[fh,0]]+b1[:,None]*HN[HF[fh,1]]+b2[:,None]*HN[HF[fh,2]]; nh/=np.linalg.norm(nh,axis=1,keepdims=True)+1e-12
        dd=np.linalg.norm(qq-X,axis=1)+0.004*(1-(nh*n).sum(1))
        m=dd<best; best[m]=dd[m]; hn[m]=nh[m]
loc=np.c_[(hn*tt).sum(1),(hn*bt).sum(1),(hn*n).sum(1)]; loc[:,2]=np.maximum(loc[:,2],0.05); loc/=np.linalg.norm(loc,axis=1,keepdims=True)
img=np.zeros((RES,RES,3)); img[...]=[0,0,1]; img[ys,xs]=loc
from scipy.ndimage import distance_transform_edt
_,(iy,ix)=distance_transform_edt(~cov,return_indices=True); img=img[iy,ix]
Image.fromarray(np.clip(np.round((img+1)/2*255),0,255).astype(np.uint8)).save(sys.argv[4])
np.savez(sys.argv[3],**C); print('mean tilt deg',float(np.degrees(np.arccos(np.clip(loc[:,2],-1,1))).mean()))
