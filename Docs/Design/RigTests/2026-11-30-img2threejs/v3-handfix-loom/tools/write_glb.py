"""Write after_{rigged,walking,running}.glb: prim0 = original mesh minus old caps (compacted; changed data only on
hand vertices), prim1 = rebuilt rounded side walls with their own small baked texture set. Everything else
(skeleton, IBMs, animations, original images) is copied byte-for-byte."""
import sys, json, hashlib, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from pygltflib import GLTF2, BufferView, Accessor, Material, PbrMetallicRoughness, TextureInfo, NormalMaterialTexture, Image as GImage, Texture, Primitive, Attributes
W_DIR='/workspace/c1-rig-test/handfix-loom/work/'; SRC='/workspace/c1-rig-test/meshy2/'
A=np.load(W_DIR+'after_arrays.npz'); VUV=np.load(W_DIR+'wall_uv.npy')
nV=len(A['P']); capV=A['capV']
keep=np.ones(nV,bool); keep[capV]=False
remap=np.full(nV,-1); remap[keep]=np.arange(keep.sum())
F0n=A['F0n']; assert (remap[F0n]>=0).all()
def build(name):
    g=GLTF2().load(SRC+name+'_reweighted.glb'); blob=g.binary_blob(); pr=g.meshes[0].primitives[0]
    views=[blob[(bv.byteOffset or 0):(bv.byteOffset or 0)+bv.byteLength] for bv in g.bufferViews]
    newdata={pr.attributes.POSITION:A['P'][keep].astype(np.float32),pr.attributes.NORMAL:A['Nnew'][keep].astype(np.float32),
             pr.attributes.JOINTS_0:A['J1'][keep].astype(np.uint8),pr.attributes.WEIGHTS_0:A['W1'][keep].astype(np.float32),
             pr.indices:remap[F0n].astype(np.uint32).ravel()}
    # TEXCOORD_0 unchanged values, compacted
    src_uv=g.accessors[pr.attributes.TEXCOORD_0]; bvu=g.bufferViews[src_uv.bufferView]
    uv=np.frombuffer(views[src_uv.bufferView],np.float32).reshape(-1,2); newdata[pr.attributes.TEXCOORD_0]=uv[keep]
    for ai,arr in newdata.items():
        a=g.accessors[ai]; views[a.bufferView]=arr.tobytes(); a.count=int(arr.shape[0]) if arr.ndim>1 else int(arr.size)
        if ai==pr.attributes.POSITION: a.min=arr.min(0).tolist(); a.max=arr.max(0).tolist()
    # prim1
    VP=A['VP'].astype(np.float32); add=[(VP,'VEC3',5126,34962),(A['VN'].astype(np.float32),'VEC3',5126,34962),(VUV.astype(np.float32),'VEC2',5126,34962),
         (A['VJ'].astype(np.uint8),'VEC4',5121,34962),(A['VW'].astype(np.float32),'VEC4',5126,34962),(A['WF'].astype(np.uint32).ravel(),'SCALAR',5125,34963)]
    acc_ids=[]
    for arr,typ,ct,tgt in add:
        views.append(arr.tobytes()); g.bufferViews.append(BufferView(buffer=0,byteOffset=0,byteLength=0,target=tgt))
        ac=Accessor(bufferView=len(g.bufferViews)-1,componentType=ct,count=int(arr.shape[0]) if arr.ndim>1 else int(arr.size),type=typ)
        if typ=='VEC3' and len(acc_ids)==0: ac.min=arr.min(0).tolist(); ac.max=arr.max(0).tolist()
        g.accessors.append(ac); acc_ids.append(len(g.accessors)-1)
    img_ids=[]
    for k in ('base','mr','nrm'):
        b=open(W_DIR+f'wall_{k}.png','rb').read(); views.append(b); g.bufferViews.append(BufferView(buffer=0,byteOffset=0,byteLength=0))
        g.images.append(GImage(bufferView=len(g.bufferViews)-1,mimeType='image/png',name=f'GloveSideWall_{k}')); g.textures.append(Texture(sampler=0,source=len(g.images)-1)); img_ids.append(len(g.textures)-1)
    g.materials.append(Material(name='GloveSideWall',doubleSided=True,alphaMode='OPAQUE',pbrMetallicRoughness=PbrMetallicRoughness(baseColorFactor=[1,1,1,1],metallicFactor=1.0,roughnessFactor=1.0,
        baseColorTexture=TextureInfo(index=img_ids[0]),metallicRoughnessTexture=TextureInfo(index=img_ids[1])),normalTexture=NormalMaterialTexture(index=img_ids[2],scale=1.0)))
    g.meshes[0].primitives.append(Primitive(attributes=Attributes(POSITION=acc_ids[0],NORMAL=acc_ids[1],TEXCOORD_0=acc_ids[2],JOINTS_0=acc_ids[3],WEIGHTS_0=acc_ids[4]),indices=acc_ids[5],material=len(g.materials)-1,mode=4))
    out=bytearray()
    for bv,data in zip(g.bufferViews,views):
        while len(out)%4: out+=b'\0'
        bv.byteOffset=len(out); bv.byteLength=len(data); out+=data
    while len(out)%4: out+=b'\0'
    g.buffers[0].byteLength=len(out); g.set_binary_blob(bytes(out))
    p=W_DIR+f'after_{name}.glb'; g.save_binary(p); return p
for n in ['rigged','walking','running']:
    p=build(n); print(p, hashlib.sha256(open(p,'rb').read()).hexdigest())
np.save(W_DIR+'compact_keep.npy',keep)
