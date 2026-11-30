"""Copy skin weights from a re-weighted hero onto an existing crowd LOD (crowd verts are exact hero verts, so geometry, UVs
and atlas stay byte-identical). usage: crowd_reweight.py <crowd arrays> <old hero arrays> <new hero arrays> <out arrays>"""
import sys,numpy as np
from scipy.spatial import cKDTree
C=dict(np.load(sys.argv[1])); H0=np.load(sys.argv[2]); H1=np.load(sys.argv[3])
assert np.array_equal(H0['P'],H1['P'])
d,i=cKDTree(np.c_[H1['P'],H1['N']*1e-3]).query(np.c_[C['P'],C['N']*1e-3])
assert d.max()<1e-6, d.max()
assert np.allclose(C['W'],H0['W'][i],atol=1e-6)   # crowd weights were the old hero weights
C['J']=H1['J'][i]; C['W']=H1['W'][i]; np.savez(sys.argv[4],**C)
print('verts',len(i),'max match dist',float(d.max()),'verts with changed weights',int((np.abs(C['W']-H0['W'][i]).max(1)>1e-6).sum()))
