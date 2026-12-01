"""Loom mesh-swap writer: copy a template GLB (rig, skin, IBMs, animations untouched) and replace only the skinned
primitive's vertex/index data and the three atlas images. usage: write_v7.py template.glb arrays.npz atlas_dir out.glb"""
import sys,io,json,hashlib,numpy as np
from pygltflib import GLTF2
from PIL import Image
tpl,arrp,AD,out=sys.argv[1:5]
def enc(path,fmt,q=92):
    b=io.BytesIO(); im=Image.open(path).convert('RGB')
    im.save(b,format=fmt,quality=q,optimize=True,subsampling=0) if fmt=='JPEG' else im.save(b,format=fmt,optimize=True); return b.getvalue()
A=np.load(arrp); g=GLTF2().load(tpl); blob=g.binary_blob()
views=[blob[(bv.byteOffset or 0):(bv.byteOffset or 0)+bv.byteLength] for bv in g.bufferViews]
pr=[p for me in g.meshes for p in me.primitives][0]; at=pr.attributes
def put(acc_i,arr,ctype):
    acc=g.accessors[acc_i]; data=np.ascontiguousarray(arr.astype(ctype)); views[acc.bufferView]=data.tobytes(); acc.byteOffset=None; acc.count=len(arr)
    if acc.min is not None: acc.min=arr.min(0).tolist() if arr.ndim>1 else [float(arr.min())]
    if acc.max is not None: acc.max=arr.max(0).tolist() if arr.ndim>1 else [float(arr.max())]
    bv=g.bufferViews[acc.bufferView]; bv.byteLength=len(views[acc.bufferView])
# shared bufferViews between accessors would break; assert unique
used=[g.accessors[i].bufferView for i in [at.POSITION,at.NORMAL,at.TEXCOORD_0,at.JOINTS_0,at.WEIGHTS_0,pr.indices]]
assert len(set(used))==6
W=A['W']/A['W'].sum(1,keepdims=True)
put(at.POSITION,A['P'],np.float32); put(at.NORMAL,A['N'],np.float32); put(at.TEXCOORD_0,A['UV'],np.float32)
put(at.JOINTS_0,A['J'],np.uint8); put(at.WEIGHTS_0,W,np.float32)
if 'T' in A.files:   # optional TANGENT attribute (crowd LOD baked normal map)
    from pygltflib import Accessor, BufferView
    tdat=np.ascontiguousarray(A['T'].astype(np.float32)); views.append(tdat.tobytes())
    g.bufferViews.append(BufferView(buffer=0,byteOffset=0,byteLength=len(views[-1]),target=34962))
    g.accessors.append(Accessor(bufferView=len(g.bufferViews)-1,componentType=5126,count=len(tdat),type='VEC4'))
    at.TANGENT=len(g.accessors)-1
idx=A['F'].reshape(-1); assert idx.max()<65535; put(pr.indices,idx.reshape(-1,1),np.uint16); g.accessors[pr.indices].min=[int(idx.min())]; g.accessors[pr.indices].max=[int(idx.max())]
import os; BF=os.environ.get('BASE_FMT','JPEG'); BQ=int(os.environ.get('BASE_Q','92'))
IMG={0:enc(AD+'atlas_nrm.png','PNG'),1:enc(AD+'atlas_base.png',BF,BQ),2:enc(AD+'atlas_mr.png','JPEG')}
if BF=='PNG': g.images[1].mimeType='image/png'
for k,b in IMG.items(): views[g.images[k].bufferView]=b; g.bufferViews[g.images[k].bufferView].byteLength=len(b)
# repack
off=0; nb=b''
parts=[]
for i,v in enumerate(views):
    pad=(-off)%4; parts.append(b'\0'*pad); off+=pad; g.bufferViews[i].byteOffset=off; parts.append(v); off+=len(v)
nb=b''.join(parts); g.buffers[0].byteLength=len(nb); g.set_binary_blob(nb); g.save_binary(out)
print(out,hashlib.sha256(open(out,'rb').read()).hexdigest(),len(open(out,'rb').read()))
