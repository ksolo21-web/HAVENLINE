"""fit_atlas.py HERO_PNG CROWD_PNG UVMAP.npz CUR_ATLAS ORIG_ATLAS OUT_ATLAS [CLAMP=40] [GRID=1024] [SIG=1.5]
One camera-fit step: at Warden's game camera, per character pixel ratio hero/crowd (sRGB, per channel) is back-projected through
the crowd's rasterized UV to a GRID atlas (bilinear splat, normalized Gaussian), upsampled to 2048 and multiplied into CUR_ATLAS.
Silhouette pixels (2 px band of either mask) are skipped. The result is clamped to +-CLAMP of ORIG_ATLAS (protects texture transfer)."""
import sys, numpy as np; from PIL import Image; from scipy import ndimage as nd
import os; ER=int(os.environ.get("ER","2")); hp,cp,uvp,cur,orig,out=sys.argv[1:7]; CL=float(sys.argv[7]) if len(sys.argv)>7 else 40; GR=int(sys.argv[8]) if len(sys.argv)>8 else 1024; SG=float(sys.argv[9]) if len(sys.argv)>9 else 1.5
L=lambda p: np.asarray(Image.open(p).convert('RGB')).astype(float)
h=L(hp); c=L(cp); U=np.load(uvp); uv=U['uv']; fid=U['fid']; bg=np.array([0.55,0.6,0.66])*255
mh=np.abs(h-bg).max(2)>12; mc=np.abs(c-bg).max(2)>12
core=nd.binary_erosion(mh,iterations=ER)&nd.binary_erosion(mc,iterations=ER)&(fid>=0)
ys,xs=np.nonzero(core); r=np.log(np.clip(h[ys,xs]+4,8,None)/np.clip(c[ys,xs]+4,8,None)); r=np.clip(r,np.log(.6),np.log(1.6))
DZ=float(os.environ.get("DZ","0")); r[np.abs(h[ys,xs]-c[ys,xs]).max(1)<DZ]=0
u=uv[ys,xs,0]%1*GR-0.5; v=uv[ys,xs,1]%1*GR-0.5; x0=np.floor(u).astype(int); y0=np.floor(v).astype(int); fx=u-x0; fy=v-y0
acc=np.zeros((GR,GR,3)); w=np.zeros((GR,GR))
for dx,dy,ww in [(0,0,(1-fx)*(1-fy)),(1,0,fx*(1-fy)),(0,1,(1-fx)*fy),(1,1,fx*fy)]:
    xx=np.clip(x0+dx,0,GR-1); yy=np.clip(y0+dy,0,GR-1); np.add.at(w,(yy,xx),ww); np.add.at(acc,(yy,xx),r*ww[:,None])
wb=nd.gaussian_filter(w,SG); ab=np.stack([nd.gaussian_filter(acc[...,k],SG) for k in range(3)],-1)
lr=np.where(wb[...,None]>0.05,ab/np.maximum(wb,1e-9)[...,None],0)*np.clip(wb/0.3,0,1)[...,None]
A=L(cur); n=A.shape[0]
R=np.stack([np.asarray(Image.fromarray(lr[...,k].astype(np.float32),'F').resize((n,n),Image.BILINEAR)) for k in range(3)],-1)
CLM=np.load(os.environ["CLMAP"])[...,None] if os.environ.get("CLMAP") else CL
O=L(orig); new=np.clip(A*np.exp(R),O-CLM,O+CLM); new=np.clip(np.round(new),0,255).astype(np.uint8)
Image.fromarray(new).save(out); d=np.abs(new.astype(int)-O.astype(int)).max(2)
print('px used',len(ys),'texels changed >2:',int((d>2).sum()),'mean|d| changed',round(float(d[d>2].mean()) if (d>2).any() else 0,2),'at clamp',int((d>=CL-1).sum()))
