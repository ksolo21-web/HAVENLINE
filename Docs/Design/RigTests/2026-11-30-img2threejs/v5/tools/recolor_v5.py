"""v5 recolour (Loom). Re-does Kaleb's 'no orange trim' recolour from the ORIGINAL atlas (atlas_base_orange.png) and removes
the v4 residue Warden listed: orange smear above/below the buckle (belt-region texels were excluded in v4), red-orange dots
at the chest-pocket corners, the red cuff line, and blue speckle inside the cream pocket flaps (v4's soft blend painted
blue into cream texels). Rules (atlas texels covered by coat or belt faces, never head/hands/legs/boots):
  warm  = hue 345..45 deg, saturation > 0.60, value > 0.40 (coat) | red hue 340..15, sat > 0.40 (pocket dots, cuff line)  |  value > 0.70 & sat > 0.60 (belt region: bright trim, not leather)
  warm texels -> coat blue with the texel's own luminance; hard edge (no soft blend into cream)
  cream = hue 25..70, sat 0.12..0.55, value > 0.62; flaps = closing(cream); non-cream texels inside a flap -> median cream
usage: recolor_v5.py <arrays.npz> <rigged glb (bone names)>   -> mobile_work/atlas_base.png (+ recolor_v5_report.json)"""
import sys, json, numpy as np
from PIL import Image, ImageDraw
from pygltflib import GLTF2
from scipy import ndimage
O='/workspace/c1-rig-test/handfix-loom/mobile_work/'
A=np.load(sys.argv[1]); P,UV,F,J,W=A['P'],A['UV'],A['F'],A['J'],A['W']
g=GLTF2().load(sys.argv[2]); names=[g.nodes[j].name.replace('mixamorig:','') for j in g.skins[0].joints]
dom=np.array([names[J[v,np.argmax(W[v])]] for v in range(len(P))])
bad=np.array([any(k in n for k in ('Hand','Head','Foot','Toe')) for n in dom])
coatf=(P[F][:,:,1].mean(1)>0.6)&~bad[F].any(1)&(A['region_f']!=2)
beltf=A['region_f']==2
im=Image.open(O+'atlas_base_orange.png').convert('RGB'); S=im.size[0]
def raster(faces,grow):
    mk=Image.new('L',im.size,0); d=ImageDraw.Draw(mk)
    for f in F[faces]: d.polygon([(float(u*S),float(v*S)) for u,v in UV[f]],fill=255)
    m0=np.array(mk)>0
    return ndimage.binary_dilation(m0,iterations=grow) if grow>0 else m0
cm=raster(coatf,3); bm=raster(beltf,2)
# texels shared with protected parts stay untouched
protf=(bad[F].any(1)|(P[F][:,:,1].mean(1)<0.6)|np.isin(A['region_f'],[1,3]))&~coatf&~beltf; pm=raster(protf,4)   # head/face, hands, legs/boots (+4 px)
a=np.asarray(im).astype(float)/255; mx=a.max(2); mn=a.min(2); sat=(mx-mn)/np.maximum(mx,1e-6)
r,gg,b=a[...,0],a[...,1],a[...,2]; hue=np.degrees(np.arctan2(np.sqrt(3)*(gg-b),2*r-gg-b))%360
warmh=(hue>345)|(hue<45)
redh=(hue>340)|(hue<15)
warm=((warmh&(sat>0.60)&(mx>0.40)&cm)|(redh&(sat>0.40)&(mx>0.30)&cm)|(warmh&(sat>0.60)&(mx>0.70)&bm))&~pm   # sat>0.60 keeps the cream pocket patches (sat ~0.3-0.5)
# global pass: vivid trim orange / red anywhere outside the protected skin, hair, boots and hands texels
warm|=((((hue>8)&(hue<40)&(sat>0.65)&(mx>0.6))|(redh&(sat>0.45)&(mx>0.3)))&~pm)
blue=(hue>195)&(hue<225)&(sat>0.5)&cm&~warm
L=lambda x: 0.2126*x[...,0]+0.7152*x[...,1]+0.0722*x[...,2]
tb=np.median(a[blue],0); Lb=np.median(L(a[blue][None])[0]); Lw=L(a)
new=np.clip(tb[None,None,:]*(np.clip(Lw/np.median(Lw[warm]),0.45,1.6))[...,None],0,1)
out=a.copy(); out[warm]=new[warm]
# cream pocket flaps: fill non-cream specks inside each flap with the flap's median cream
o2=out; mx2=o2.max(2); sat2=(mx2-o2.min(2))/np.maximum(mx2,1e-6); r2,g2,b2=o2[...,0],o2[...,1],o2[...,2]
hue2=np.degrees(np.arctan2(np.sqrt(3)*(g2-b2),2*r2-g2-b2))%360
cream=(hue2>25)&(hue2<70)&(sat2>0.12)&(sat2<0.55)&(mx2>0.62)&cm
flap=ndimage.binary_opening(ndimage.binary_closing(cream,iterations=3),iterations=1)
lab,n=ndimage.label(flap); fixed=0
for i in range(1,n+1):
    reg=lab==i
    if reg.sum()<40: continue
    cr=reg&cream; 
    if cr.sum()<20: continue
    med=np.median(out[cr],0); sp=reg&~cream; out[sp]=med; fixed+=int(sp.sum())
Image.fromarray((out*255+0.5).astype(np.uint8)).save(O+'atlas_base.png')
rep={'source':'atlas_base_orange.png (original Meshy colours)','warm_texels_recoloured':int(warm.sum()),'warm_in_belt_region':int((warm&bm).sum()),
     'flap_regions':int(n),'flap_speckle_texels_filled':fixed,'target_blue_rgb':[round(float(x)*255) for x in tb]}
json.dump(rep,open(O+'recolor_v5_report.json','w'),indent=1); print(rep)
