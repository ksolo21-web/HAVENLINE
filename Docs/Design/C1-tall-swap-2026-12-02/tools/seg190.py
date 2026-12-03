"""seg190.py (from /workspace/havenline-coat-mask/seg.py, re-thresholded for the 1.90 m Coat A proportions)
seg.py -> placeholder_coat_mask.png (2048, L): white on coat cloth only (blue shell + orange coat accent panels), black elsewhere.
Per texel: rasterize the UV layout -> face -> dominant bone + rest-pose 3D point; classify colour in HSV inside coat-bearing bones only."""
import sys, numpy as np; sys.path.insert(0,'/workspace/warden-c1v4m/v6-prestage'); from wlib import Rig; from PIL import Image, ImageDraw
from scipy import ndimage as nd; import colorsys, json, os
C=Rig('src/Character1CoatA190.glb'); P=C.skin({}); F=C.F; UV=C.UV
T=np.asarray(Image.open('src/albedo_Image_0.jpg').convert('RGB')).astype(float)/255; N=T.shape[0]
fid=Image.new('I',(N,N),-1); d=ImageDraw.Draw(fid)
for f,(a,b,c) in enumerate(F): d.polygon([tuple(UV[a]*N),tuple(UV[b]*N),tuple(UV[c]*N)],fill=int(f))
fid=np.asarray(fid).astype(np.int64); cov=fid>=0
# per-face dominant bone (majority of its 3 vertices) and centroid height
fb=C.domname[F]; fy=P[F][:,:,1].mean(1); fx=np.abs(P[F][:,:,0].mean(1))
HEADY=float(os.environ.get('HEADY','1.50')); COATB={'Pelvis','Spine','Chest','Clavicle.L','Clavicle.R','UpperArm.L','UpperArm.R','Forearm.L','Forearm.R'}
fcoat=np.array([sum(b in COATB for b in row)>=2 for row in fb])|(np.array([sum(b=='Head' for b in row)>=2 for row in fb])&(fy<HEADY))|(np.array([sum(b in ('Thigh.L','Thigh.R') for b in row)>=2 for row in fb])&(fy>float(os.environ.get('HEMY','0.74'))))  # coat skirt below the belt rides the thighs on the 1.90 rig
mx=T.max(2); mn=T.min(2); V=mx; S=np.where(mx>0,(mx-mn)/np.maximum(mx,1e-6),0)
r,g,b=T[...,0],T[...,1],T[...,2]; dl=np.maximum(mx-mn,1e-6)
H=np.where(mx==r,((g-b)/dl)%6,np.where(mx==g,(b-r)/dl+2,(r-g)/dl+4))*60
blue=(H>=195)&(H<=235)&(S>0.45)&(V>0.42)
orange=((H>=8)&(H<=40)&(S>0.62)&(V>0.80))
reg=np.zeros_like(cov); reg[cov]=fcoat[fid[cov]]
# coat-height window: exclude the trouser/boot zone and the head (from the rest-pose 3D height of the texel's face)
Y=np.full(cov.shape,np.nan); Y[cov]=fy[fid[cov]]
cfg=json.load(open('seg_cfg.json')) if os.path.exists('seg_cfg.json') else {'ymin':0.0,'ymax':9}
reg&=(Y>=cfg['ymin'])&(Y<=cfg['ymax'])
fhead=np.array([sum(b=='Head' for b in row)>=2 for row in fb]); fr=np.hypot(P[F][:,:,0].mean(1),P[F][:,:,2].mean(1)-float(os.environ.get('NECKZ','-0.03')))
fneck=(fy>float(os.environ.get('NECKY','1.44')))&(fr<float(os.environ.get('NECKR','0.12')))   # scarf / neck opening
HD=np.zeros_like(cov); HD[cov]=fhead[fid[cov]]; NK=np.zeros_like(cov); NK[cov]=fneck[fid[cov]]
m=reg&~NK&(blue|(orange&~HD))
# clean speckle: open/close within covered texels
m=nd.binary_closing(m,iterations=1)&cov; m=nd.binary_opening(m,iterations=1)
# gutter: extend 4 px into uncovered texels only so bilinear/mip sampling at chart edges stays white
grow=nd.binary_dilation(m,iterations=4)&~cov; m=m|grow
out=(m*255).astype(np.uint8); Image.fromarray(out,'L').save('Character1CoatA190_coat_mask.png')
print('white frac of covered', round(float((m&cov).sum()/cov.sum()),4), 'blue',int((reg&blue).sum()),'orange',int((reg&orange).sum()))
if os.environ.get('DIAG'):
    bl=blue
    print('blue texels',int(bl.sum()),'uncovered',int((bl&~cov).sum()),'covered not region',int((bl&cov&~reg).sum()),'neck excl',int((bl&reg&NK).sum()))
    bad=bl&cov&~reg; fb2=fid[bad]; import collections
    print('bones of excluded blue', collections.Counter([tuple(sorted(set(fb[f]))) for f in fb2[::50]]).most_common(8))
    print('heights', np.percentile(fy[fb2],[5,50,95]).round(3))
    print('pelvis-range y filtered?',cfg)
