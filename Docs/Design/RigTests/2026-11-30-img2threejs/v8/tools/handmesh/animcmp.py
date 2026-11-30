import sys,json,hashlib
from pygltflib import GLTF2
def acc_bytes(g,blob,i):
    a=g.accessors[i]; bv=g.bufferViews[a.bufferView]; o=(bv.byteOffset or 0)+(a.byteOffset or 0)
    n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a.type]*a.count*{5126:4,5123:2,5121:1,5125:4}[a.componentType]
    return blob[o:o+n]
res={}
for c in ['walking','running','idle']:
    a=GLTF2().load(f'/home/box/havenline-private/c1-legs-2026-11-30/glb/c1_coatA_mobile_{c}_v6legs.glb'); b=GLTF2().load(f'/home/box/havenline-private/c1-handmesh-2026-11-30/glb/c1_coatA_mobile_{c}_v7legs.glb')
    ba,bb=a.binary_blob(),b.binary_blob(); ha=hashlib.sha256(); hb=hashlib.sha256()
    for A,Bn in zip(a.animations,b.animations):
        for sa,sb in zip(A.samplers,Bn.samplers):
            for k in ('input','output'): ha.update(acc_bytes(a,ba,getattr(sa,k))); hb.update(acc_bytes(b,bb,getattr(sb,k)))
        assert [(ch.sampler,ch.target.node,ch.target.path) for ch in A.channels]==[(ch.sampler,ch.target.node,ch.target.path) for ch in Bn.channels]
    nodes_same=all((x.translation,x.rotation,x.scale,x.name,x.children)==(y.translation,y.rotation,y.scale,y.name,y.children) for x,y in zip(a.nodes,b.nodes))
    ibm_same=acc_bytes(a,ba,a.skins[0].inverseBindMatrices)==acc_bytes(b,bb,b.skins[0].inverseBindMatrices)
    res[c]={'anim_sha256_v6legs':ha.hexdigest(),'anim_sha256_v7legs':hb.hexdigest(),'anim_identical':ha.digest()==hb.digest(),'nodes_identical':nodes_same,'ibm_identical':ibm_same,'channels':sum(len(x.channels) for x in a.animations)}
    print(c,res[c])
json.dump(res,open(sys.argv[1],'w'),indent=1)
