"""Kaleb's decision (via Alfred, 2026-11-30): keep the belt, NO orange trim. Recolours the saturated orange trim texels of
the COAT (atlas texels covered by coat faces: centroid y>0.6 m, not head/neck-skin/hand/leg dominant) to the coat's own
blue, keeping the texel's shading (luminance ratio). Input mobile_work/atlas_base_orange.png -> atlas_base.png."""
import sys, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from PIL import Image, ImageDraw
from pygltflib import GLTF2
O='/workspace/c1-rig-test/handfix-loom/mobile_work/'
A=np.load(O+'mobile_arrays.npz'); P,UV,F,J,W=A['P'],A['UV'],A['F'],A['J'],A['W']
g=GLTF2().load('/workspace/c1-rig-test/meshy2/rigged_reweighted.glb'); names=[g.nodes[j].name.replace('mixamorig:','') for j in g.skins[0].joints]
dom=np.array([names[J[v,np.argmax(W[v])]] for v in range(len(P))])
bad=np.array([any(k in n for k in ('Hand','Head','Foot','Toe')) for n in dom])
coatf=(P[F][:,:,1].mean(1)>0.6)&~bad[F].any(1)
beltf=A['region_f']==2  # belt region: only vivid trim orange (belt leather is darker/less saturated)
im=Image.open(O+'atlas_base_orange.png').convert('RGB'); S=im.size[0]
mask=Image.new('L',im.size,0); dr=ImageDraw.Draw(mask)
for f in F[coatf]: dr.polygon([(float(u*S),float(v*S)) for u,v in UV[f]],fill=255)
from scipy import ndimage
cm=ndimage.binary_dilation(np.array(mask)>0,iterations=3)
bm=Image.new('L',im.size,0); db=ImageDraw.Draw(bm)
for f in F[beltf]: db.polygon([(float(u*S),float(v*S)) for u,v in UV[f]],fill=255)
bm=ndimage.binary_dilation(np.array(bm)>0,iterations=2)
a=np.asarray(im).astype(float)/255; mx=a.max(2); mn=a.min(2); sat=(mx-mn)/np.maximum(mx,1e-6)
r,gg,b=a[...,0],a[...,1],a[...,2]
hue=np.degrees(np.arctan2(np.sqrt(3)*(gg-b),2*r-gg-b))%360
orange=((hue>8)&(hue<42)&(sat>0.5)&(mx>0.5)&cm&~bm)|((hue>12)&(hue<40)&(sat>0.75)&(mx>0.78)&bm)
blue=(hue>195)&(hue<225)&(sat>0.5)&cm
L=lambda x: 0.2126*x[...,0]+0.7152*x[...,1]+0.0722*x[...,2]
tb=np.median(a[blue],0); Lo=np.median(L(a[orange][None])[0]) if orange.any() else 1
soft=ndimage.gaussian_filter(orange.astype(float),0.8)  # soft edge against the neighbouring texels
new=np.clip(tb[None,None,:]*(L(a)/max(Lo,1e-3))[...,None],0,1)
out=a*(1-soft[...,None])+new*soft[...,None]
Image.fromarray((out*255+0.5).astype(np.uint8)).save(O+'atlas_base.png')
rep={'orange_texels':int(orange.sum()),'coat_mask_texels':int(cm.sum()),'target_blue_rgb':[round(float(x)*255) for x in tb]}
json.dump(rep,open(O+'recolor_report.json','w')); print(rep)
