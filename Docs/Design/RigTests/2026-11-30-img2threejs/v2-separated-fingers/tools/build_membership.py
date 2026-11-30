"""Finger membership on the repaired source = connected pieces of the separated glove (bone frame used for the cut).
Saves per-repaired-vertex finger label (0..3, -1 none) and knuckle parameter s for reweighting/testing."""
import sys, numpy as np; sys.path.insert(0,'/workspace/c1-rig-test'); sys.path.insert(0,'/workspace/c1-rig-test/repair')
from skin import M; from pygltflib import GLTF2; from finger_components import finger_membership, FING
r=M('/workspace/c1-rig-test/meshy/rigged.glb'); g=GLTF2().load('/workspace/c1-rig-test/repair/coatA_fingers_separated.glb'); bl=g.binary_blob()
def acc(i,dt,n):
    a=g.accessors[i]; bv=g.bufferViews[a.bufferView]; return np.frombuffer(bl,dt,a.count*n,(bv.byteOffset or 0)).reshape(a.count,n)
pr=g.meshes[0].primitives[0]; P=acc(pr.attributes.POSITION,np.float32,3).astype(float); F=acc(pr.indices,np.uint32,1).reshape(-1,3).astype(int)
g0=GLTF2().load('/workspace/c1-rig-test/coatA_copy.glb'); b0=g0.binary_blob(); a0=g0.accessors[0]; P0=np.frombuffer(b0,np.float32,a0.count*3,g0.bufferViews[a0.bufferView].byteOffset).reshape(-1,3)
off=(r.P-P0).mean(0); c={}; inv=np.linalg.inv(r.world(r.meshnode,None,{}))
jw={n.replace('mixamorig:',''):((inv@r.world(r.J[k],None,c))[:3,3]-off) for k,n in enumerate(r.names)}
class Q: pass
q=Q(); q.P=P; q.F=F
lab=np.full(len(P),-1); side_of=np.full(len(P),-1); sval=np.full(len(P),-9.0); test=np.zeros(len(P),bool)
for si,side in enumerate(['Left','Right']):
    mem,info=finger_membership(q,jw,side,0.3); print(side,info)
    for f,v in mem.items():
        fi=FING.index(f); lab[v]=fi; side_of[v]=si
        a=jw[f'{side}Hand{f}1']; b=jw[f'{side}Hand{f}2']; d=b-a; sval[v]=((P[v]-a)@d)/(d@d)
    memt,_=finger_membership(q,jw,side,0.5)
    for f,v in memt.items(): test[v]=True
np.savez('/workspace/c1-rig-test/repair/membership.npz',lab=lab,side=side_of,s=sval,test=test,P=P)
