"""fit_joint.py CUR_ATLAS OUT_ATLAS CELLS(comma) CROWD_TAG [CLAMP=40] [GRID=1024] [SIG=1.5] [W13=4] [STEP=1.0]
Joint camera fit over (format x camera) cells. For each cell: hero_default.png vs crowd render (ref/<cell>/<CROWD_TAG>.png), per-pixel log(hero/crowd)
back-projected through the crowd's rasterised UV (uvmap_65 / uvmap_130) into a GRID atlas (weighted bilinear splat, normalised Gaussian),
upsampled to 2048, multiplied into CUR_ATLAS (STEP scales log-ratio), clamped to +-CLAMP of atlas_v9_base.png."""
import sys, numpy as np; from PIL import Image; from scipy import ndimage as nd
cur,out,cells,tag=sys.argv[1:5]; CL=float(sys.argv[5]) if len(sys.argv)>5 else 40; GR=int(sys.argv[6]) if len(sys.argv)>6 else 1024; SG=float(sys.argv[7]) if len(sys.argv)>7 else 1.5
W13=float(sys.argv[8]) if len(sys.argv)>8 else 4; STEP=float(sys.argv[9]) if len(sys.argv)>9 else 1.0
L=lambda p: np.asarray(Image.open(p).convert('RGB')).astype(float); bg=np.array([0.55,0.6,0.66])*255
acc=np.zeros((GR,GR,3)); w=np.zeros((GR,GR))
for cell in cells.split(','):
    cam=cell.split('_')[1]; U=np.load('uvmap_65.npz' if cam=='65' else 'uvmap_130.npz'); uv=U['uv']; fid=U['fid']
    h=L(f'ref/{cell}/hero_default.png'); c=L(f'ref/{cell}/{tag}.png')
    mh=np.abs(h-bg).max(2)>12; mc=np.abs(c-bg).max(2)>12; ER=2 if cam=='65' else 1
    core=nd.binary_erosion(mh,iterations=ER)&nd.binary_erosion(mc,iterations=ER)&(fid>=0)
    ys,xs=np.nonzero(core); r=np.log(np.clip(h[ys,xs]+4,8,None)/np.clip(c[ys,xs]+4,8,None)); r=np.clip(r,np.log(.6),np.log(1.6))
    wt=np.full(len(ys),1.0 if cam=='65' else W13)
    u=uv[ys,xs,0]%1*GR-0.5; v=uv[ys,xs,1]%1*GR-0.5; x0=np.floor(u).astype(int); y0=np.floor(v).astype(int); fx=u-x0; fy=v-y0
    for dx,dy,ww in [(0,0,(1-fx)*(1-fy)),(1,0,fx*(1-fy)),(0,1,(1-fx)*fy),(1,1,fx*fy)]:
        xx=np.clip(x0+dx,0,GR-1); yy=np.clip(y0+dy,0,GR-1); ww=ww*wt; np.add.at(w,(yy,xx),ww); np.add.at(acc,(yy,xx),r*ww[:,None])
    print(cell,'px',len(ys))
nc=len(cells.split(',')); 
wb=nd.gaussian_filter(w,SG); ab=np.stack([nd.gaussian_filter(acc[...,k],SG) for k in range(3)],-1)
lr=np.where(wb[...,None]>0.05,ab/np.maximum(wb,1e-9)[...,None],0)*np.clip(wb/(0.3*nc),0,1)[...,None]*STEP
A=L(cur); n=A.shape[0]
R=np.stack([np.asarray(Image.fromarray(lr[...,k].astype(np.float32),'F').resize((n,n),Image.BILINEAR)) for k in range(3)],-1)
O=L('atlas_v9_base.png'); new=np.clip(A*np.exp(R),O-CL,O+CL); new=np.clip(np.round(new),0,255).astype(np.uint8)
Image.fromarray(new).save(out); d=np.abs(new.astype(int)-O.astype(int)).max(2)
print('texels changed>2 vs v9',int((d>2).sum()),'at clamp',int((d>=CL-1).sum()),'max',int(d.max()))
