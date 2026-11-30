import numpy as np
from pygltflib import GLTF2
from scipy.spatial.transform import Rotation as R
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
class M:
    def __init__(s,f):
        g=s.g=GLTF2().load(f); s.blob=g.binary_blob()
        s.sk=g.skins[0]; s.J=s.sk.joints; s.names=[g.nodes[j].name for j in s.J]
        s.ibm=s.acc(s.sk.inverseBindMatrices).reshape(-1,4,4).transpose(0,2,1)
        s.parent={}
        for i,n in enumerate(g.nodes):
            for c in (n.children or []): s.parent[c]=i
        s.meshnode=[i for i,n in enumerate(g.nodes) if n.mesh is not None and n.skin is not None][0]
        P=[];W=[];Jt=[];I=[];off=0
        for p in g.meshes[g.nodes[s.meshnode].mesh].primitives:
            v=s.acc(p.attributes.POSITION); P.append(v)
            Jt.append(s.acc(p.attributes.JOINTS_0).astype(int)); W.append(s.acc(p.attributes.WEIGHTS_0))
            I.append(s.acc(p.indices).astype(np.int64).reshape(-1,3)+off); off+=len(v)
        s.P=np.vstack(P);s.W=np.vstack(W);s.Jt=np.vstack(Jt);s.F=np.vstack(I)
        s.W=s.W/np.maximum(s.W.sum(1,keepdims=True),1e-9)
    def acc(s,i):
        a=s.g.accessors[i]; bv=s.g.bufferViews[a.bufferView]; dt=CT[a.componentType]; n=NC[a.type]
        st=bv.byteStride or np.dtype(dt).itemsize*n
        raw=np.frombuffer(s.blob,dtype=np.uint8,count=bv.byteLength,offset=(bv.byteOffset or 0)+(a.byteOffset or 0)) if False else None
        o=(bv.byteOffset or 0)+(a.byteOffset or 0)
        if st==np.dtype(dt).itemsize*n:
            arr=np.frombuffer(s.blob,dtype=dt,count=a.count*n,offset=o).reshape(a.count,n)
        else:
            arr=np.stack([np.frombuffer(s.blob,dtype=dt,count=n,offset=o+k*st) for k in range(a.count)])
        arr=arr.astype(np.float64)
        if a.normalized and dt!=np.float32: arr/=np.iinfo(dt).max
        return arr if n>1 else arr[:,0]
    def local(s,i,ov=None):
        n=s.g.nodes[i]
        if n.matrix: return np.array(n.matrix).reshape(4,4).T
        t=np.array(n.translation or [0,0,0]); r=np.array(n.rotation or [0,0,0,1]); sc=np.array(n.scale or [1,1,1])
        if ov and i in ov:
            t=ov[i].get('t',t); r=ov[i].get('r',r); sc=ov[i].get('s',sc)
        Mx=np.eye(4); Mx[:3,:3]=R.from_quat(r).as_matrix()*sc; Mx[:3,3]=t; return Mx
    def world(s,i,ov=None,cache=None):
        if cache is not None and i in cache: return cache[i]
        m=s.local(i,ov)
        if i in s.parent: m=s.world(s.parent[i],ov,cache)@m
        if cache is not None: cache[i]=m
        return m
    def pose(s,ov=None):
        c={}; mn=s.world(s.meshnode,ov,c); inv=np.linalg.inv(mn)
        JM=np.stack([inv@s.world(j,ov,c)@s.ibm[k] for k,j in enumerate(s.J)])
        Ph=np.c_[s.P,np.ones(len(s.P))]
        out=np.zeros((len(s.P),3))
        for k in range(4):
            out+=s.W[:,k:k+1]*np.einsum('nij,nj->ni',JM[s.Jt[:,k]],Ph)[:,:3]
        return out
    def anim_ov(s,ai,t):
        a=s.g.animations[ai]; ov={}
        for ch in a.channels:
            sm=a.samplers[ch.sampler]; ts=s.acc(sm.input); vs=s.acc(sm.output)
            t2=min(max(t,ts[0]),ts[-1]); k=np.searchsorted(ts,t2); k=min(max(k,1),len(ts)-1)
            f=(t2-ts[k-1])/max(ts[k]-ts[k-1],1e-9)
            v0,v1=vs[k-1],vs[k]
            if ch.target.path=='rotation':
                if np.dot(v0,v1)<0: v1=-v1
                v=(1-f)*v0+f*v1; v/=np.linalg.norm(v); key='r'
            else: v=(1-f)*v0+f*v1; key={'translation':'t','scale':'s'}[ch.target.path]
            ov.setdefault(ch.target.node,{})[key]=v
        return ov
    def duration(s,ai):
        return max(s.acc(s.g.animations[ai].samplers[c.sampler].input)[-1] for c in s.g.animations[ai].channels)
