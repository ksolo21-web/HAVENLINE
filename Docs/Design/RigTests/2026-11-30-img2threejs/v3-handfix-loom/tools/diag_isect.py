import sys,json,numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from chains import weld
m=load(sys.argv[1]); pose=sys.argv[2] if len(sys.argv)>2 else 'rest'
poses=json.load(open('/workspace/c1-rig-test/handfix-loom/work/poses.json'))
keep=np.load('/workspace/c1-rig-test/handfix-loom/work/compact_keep.npy'); n0=int(keep.sum())
nF0=len(m.F)-sum(1 for _ in [0])  # placeholder
winv=weld(m.P,5e-6); X=skin(m,poses[pose])
for s in SIDES:
    hm=hand_mask(m,s,0); faces=np.where(hm[m.F].all(1))[0]
    n,pp=tri_tri_intersections(X,m.F,winv,faces)
    w=(m.F[pp]>=n0).any(2)  # per face in pair: is wall face
    print(s,n,'pairs wall-wall',int((w[:,0]&w[:,1]).sum()),'wall-prim0',int((w[:,0]^w[:,1]).sum()),'prim0-prim0',int((~w[:,0]&~w[:,1]).sum()))
    for a,b in pp[:8]:
        print('  ',np.round(X[m.F[a]].mean(0),4), m.nm[m.dom[m.F[a][0]]], m.nm[m.dom[m.F[b][0]]], (m.F[a]>=n0).any(),(m.F[b]>=n0).any(), np.round(np.linalg.norm(X[m.F[a]].mean(0)-X[m.F[b]].mean(0))*1000,2))
