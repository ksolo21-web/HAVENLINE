"""Loom v5: paint the atlas texels of listed triangles (wrong-colour clusters the shard re-map can't fix because their
whole UV neighbourhood carries the same foreign colour) with the median coat colour from a ring around them.
usage: paint_faces.py <arrays.npz> <atlas png in/out> <report.json> <face ids comma-separated>"""
import sys, json, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation
A=np.load(sys.argv[1]); F,UV=A['F'],A['UV']; im=np.asarray(Image.open(sys.argv[2]).convert('RGB')).copy(); S=im.shape[0]
fs=[int(x) for x in sys.argv[4].split(',')]
m=Image.new('L',(S,S),0); d=ImageDraw.Draw(m)
for f in fs: d.polygon([tuple(x) for x in UV[F[f]]*S],fill=255)
m=binary_dilation(np.asarray(m)>0,iterations=2)
ring=binary_dilation(m,iterations=10)&~m
rc=im[ring].astype(float); blu=rc[:,2]>rc[:,0]+60
col=np.median(rc[blu],0) if blu.sum()>20 else np.array([4,89,175.])
im[m]=col.astype(np.uint8); Image.fromarray(im).save(sys.argv[2])
rep={'faces':fs,'texels_painted':int(m.sum()),'colour':col.astype(int).tolist()}
json.dump(rep,open(sys.argv[3],'w'),indent=1); print(rep)
