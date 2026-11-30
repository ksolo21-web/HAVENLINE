import sys,json,numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
m=load(sys.argv[1]); poses=json.load(open('/workspace/c1-rig-test/handfix-loom/work/poses.json'))
keep=np.load('/workspace/c1-rig-test/handfix-loom/work/compact_keep.npy'); n0=int(keep.sum())
E=edges(m.F)
for pn,side in [('fist','Right'),('alternate','Left'),('fist','Left')]:
    X=skin(m,poses[pn]); hm=hand_mask(m,side,0)
    em=hm[E[:,0]]&hm[E[:,1]]
    L0=np.linalg.norm(m.P[E[:,0]]-m.P[E[:,1]],axis=1); L=np.linalg.norm(X[E[:,0]]-X[E[:,1]],axis=1)
    r=np.where(em&(L0>2e-4),L/np.maximum(L0,1e-9),0); o=np.argsort(-r)[:12]
    print('==',pn,side, 'n edges>3:',int((r>3).sum()), 'of which wall-touching', int(((r>3)&((E[:,0]>=n0)|(E[:,1]>=n0))).sum()))
    for i in o:
        a,b=E[i]; print(f' r={r[i]:.2f} L0={L0[i]*1000:.2f}mm ', a>=n0, b>=n0, m.nm[m.dom[a]], m.nm[m.dom[b]], np.round(m.P[a],4))
