"""Write mobile/c1_coatA_mobile_{rigged,walking,running}.glb from Alfred's v2 GLB structure (same nodes, skin, IBMs,
animations byte-identical), with ONE primitive/material: decimated mesh (mobile_work/mobile_arrays.npz) and the
merged atlas (base 2048 JPEG, metallic-roughness 1024 JPEG, normal 1024 PNG). usage: write_mobile.py [arrays.npz] [suffix]"""
import sys, io, os, json, hashlib, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from pygltflib import GLTF2
from PIL import Image
H='/workspace/c1-rig-test/handfix-loom/'; O=H+'mobile_work/'; SRC='/workspace/c1-rig-test/meshy2/'
arrp=sys.argv[1] if len(sys.argv)>1 else O+'mobile_arrays.npz'; suf=sys.argv[2] if len(sys.argv)>2 else ''
A=np.load(arrp)
def enc(path,fmt,q=92):
    b=io.BytesIO(); im=Image.open(path).convert('RGB')
    td=int(os.environ.get('TEX_DOWN','1'))
    if td>1: im=im.resize((im.size[0]//td,im.size[1]//td),Image.LANCZOS)
    im.save(b,format=fmt,quality=q,optimize=True,subsampling=0) if fmt=='JPEG' else im.save(b,format=fmt,optimize=True); return b.getvalue()
AD=os.environ.get('ATLAS_DIR',O)   # crowd LOD: its own baked atlas folder
IMG={0:(enc(AD+'atlas_nrm.png','PNG'),'image/png'),1:(enc(AD+'atlas_base.png','JPEG'),'image/jpeg'),2:(enc(AD+'atlas_mr.png','JPEG'),'image/jpeg')}
import os
EDITS=json.load(open(os.environ['RIG_EDITS'])) if os.environ.get('RIG_EDITS') else {}
def apply_rig_edits(g,blob,views):
    if not EDITS: return
    from scipy.spatial.transform import Rotation as Rr
    idx={n.name:i for i,n in enumerate(g.nodes)}
    ROT=EDITS.get('__rot__',{}); TR={k:v for k,v in EDITS.items() if k!='__rot__'}
    for nmk,t in TR.items(): g.nodes[idx[nmk]].translation=[float(x) for x in t]
    # constant translation tracks of edited bones -> new rest
    for a in g.animations:
        for ch in a.channels:
            n=g.nodes[ch.target.node]
            if ch.target.path=='translation' and n.name in TR:
                acc_=g.accessors[a.samplers[ch.sampler].output]
                arr=np.tile(np.array(TR[n.name],np.float32),(acc_.count,1)); views[acc_.bufferView]=arr.tobytes(); acc_.byteOffset=None
                acc_.min=arr.min(0).tolist(); acc_.max=arr.max(0).tolist()
    # local-axis corrections C (q' = q*C); children get C^-1 premultiplied on rotation and translation (rest and tracks)
    if ROT:
        par0={}
        for i,n in enumerate(g.nodes):
            for c in (n.children or []): par0[c]=i
        Cq={idx[k]:Rr.from_quat(v) for k,v in ROT.items()}
        def corr_rot(i,q):
            r=Rr.from_quat(q)
            if par0.get(i) in Cq: r=Cq[par0[i]].inv()*r
            if i in Cq: r=r*Cq[i]
            return r.as_quat()
        def corr_tr(i,t):
            return Cq[par0[i]].inv().apply(t) if par0.get(i) in Cq else np.asarray(t)
        aff=set(Cq)|{c for p_ in Cq for c in (g.nodes[p_].children or [])}
        for a in g.animations:
            for ch in a.channels:
                i=ch.target.node
                if i not in aff or ch.target.path not in ('rotation','translation'): continue
                if ch.target.path=='translation' and par0.get(i) not in Cq: continue
                acc_=g.accessors[a.samplers[ch.sampler].output]; bv=g.bufferViews[acc_.bufferView]
                raw=views[acc_.bufferView]; ncomp=4 if ch.target.path=='rotation' else 3
                assert acc_.componentType==5126
                arr=np.frombuffer(raw,np.float32,count=acc_.count*ncomp,offset=acc_.byteOffset or 0).reshape(-1,ncomp).astype(np.float64)
                new=np.stack([corr_rot(i,q) for q in arr]) if ncomp==4 else np.stack([corr_tr(i,t) for t in arr])
                new=new.astype(np.float32); views[acc_.bufferView]=new.tobytes(); acc_.byteOffset=None
                acc_.min=new.min(0).tolist(); acc_.max=new.max(0).tolist()
        for i in aff:
            n=g.nodes[i]
            n.translation=[float(x) for x in corr_tr(i,n.translation or [0,0,0])]
            n.rotation=[float(x) for x in corr_rot(i,n.rotation or [0,0,0,1])]
    # recompute inverse bind matrices = inverse(rest world)  (Meshy's IBMs were exactly that, err < 4e-7)
    par={}
    for i,n in enumerate(g.nodes):
        for ch in (n.children or []): par[ch]=i
    def local(i):
        n=g.nodes[i]; M=np.eye(4)
        if n.matrix: return np.array(n.matrix).reshape(4,4).T
        S=np.diag(n.scale or [1,1,1]); Rm=Rr.from_quat(n.rotation or [0,0,0,1]).as_matrix()
        M[:3,:3]=Rm@S; M[:3,3]=n.translation or [0,0,0]; return M
    def world(i): return world(par[i])@local(i) if i in par else local(i)
    sk=g.skins[0]; acc_=g.accessors[sk.inverseBindMatrices]
    ibm=np.stack([np.linalg.inv(world(j)).T.ravel() for j in sk.joints]).astype(np.float32)
    views[acc_.bufferView]=ibm.tobytes(); acc_.byteOffset=None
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
    apply_rig_edits(g,blob,views)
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
