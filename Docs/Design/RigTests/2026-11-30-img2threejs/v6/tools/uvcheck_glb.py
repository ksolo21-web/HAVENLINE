"""Independent GLB UV check (reads the GLB, not the arrays): zero-area UV tris and sub-texel UV tris at base atlas res."""
import sys,json,numpy as np
sys.argv_saved=sys.argv; sys.path.insert(0,'/workspace/warden-c1v4m')
import importlib.util,io
from PIL import Image
src=open('/workspace/warden-c1v4m/measure.py').read().split('out={}')[0]; ns={}; exec(src,ns)
out={}
for p in sys.argv_saved[1:]:
    b,j,bin_=ns['load'](p); pr=j['meshes'][0]['primitives'][0]
    uv=ns['acc'](j,bin_,pr['attributes']['TEXCOORD_0']).astype(float); I=ns['acc'](j,bin_,pr['indices']).reshape(-1,3)
    bt=j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']; img=j['images'][j['textures'][bt]['source']]
    bv=j['bufferViews'][img['bufferView']]; res=Image.open(io.BytesIO(bin_[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']])).size[0]
    t=uv[I]; a=0.5*np.abs((t[:,1,0]-t[:,0,0])*(t[:,2,1]-t[:,0,1])-(t[:,2,0]-t[:,0,0])*(t[:,1,1]-t[:,0,1]))
    out[p.split('/')[-1]]={'tris':len(I),'base_res':res,'zero_uv_area_tris(<1e-12)':int((a<1e-12).sum()),'uv_area_lt_0.01px2':int((a*res*res<0.01).sum()),'uv_area_lt_0.5px2':int((a*res*res<0.5).sum())}
print(json.dumps(out,indent=1))
