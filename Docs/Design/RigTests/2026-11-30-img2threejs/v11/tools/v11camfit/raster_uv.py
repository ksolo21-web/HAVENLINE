"""raster_uv.py CROWD_GLB OUT.npz : rasterize the rest-pose crowd at Warden's 4K game camera (ortho 6.5, eye (7,11,11) -> (0,0.95,0),
3840x2160, Godot keep-height) -> per-pixel crowd UV (nan where empty). Used to back-project screen colour errors to atlas texels."""
import sys, numpy as np; sys.path.insert(0,'/workspace/warden-c1v4m/v6-prestage'); from wlib import Rig
g,out=sys.argv[1:3]; W,H=3840,2160; SZ=float(sys.argv[3])
C=Rig(g); P=C.skin({}); F=C.F; UV=C.UV
eye=np.array([7,11,11.]); tgt=np.array([0,0.95,0]); fw=tgt-eye; fw/=np.linalg.norm(fw)
rt=np.cross(fw,[0,1,0]); rt/=np.linalg.norm(rt); up=np.cross(rt,fw)
d=P-eye; hx=SZ*W/H/2; hy=SZ/2
sx=(d@rt/hx+1)/2*W; sy=(1-d@up/hy)/2*H; z=d@fw
zb=np.full((H,W),np.inf); uvimg=np.full((H,W,2),np.nan,np.float32); fid=np.full((H,W),-1,np.int32)
for f,(a,b,c) in enumerate(F):
    xs=np.array([sx[a],sx[b],sx[c]]); ys=np.array([sy[a],sy[b],sy[c]])
    x0=max(int(np.floor(xs.min())),0); x1=min(int(np.ceil(xs.max())),W-1); y0=max(int(np.floor(ys.min())),0); y1=min(int(np.ceil(ys.max())),H-1)
    if x1<x0 or y1<y0: continue
    X,Y=np.meshgrid(np.arange(x0,x1+1)+0.5,np.arange(y0,y1+1)+0.5)
    den=(ys[1]-ys[2])*(xs[0]-xs[2])+(xs[2]-xs[1])*(ys[0]-ys[2])
    if abs(den)<1e-12: continue
    l0=((ys[1]-ys[2])*(X-xs[2])+(xs[2]-xs[1])*(Y-ys[2]))/den; l1=((ys[2]-ys[0])*(X-xs[2])+(xs[0]-xs[2])*(Y-ys[2]))/den; l2=1-l0-l1
    m=(l0>=-1e-6)&(l1>=-1e-6)&(l2>=-1e-6)
    if not m.any(): continue
    zz=l0*z[a]+l1*z[b]+l2*z[c]; sub=zb[y0:y1+1,x0:x1+1]; m&=zz<sub
    sub[m]=zz[m]; uu=l0[...,None]*UV[a]+l1[...,None]*UV[b]+l2[...,None]*UV[c]
    uvimg[y0:y1+1,x0:x1+1][m]=uu[m]; fid[y0:y1+1,x0:x1+1][m]=f
np.savez_compressed(out,uv=uvimg,fid=fid); print('covered px',int((fid>=0).sum()))
