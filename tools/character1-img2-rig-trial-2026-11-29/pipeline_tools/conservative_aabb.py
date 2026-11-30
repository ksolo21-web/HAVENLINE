"""Conservative float64 BVH proposal wrapper; requires local g++ to rebuild."""
import ctypes
import hashlib
from pathlib import Path
import subprocess
import tempfile

import numpy as np

_LIB=None


def library():
    global _LIB
    if _LIB is None:
        source=Path(__file__).with_suffix('.cpp')
        digest=hashlib.sha256(source.read_bytes()).hexdigest()[:16]
        output=Path(tempfile.gettempdir())/('havenline-conservative-aabb-'+digest+'.so')
        if not output.exists():
            subprocess.run(['g++','-O3','-std=c++17','-shared','-fPIC',str(source),'-o',str(output)],check=True)
        _LIB=ctypes.CDLL(str(output))
        _LIB.aabb_pairs.argtypes=[ctypes.c_void_p,ctypes.c_int32,ctypes.c_void_p,ctypes.c_double,ctypes.POINTER(ctypes.POINTER(ctypes.c_int32))]
        _LIB.aabb_pairs.restype=ctypes.c_int64
        _LIB.aabb_free.argtypes=[ctypes.c_void_p]
    return _LIB


def proposals(vertices,faces,affected,eps=1e-8):
    triangles=vertices[faces]
    bounds=np.ascontiguousarray(np.concatenate([triangles.min(1),triangles.max(1)],axis=1),dtype=np.float64)
    mask=np.ascontiguousarray(affected,dtype=np.uint8)
    out=ctypes.POINTER(ctypes.c_int32)()
    lib=library()
    count=lib.aabb_pairs(bounds.ctypes.data,len(faces),mask.ctypes.data,eps,ctypes.byref(out))
    if count<0:raise RuntimeError('AABB pair collection failed')
    if not count:return np.empty((0,2),np.int32)
    try:
        result=np.ctypeslib.as_array(out,shape=(count*2,)).reshape(-1,2).copy()
    finally:lib.aabb_free(out)
    return result[np.lexsort((result[:,1],result[:,0]))]


def validate():
    """Compare all BVH proposals to brute force, including degenerate boxes."""
    random=np.random.default_rng(230511)
    vertices=random.normal(size=(210,3));vertices[-15:,2]=0
    faces=np.arange(210).reshape(-1,3)
    affected=random.random(len(faces))>.4
    actual=proposals(vertices,faces,affected)
    tri=vertices[faces];lo,hi=tri.min(1),tri.max(1)
    expected=[]
    for i in range(len(faces)):
        for j in range(i+1,len(faces)):
            if not(affected[i] or affected[j]):continue
            if np.all(lo[i]<=hi[j]+1e-8) and np.all(lo[j]<=hi[i]+1e-8):expected.append((i,j))
    assert np.array_equal(actual,np.array(expected).reshape(-1,2))
    return {'case':'conservative_BVH_equals_brute_force_AABB','faces':len(faces),'pairs':len(actual),'passed':True}
