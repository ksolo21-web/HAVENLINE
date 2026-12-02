"""Crease smoothing for the contact-limited fist (Loom v5b): Laplacian smoothing of skin weights on welded positions over
every finger joint crease (vertices weighted to both bones of a joint: Hand-F1, F1-F2, F2-F3, all five digits, both
hands), so a flexed joint bends over several edge rings instead of folding. Top-4 kept, renormalised; seams stay closed.
usage: joint_smooth.py <in arrays> <skeleton glb> <out arrays>  env K (6) A (0.5) MINW (0.02) JOINTS (default all)"""
import sys,os,json,numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
A=dict(np.load(sys.argv[1])); m=load(sys.argv[2]); nm=list(m.nm); K=int(os.environ.get('K',6)); a=float(os.environ.get('A',0.5)); MW=float(os.environ.get('MINW',0.02))
JS=os.environ.get('JOINTS','H1,12,23'); FD=os.environ.get('DIGITS','Index,Middle,Ring,Pinky,Thumb').split(',')
P,F,J,W=A['P'],A['F'],A['J'].astype(int),A['W'].astype(np.float64); V=len(P); NB=len(nm)
_,pinv=np.unique(np.round(P/1e-7).astype(np.int64),axis=0,return_inverse=True); pinv=pinv.ravel(); U=pinv.max()+1
D=np.zeros((V,NB)); np.add.at(D,(np.repeat(np.arange(V),4),J.ravel()),W.ravel())
Du=np.zeros((U,NB)); np.add.at(Du,pinv,D); Du/=np.bincount(pinv,minlength=U)[:,None]
E=np.unique(np.sort(pinv[np.r_[F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]],1),axis=0); E=E[E[:,0]!=E[:,1]]; deg=np.bincount(E.ravel(),minlength=U)
R=np.zeros(U,bool); rep={}
for s in ('Left','Right'):
    for f in FD:
        ch=[nm.index(f'{s}Hand')]+[nm.index(f'{s}Hand{f}{k}') for k in (1,2,3)]
        for js,(i,j) in zip(['H1','12','23'],[(0,1),(1,2),(2,3)]):
            if js in JS.split(','):
                r=(Du[:,ch[i]]>MW)&(Du[:,ch[j]]>MW); R|=r; rep[f'{s}{f}{js}']=int(r.sum())
    if 'W' in JS.split(','):
        for f1,f2 in [('Index','Middle'),('Middle','Ring'),('Ring','Pinky'),('Thumb','Index')]:
            for k in (1,2):
                r=(Du[:,nm.index(f'{s}Hand{f1}{k}')]>MW)&(Du[:,nm.index(f'{s}Hand{f2}{k}')]>MW); R|=r; rep[f'{s}{f1}{f2}{k}web']=int(r.sum())
idx=np.where(R)[0]
for it in range(K):
    S=np.zeros((U,NB)); np.add.at(S,E[:,0],Du[E[:,1]]); np.add.at(S,E[:,1],Du[E[:,0]])
    Du[idx]=(1-a)*Du[idx]+a*(S[idx]/np.maximum(deg[idx],1)[:,None])
D=Du[pinv]; o=np.argsort(-D,1)[:,:4]; w=np.take_along_axis(D,o,1); w/=w.sum(1,keepdims=True)
A['J']=o.astype(np.uint8); A['W']=w.astype(np.float32); np.savez(sys.argv[3],**A); print(json.dumps({'crease_verts':int(len(idx)),'K':K,'A':a}))
