import sys,json; sys.path.insert(0,'/tmp/c1dbg/hm'); import numpy as np; from rebake import *; from uvrelax import islands
A0=np.load('/workspace/c1-rig-test/handfix-loom/mobile_work/arr_v5c.npz'); B=dict(np.load('/tmp/c1dbg/hm/arr_v7pre.npz'))
F=B['F']; UVo=dict(np.load('/tmp/c1dbg/hm/arrR_6.npz'))['UV']; UVn=B['UV']
moved=np.where(np.abs(UVn-UVo).max(1)>1e-9)[0]; mf=np.where(np.isin(F,moved).any(1))[0]
lab=islands(F,len(UVn)); mi=np.unique(lab[mf]); relaxed=np.where(np.isin(lab,mi))[0]; others=np.setdiff1d(np.arange(len(F)),relaxed)
R=2048
co=coverage(UVo,F,others,R)>=0
# relaxed islands: rasterize per island to detect mutual overlap
cnt=np.zeros((R,R),np.int16)
for i in mi:
    c=coverage(UVn,F,relaxed[lab[relaxed]==i],R)>=0; cnt+=c
cn=cnt>0
from scipy import ndimage
er=ndimage.binary_erosion(cn)   # ignore 1px boundary rasterisation ties
res={'moved_verts':int(len(moved)),'relaxed_islands':int(len(mi)),'relaxed_faces':int(len(relaxed)),'overlap_px_with_other_islands':int((cn&co).sum()),'overlap_px_interior':int((er&co).sum()),'mutual_overlap_px':int((cnt>1).sum()),
     'uv_out_of_0_1':int(((UVn[moved]<0)|(UVn[moved]>1)).any(1).sum())}
print(res); json.dump(res,open('/tmp/c1dbg/hm/overlap_v7uv.json','w'))
np.save('/tmp/c1dbg/hm/others_mask.npy',co); np.save('/tmp/c1dbg/hm/relaxed_faces.npy',relaxed)
