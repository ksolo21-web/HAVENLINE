"""Fist max-stretch reduction (Warden v5 #3): Laplacian smoothing of skin weights over the thumb web only
(vertices weighted to <side>HandThumb1-3 together with <side>Hand / <side>HandIndex1), done on welded positions so
UV-seam duplicates keep identical weights (no tears). Top-4 influences kept, renormalised.
usage: thumbweb_smooth.py <in arrays> <skeleton glb> <out arrays>   env K (iterations, 6) A (step, 0.5) GROW (ring growth, 1)"""
import sys,os,json,numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
A=dict(np.load(sys.argv[1])); m=load(sys.argv[2]); nm=list(m.nm); K=int(os.environ.get('K',6)); a=float(os.environ.get('A',0.5)); G=int(os.environ.get('GROW',1))
P,F,J,W=A['P'],A['F'],A['J'].astype(int),A['W'].astype(np.float64); V=len(P); NB=len(nm)
_,pinv=np.unique(np.round(P/1e-7).astype(np.int64),axis=0,return_inverse=True); pinv=pinv.ravel(); U=pinv.max()+1
D=np.zeros((V,NB)); np.add.at(D,(np.repeat(np.arange(V),4),J.ravel()),W.ravel())
Du=np.zeros((U,NB)); cnt=np.bincount(pinv,minlength=U); np.add.at(Du,pinv,D); Du/=cnt[:,None]
E=np.unique(np.sort(pinv[np.r_[F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]],1),axis=0); E=E[E[:,0]!=E[:,1]]
deg=np.bincount(E.ravel(),minlength=U)
rep={}
for s in ('Left','Right'):
    th=[nm.index(f'{s}HandThumb{k}') for k in (1,2,3)]; hb=[nm.index(f'{s}Hand'),nm.index(f'{s}HandIndex1')]
    R=(Du[:,th].sum(1)>0.02)&(Du[:,hb].sum(1)>0.02)
    for g in range(G):
        nbr=np.zeros(U,bool); nbr[E[R[E[:,0]],1]]=True; nbr[E[R[E[:,1]],0]]=True; R|=nbr&(Du[:,th+hb].sum(1)>0.5)
    idx=np.where(R)[0]; rep[s]={'web_verts':int(len(idx))}
    for it in range(K):
        S=np.zeros((U,NB)); np.add.at(S,E[:,0],Du[E[:,1]]); np.add.at(S,E[:,1],Du[E[:,0]])
        M=S/np.maximum(deg,1)[:,None]; Du[idx]=(1-a)*Du[idx]+a*M[idx]
D=Du[pinv]; o=np.argsort(-D,1)[:,:4]; w=np.take_along_axis(D,o,1); w/=w.sum(1,keepdims=True)
A['J']=o.astype(np.uint8); A['W']=w.astype(np.float32)
np.savez(sys.argv[3],**A); print(json.dumps(rep))
