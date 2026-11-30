"""Knee reweight (Loom, 2026-11-30). For every vertex influenced by <S>UpLeg or <S>Leg, the combined UpLeg+Leg weight
is kept and re-split by position along the rest leg axis: Leg share = smoothstep over [-H, +H] around the knee joint
(+ OFF), measured along the thigh->shin axis. All other influences are unchanged. Writes new JOINTS_0/WEIGHTS_0
accessors (appended); geometry, UVs, skeleton and animation are untouched.
usage: knee_reweight.py in.glb out.glb   env H (m, 0.045) OFF (m, 0.0; + = blend centre below the joint)"""
import sys,os,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from skin import M
from pygltflib import BufferView,Accessor
H=float(os.environ.get('H',0.045)); OFF=float(os.environ.get('OFF',0.0))
src,dst=sys.argv[1:3]; m=M(src); g=m.g
names=[n.replace('mixamorig:','') for n in m.names]
inv=np.linalg.inv(m.world(m.meshnode,None,{}))
jw={n:(inv@m.world(m.J[k],None,{}))[:3,3] for k,n in enumerate(names)}
prims=g.meshes[g.nodes[m.meshnode].mesh].primitives
blob=bytearray(m.blob)
def add(arr,ctype,typ):
    while len(blob)%4: blob.append(0)
    data=np.ascontiguousarray(arr).tobytes(); off=len(blob); blob.extend(data)
    g.bufferViews.append(BufferView(buffer=0,byteOffset=off,byteLength=len(data)))
    g.accessors.append(Accessor(bufferView=len(g.bufferViews)-1,componentType=ctype,count=len(arr),type=typ)); return len(g.accessors)-1
changed=0
for p in prims:
    P=m.acc(p.attributes.POSITION); Jt=m.acc(p.attributes.JOINTS_0).astype(int); W=m.acc(p.attributes.WEIGHTS_0); W=W/np.maximum(W.sum(1,keepdims=True),1e-9)
    jtype=g.accessors[p.attributes.JOINTS_0].componentType
    for s in ['Left','Right']:
        iu=names.index(s+'UpLeg'); il=names.index(s+'Leg'); K=jw[s+'Leg']; U=jw[s+'UpLeg']; A=jw[s+'Foot']
        th=(U-K)/np.linalg.norm(U-K); sh=(A-K)/np.linalg.norm(A-K); ax=(sh-th)/np.linalg.norm(sh-th)   # points down the leg
        mu=(Jt==iu)&(W>0); ml=(Jt==il)&(W>0); cU=(W*mu).sum(1); cL=(W*ml).sum(1); c=cU+cL
        sel=np.where(c>1e-6)[0]
        x=((P[sel]-K)@ax-OFF)/H; t=np.clip((x+1)/2,0,1); share=t*t*(3-2*t)   # 0 above (thigh), 1 below (shin)
        for v,sh_ in zip(sel,share):
            jt=list(Jt[v]); w=list(W[v]); cc=c[v]
            for k in range(4):
                if jt[k] in (iu,il): w[k]=0.0
            def put(j,val):
                if val<=0: return
                for k in range(4):
                    if jt[k]==j and w[k]==0: w[k]+=val; return
                for k in range(4):
                    if w[k]==0: jt[k]=j; w[k]=val; return
                k=int(np.argmin(w)); jt[k]=j; w[k]=val
            put(iu,cc*(1-sh_)); put(il,cc*sh_)
            # remove duplicate joint slots
            ws=np.array(w); ws/=ws.sum(); Jt[v]=jt; W[v]=ws
        changed+=len(sel)
    p.attributes.JOINTS_0=add(Jt.astype(np.uint16 if jtype==5123 else np.uint8),jtype,'VEC4')
    p.attributes.WEIGHTS_0=add(W.astype(np.float32),5126,'VEC4')
while len(blob)%4: blob.append(0)
g.buffers[0].byteLength=len(blob); g.set_binary_blob(bytes(blob)); g.save_binary(dst)
print('reweighted verts',changed,'H',H,'OFF',OFF)
