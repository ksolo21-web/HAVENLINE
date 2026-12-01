"""Loom crease fix: targeted local weight smoothing at verts of crease-type intersecting pairs for a given pose."""
import sys,numpy as np,scipy.sparse as sp; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from meshops import weldkey
from collections import Counter
class WS:
    def __init__(s,A,m):
        s.A=dict(A); P=A['P']; F=A['F']; J=A['J'].astype(int); W=A['W']/A['W'].sum(1,keepdims=True); nb=len(m.names)
        s.wk=weldkey(P); nw=s.wk.max()+1; D=np.zeros((nw,nb)); cnt=np.zeros(nw)
        for k in range(4): np.add.at(D,(s.wk,J[:,k]),W[:,k])
        np.add.at(cnt,s.wk,1); s.D=D/cnt[:,None]
        E=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); E=np.unique(np.sort(s.wk[E],1),axis=0)
        Adj=sp.coo_matrix((np.ones(2*len(E)),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(nw,nw)).tocsr()
        s.Adj=Adj; deg=np.asarray(Adj.sum(1)).ravel(); s.Lm=sp.diags(1/np.maximum(deg,1))@Adj; s.touched=np.zeros(nw,bool)
    def smooth(s,wids,lam=0.5,ring=1):
        sel=np.zeros(len(s.D),bool); sel[wids]=True
        for _ in range(ring): sel|=(s.Adj@sel.astype(float))>0
        D2=s.Lm@s.D; s.D[sel]=(1-lam)*s.D[sel]+lam*D2[sel]; s.touched|=sel
    def arrays(s):
        A=dict(s.A); J=A['J'].astype(int).copy(); W=(A['W']/A['W'].sum(1,keepdims=True)).copy()
        idx=np.where(s.touched[s.wk])[0]
        for i in idx:
            row=s.D[s.wk[i]]; top=np.argsort(-row)[:4]; ww=row[top]; ww=ww/ww.sum(); J[i]=top; W[i]=ww
        A['J']=J.astype(s.A['J'].dtype); A['W']=W; return A
def is_crease(x,y):
    fx=x.rstrip('1234'); fy=y.rstrip('1234')
    return fx==fy or (x=='' and y.endswith('1')) or (y=='' and x.endswith('1'))
def classify(h,side,new):
    L=len(side)+4; dn=h.dn; F=h.m.F; cre=[];non=[]
    for a,b in new:
        x=Counter(dn[F[a]]).most_common(1)[0][0][L:]; y=Counter(dn[F[b]]).most_common(1)[0][0][L:]
        (cre if is_crease(x,y) else non).append((a,b,x,y))
    return cre,non
