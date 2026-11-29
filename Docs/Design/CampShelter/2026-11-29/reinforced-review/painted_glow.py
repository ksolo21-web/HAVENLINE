"""Paint a UV-aligned emissive mask using only original warm glass islands."""
import io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
src, dest = map(Path,sys.argv[1:3])
data=src.read_bytes()
n=struct.unpack_from('<I',data,12)[0];g=json.loads(data[20:20+n]);off=28+n
prim=g['meshes'][0]['primitives'][0]
def get(aidx,d):
    a=g['accessors'][aidx];v=g['bufferViews'][a['bufferView']]
    dt={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']]
    return np.frombuffer(data,dt,a['count']*d,off+v['byteOffset']+a.get('byteOffset',0)).reshape(-1,d)
p=get(prim['attributes']['POSITION'],3)[:,[0,2,1]];p[:,1]*=-1
uv=get(prim['attributes']['TEXCOORD_0'],2)
polys=get(prim['indices'],1).reshape(-1,3)
i=g['images'][g['textures'][g['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
v=g['bufferViews'][i['bufferView']]
albedo=Image.open(io.BytesIO(data[off+v['byteOffset']:off+v['byteOffset']+v['byteLength']])).convert('RGB')
a=np.asarray(albedo).astype(np.float32)/255
q=p[polys].mean(axis=1)
lantern=(np.abs(q[:,0])<.097)&(q[:,1]<-.797)&(q[:,2]>.138)&(q[:,2]<.301)
windows=(np.abs(q[:,0])>.55)&(np.abs(q[:,0])<.65)&(abs(q[:,1])<.179)&(q[:,2]<-.206)&(q[:,2]>-.44)
mask=Image.new('L',albedo.size)
draw=ImageDraw.Draw(mask)
size=np.asarray(albedo.size)-1
for poly in polys[lantern|windows]:
    draw.polygon([tuple(pt) for pt in uv[poly]*size],fill=255)
geo=np.asarray(mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(.8))).astype(np.float32)/255.
# Leave iron, timber, and mullions dark; isolated pixels cannot turn nearby timber into a light.
r,gc,b=np.rollaxis(a,2)
wax=np.clip((gc-.30)/.35,0,1)*np.clip((gc-b-.055)/.31,0,1)*np.clip((r-.37)/.30,0,1)
strength=geo*wax
emission=np.stack([np.sqrt(strength),np.sqrt(strength)*.67,np.sqrt(strength)*.18],axis=-1)
Image.fromarray(np.uint8(np.clip(emission,0,1)*255),'RGB').save(dest,optimize=True)
print('painted UV-localized nonzero pixels',int((strength>0).sum()))
