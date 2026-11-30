"""base-atlas fill variants. usage: fill.py MODE outdir   MODE: pushpull | pushpull_png"""
import sys,os,shutil,numpy as np; from PIL import Image
mode,out=sys.argv[1],sys.argv[2]; os.makedirs(out,exist_ok=True)
SRC='/workspace/c1-rig-test/handfix-loom/mobile_work/atlas_v7/'
img=np.asarray(Image.open(SRC+'atlas_base.png').convert('RGB')).astype(np.float64)
cov=(np.load('/tmp/c1dbg/cl/islandmap.npy')>=0)
def pushpull(img,w):
    if img.shape[0]<=1: return img
    c=img*w[...,None]; H=img.shape[0]//2
    cs=c.reshape(H,2,H,2,3).sum((1,3)); ws=w.reshape(H,2,H,2).sum((1,3))
    low=np.where(ws[...,None]>0, cs/np.maximum(ws,1e-9)[...,None], 0)
    low=pushpull(low,(ws>0).astype(float))
    up=np.repeat(np.repeat(low,2,0),2,1)
    return np.where(w[...,None]>0,img,up)
if mode.startswith('pushpull'):
    r=pushpull(img,cov.astype(float))
elif mode=='nearest':
    from scipy import ndimage
    idx=ndimage.distance_transform_edt(~cov,return_distances=False,return_indices=True); r=img[idx[0],idx[1]]
elif mode=='nearest_pp':  # nearest for a band of K texels, push-pull beyond
    from scipy import ndimage
    K=int(os.environ.get('K','4'))
    d,idx=ndimage.distance_transform_edt(~cov,return_indices=True); near=img[idx[0],idx[1]]
    band=cov|(d<=K); r=pushpull(np.where(band[...,None],near,0),band.astype(float))
S=float(os.environ.get('SIGMA','0'))
if S>0:
    from scipy import ndimage
    r=np.stack([ndimage.gaussian_filter(r[...,c],S) for c in range(3)],-1)
o=np.clip(np.round(r),0,255).astype(np.uint8); Image.fromarray(o).save(out+'/atlas_base.png')
for n in ['atlas_mr','atlas_nrm']: shutil.copy(SRC+n+'.png',out)
print('changed px',int((o!=img.astype(np.uint8)).any(2).sum()))
