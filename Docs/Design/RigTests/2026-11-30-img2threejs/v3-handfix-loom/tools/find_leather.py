"""Find clean glove-leather rectangles in the original base-colour texture (fully inside glove UV triangles)."""
import sys,io,json,numpy as np; sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from PIL import Image, ImageDraw
Image.MAX_IMAGE_PIXELS=None
m=load('/workspace/c1-rig-test/meshy2/rigged_reweighted.glb'); g=m.g
UV=m.acc(g.meshes[0].primitives[0].attributes.TEXCOORD_0)
bv=g.bufferViews[g.images[1].bufferView]; T=np.asarray(Image.open(io.BytesIO(m.blob[bv.byteOffset:bv.byteOffset+bv.byteLength])).convert('RGB'))
R=1024; sc=R
hm=hand_mask(m,'Left',0)|hand_mask(m,'Right',0)
th=np.isin(m.dom,[m.nm.index(f'{s}HandThumb{k}') for s in SIDES for k in (1,2,3,4)])
F=m.F[(hm&~th)[m.F].all(1)]
mask=Image.new('L',(R,R),0); d=ImageDraw.Draw(mask)
for f in F: d.polygon([tuple(UV[v]*R) for v in f],fill=255)
M=np.asarray(mask)>0
# erode by 2 px to stay off chart borders
from scipy.ndimage import binary_erosion, uniform_filter
M=binary_erosion(M,iterations=2)
# candidate rects (w x h at 1024 res) fully inside mask, scored by low texture variance (no seams)
Tl=np.asarray(Image.fromarray(T).resize((R,R),Image.BOX)).astype(float)
best=[]
for (w,h) in [(34,12),(12,34)]:
    ii=np.cumsum(np.cumsum(M.astype(int),0),1)
    for y in range(0,R-h,2):
        for x in range(0,R-w,2):
            s=ii[y+h-1,x+w-1]-(ii[y-1,x+w-1] if y>0 else 0)-(ii[y+h-1,x-1] if x>0 else 0)+(ii[y-1,x-1] if x>0 and y>0 else 0)
            if s==w*h:
                patch=Tl[y:y+h,x:x+w]; best.append((float(patch.std(axis=(0,1)).mean()),x,y,w,h,patch.mean((0,1)).round().tolist()))
best.sort(); print(len(best)); print(best[:15])
json.dump(best[:200],open('/workspace/c1-rig-test/handfix-loom/work/leather_rects.json','w'))
