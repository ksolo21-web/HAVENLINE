"""clmap.py HERO_PNG CROWD_PNG UVMAP OUT.npy [LO=10 MID=40 HI=56 HOPE=75]: per-texel clamp map from the latest render.
Texels seen by still-bad core pixels with error > HOPE get clamp LO (can't be fixed within the transfer bar -> give the budget back);
error 40..HOPE get HI; everything else MID."""
import sys, numpy as np; from PIL import Image; from scipy import ndimage as nd
hp,cp,uvp,out=sys.argv[1:5]; LO,MID,HI,HOPE=[float(x) for x in (sys.argv[5:9] if len(sys.argv)>8 else (10,40,56,75))]
L=lambda p: np.asarray(Image.open(p).convert('RGB')).astype(int); bg=np.array([0.55,0.6,0.66])*255
h=L(hp); c=L(cp); U=np.load(uvp); uv=U['uv']; mh=np.abs(h-bg).max(2)>12; mc=np.abs(c-bg).max(2)>12
core=nd.binary_erosion(mh,iterations=1)&nd.binary_erosion(mc,iterations=1)&(U['fid']>=0); e=np.abs(h-c).max(2)
def foot(sel):
    ys,xs=np.nonzero(sel); M=np.zeros((2048,2048),bool); M[(uv[ys,xs,1]%1*2048).astype(int).clip(0,2047),(uv[ys,xs,0]%1*2048).astype(int).clip(0,2047)]=True
    return nd.binary_dilation(M,iterations=3)
hope=foot(core&(e>HOPE)); mid=foot(core&(e>40)&(e<=HOPE))
C=np.full((2048,2048),MID,np.float32); C[mid]=HI; C[hope&~mid]=LO; np.save(out,C); print('hi texels',int((C==HI).sum()),'lo texels',int((C==LO).sum()))
