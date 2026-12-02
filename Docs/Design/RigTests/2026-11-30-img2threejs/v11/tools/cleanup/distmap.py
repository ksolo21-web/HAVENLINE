import sys,os,shutil,numpy as np; sys.path.insert(0,'/tmp/c1dbg/hm')
from rebake import raster,topx; from uvrelax import islands; from PIL import Image; from scipy import ndimage
A=np.load('/workspace/c1-rig-test/handfix-loom/mobile_work/arr_v7.npz'); F=A['F']; UV=A['UV']; R=2048
lab=islands(F,len(UV)); fl=lab[F[:,0]]
img=np.full((R,R),-1,np.int32)
for f in range(len(F)):
    r=raster(topx(UV[F[f]],R))
    if r is None: continue
    ys,xs,_=r; ok=(ys>=0)&(ys<R)&(xs>=0)&(xs<R); img[ys[ok],xs[ok]]=fl[f]
np.save('islandmap.npy',img); print('islands',fl.max()+1,'uncovered %',100*(img<0).mean())
# boundary = texel whose 4-neighbour has a different id (incl. uncovered)
b=np.zeros((R,R),bool)
for dy,dx in [(0,1),(1,0),(0,-1),(-1,0)]: b|=np.roll(img,(dy,dx),(0,1))!=img
d=ndimage.distance_transform_edt(~b); np.save('borderdist.npy',d.astype(np.float32))
g=np.clip(d*16,0,255).astype(np.uint8); os.makedirs('dm',exist_ok=True)
Image.fromarray(np.stack([g,g,g],-1)).save('dm/atlas_base.png')
for n in ['atlas_mr','atlas_nrm']: shutil.copy('/workspace/c1-rig-test/handfix-loom/mobile_work/atlas_v7/'+n+'.png','dm/')
