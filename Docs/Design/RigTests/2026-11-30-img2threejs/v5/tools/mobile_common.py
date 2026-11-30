import numpy as np, json
from pygltflib import GLTF2
CT={5126:np.float32,5121:np.uint8,5123:np.uint16,5125:np.uint32}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def view(g,blob,i): bv=g.bufferViews[i]; o=bv.byteOffset or 0; return blob[o:o+bv.byteLength]
def acc(g,blob,i):
    a=g.accessors[i]; b=view(g,blob,a.bufferView); return np.frombuffer(b,CT[a.componentType],count=a.count*NC[a.type],offset=a.byteOffset or 0).reshape(a.count,NC[a.type]).copy()
def prim_arrays(g,blob,pr):
    at=pr.attributes
    return dict(P=acc(g,blob,at.POSITION),N=acc(g,blob,at.NORMAL),UV=acc(g,blob,at.TEXCOORD_0),J=acc(g,blob,at.JOINTS_0),W=acc(g,blob,at.WEIGHTS_0),F=acc(g,blob,pr.indices).reshape(-1,3).astype(np.int64))
