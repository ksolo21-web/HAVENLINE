"""Atlas hardening for VRAM block compression + mipmaps (Loom v5b; Warden v5 #2 purple face blotches / red coat specks).
1. Island coverage: every UV triangle rasterised (conservative, +1 px) at atlas resolution.
2. Stray texels: inside FACE/HEAD triangles, blue/purple texels (b > r + 0.08) surrounded by skin are replaced by the
   local median of non-stray texels; inside COAT triangles (body region, y 0.6-1.6 m), red/orange/rust texels are
   replaced the same way. Cream pocket flaps, white fur, black zip and the brown belt are not touched.
3. Gutter bleed: every texel outside the islands takes the colour of the nearest island texel (EDT), so 4x4 blocks and
   mip levels never average in foreign colours. Applied to base colour, metallic-roughness and normal maps.
4. JPEG written by write_mobile.py with 4:4:4 chroma (no chroma subsampling bleed).
usage: atlas_fix.py <arrays.npz> <in atlas dir> <out atlas dir> <report.json>"""
import sys, os, json, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, median_filter, binary_dilation
A=np.load(sys.argv[1]); P,F,UV,rf=A['P'],A['F'],A['UV'],A['region_f']; ID=sys.argv[2].rstrip('/')+'/'; OD=sys.argv[3].rstrip('/')+'/'; os.makedirs(OD,exist_ok=True)
base=np.asarray(Image.open(ID+'atlas_base.png').convert('RGB')).astype(np.float32)/255; S=base.shape[0]
cy=P[F][:,:,1].mean(1)
def rast(faces,res):
    m=Image.new('L',(res,res),0); d=ImageDraw.Draw(m)
    for f in faces: d.polygon([tuple(x) for x in UV[F[f]]*res],fill=255,outline=255)
    return np.asarray(m)>0
cov=binary_dilation(rast(range(len(F)),S),iterations=1)
face_m=rast(np.where(rf==1)[0],S); coat_m=rast(np.where((rf==0)&(cy>0.6)&(cy<1.6))[0],S)
# protect: texels also used by non-face triangles (for face rule) / by belt, hands, head, boots (for coat rule)
other_f=rast(np.where(rf!=1)[0],S); other_c=rast(np.where(~((rf==0)&(cy>0.6)&(cy<1.6)))[0],S)
r,g,b=base[...,0],base[...,1],base[...,2]
stray_face=face_m&~other_f&(b>r+0.08)&(b>0.25)
stray_coat=coat_m&~other_c&(((r>0.45)&(g<0.45)&(r>b+0.10))|((r>b+0.05)&(r>g+0.08)&(g<0.45)&(r>0.2)))
stray=stray_face|stray_coat
fixed=base.copy()
for it in range(3):
    # local median of non-stray texels: fill stray with NaN-free median by iterative 5x5 median on a masked copy
    tmp=fixed.copy(); 
    _,(iy,ix)=distance_transform_edt(stray,return_indices=True)   # nearest non-stray texel
    tmp[stray]=fixed[iy[stray],ix[stray]]
    med=np.stack([median_filter(tmp[...,c],size=5) for c in range(3)],-1)
    fixed[stray]=med[stray]
def bleed(img,mask):
    _,(iy,ix)=distance_transform_edt(~mask,return_indices=True); return img[iy,ix]
fixed=bleed(fixed,cov)
Image.fromarray((np.clip(fixed,0,1)*255+0.5).astype(np.uint8)).save(OD+'atlas_base.png')
rep={'atlas_res':S,'island_coverage_frac':round(float(cov.mean()),4),'stray_face_texels':int(stray_face.sum()),'stray_coat_texels':int(stray_coat.sum()),'gutter_texels_filled':int((~cov).sum())}
for nm in ('atlas_mr.png','atlas_nrm.png'):
    im=np.asarray(Image.open(ID+nm).convert('RGB')); s2=im.shape[0]
    c2=binary_dilation(rast(range(len(F)),s2),iterations=1)
    Image.fromarray(bleed(im,c2)).save(OD+nm); rep[nm+'_gutter_filled']=int((~c2).sum())
json.dump(rep,open(sys.argv[4],'w'),indent=1); print(rep)
