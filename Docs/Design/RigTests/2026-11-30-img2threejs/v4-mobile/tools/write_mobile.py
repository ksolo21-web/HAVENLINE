"""Write mobile/c1_coatA_mobile_{rigged,walking,running}.glb from Alfred's v2 GLB structure (same nodes, skin, IBMs,
animations byte-identical), with ONE primitive/material: decimated mesh (mobile_work/mobile_arrays.npz) and the
merged atlas (base 2048 JPEG, metallic-roughness 1024 JPEG, normal 1024 PNG). usage: write_mobile.py [arrays.npz] [suffix]"""
import sys, io, json, hashlib, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from pygltflib import GLTF2
from PIL import Image
H='/workspace/c1-rig-test/handfix-loom/'; O=H+'mobile_work/'; SRC='/workspace/c1-rig-test/meshy2/'
arrp=sys.argv[1] if len(sys.argv)>1 else O+'mobile_arrays.npz'; suf=sys.argv[2] if len(sys.argv)>2 else ''
A=np.load(arrp)
def enc(path,fmt,q=92):
    b=io.BytesIO(); im=Image.open(path).convert('RGB')
    im.save(b,format=fmt,quality=q,optimize=True) if fmt=='JPEG' else im.save(b,format=fmt,optimize=True); return b.getvalue()
IMG={0:(enc(O+'atlas_nrm.png','PNG'),'image/png'),1:(enc(O+'atlas_base.png','JPEG'),'image/jpeg'),2:(enc(O+'atlas_mr.png','JPEG'),'image/jpeg')}
out={}
for name in ['rigged','walking','running']:
    g=GLTF2().load(SRC+name+'_reweighted.glb'); blob=g.binary_blob(); pr=g.meshes[0].primitives[0]
    views=[blob[(bv.byteOffset or 0):(bv.byteOffset or 0)+bv.byteLength] for bv in g.bufferViews]
    nd={pr.attributes.POSITION:A['P'].astype(np.float32),pr.attributes.NORMAL:A['N'].astype(np.float32),pr.attributes.TEXCOORD_0:A['UV'].astype(np.float32),
        pr.attributes.JOINTS_0:A['J'].astype(np.uint8),pr.attributes.WEIGHTS_0:A['W'].astype(np.float32)}
    F=A['F'].astype(np.uint32 if len(A['P'])>65535 else np.uint16).ravel()
    for ai,arr in nd.items():
        a=g.accessors[ai]; views[a.bufferView]=np.ascontiguousarray(arr).tobytes(); a.count=int(arr.shape[0]); a.byteOffset=None
        if ai==pr.attributes.POSITION: a.min=arr.min(0).tolist(); a.max=arr.max(0).tolist()
    a=g.accessors[pr.indices]; views[a.bufferView]=F.tobytes(); a.count=int(F.size); a.componentType=5125 if F.dtype==np.uint32 else 5123; a.byteOffset=None
    for i,im in enumerate(g.images[:3]):
        views[im.bufferView]=IMG[i][0]; im.mimeType=IMG[i][1]
    ob=bytearray()
    for bv,data in zip(g.bufferViews,views):
        while len(ob)%4: ob+=b'\0'
        bv.byteOffset=len(ob); bv.byteLength=len(data); ob+=data
    while len(ob)%4: ob+=b'\0'
    g.buffers[0].byteLength=len(ob); g.set_binary_blob(bytes(ob))
    p=H+f'mobile/c1_coatA_mobile_{name}{suf}.glb'; g.save_binary(p)
    out[name]={'path':p,'sha256':hashlib.sha256(open(p,'rb').read()).hexdigest(),'bytes':len(open(p,'rb').read())}
    print(name,out[name],flush=True)
json.dump(out,open(H+f'mobile_work/written{suf}.json','w'),indent=1)
