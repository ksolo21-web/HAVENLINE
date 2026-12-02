"""Loom UV relax for hand islands: redistribute texel area toward faces that stretch in the fist (gradient-domain solve,
island boundaries pinned so the atlas layout/outline is unchanged)."""
import numpy as np, scipy.sparse as sp
from scipy.sparse.linalg import spsolve
from scipy.sparse.csgraph import connected_components
def sig(X,UV,F):
    T=X[F]; U=UV[F]; d1=T[:,1]-T[:,0]; d2=T[:,2]-T[:,0]; u1=U[:,1]-U[:,0]; u2=U[:,2]-U[:,0]
    det=u1[:,0]*u2[:,1]-u1[:,1]*u2[:,0]; ok=np.abs(det)>1e-12
    Ju=(d1*u2[:,1:2]-d2*u1[:,1:2])/np.where(ok,det,1)[:,None]; Jv=(d2*u1[:,0:1]-d1*u2[:,0:1])/np.where(ok,det,1)[:,None]
    a=(Ju*Ju).sum(1); b=(Ju*Jv).sum(1); c=(Jv*Jv).sum(1); s=np.sqrt(0.5*(a+c+np.sqrt((a-c)**2+4*b*b))); s[~ok]=np.nan; return s,det
def islands(F,n):
    rows=np.repeat(np.arange(len(F)),3); G=sp.coo_matrix((np.ones(len(rows)),(rows,F.ravel())),shape=(len(F),n)).tocsr()
    return connected_components(G@G.T,directed=False)[1]
def solve(UV,F,faces,scale):
    """faces: face ids to re-param (whole islands). scale: per-face desired UV scale. returns new UV."""
    UV=UV.copy(); Fs=F[faces]; verts=np.unique(Fs)
    E=np.vstack([Fs[:,[0,1]],Fs[:,[1,2]],Fs[:,[2,0]]]); key=np.sort(E,1)
    u,c=np.unique(key,axis=0,return_counts=True); bverts=np.unique(u[c==1])
    free=np.setdiff1d(verts,bverts); idx=-np.ones(len(UV),int); idx[free]=np.arange(len(free))
    sf=np.tile(scale,3)
    a,b=E[:,0],E[:,1]; tgt=(UV[b]-UV[a])*sf[:,None]
    rows=np.arange(len(E)); 
    # equation: u_b - u_a = tgt
    Mi=[];Mj=[];Mv=[]; rhs=tgt.copy()
    for col,sg in ((b,1.0),(a,-1.0)):
        fr=idx[col]>=0; Mi+=list(rows[fr]); Mj+=list(idx[col][fr]); Mv+=[sg]*int(fr.sum())
        rhs[~fr]-=sg*UV[col[~fr]]
    M=sp.coo_matrix((Mv,(Mi,Mj)),shape=(len(E),len(free))).tocsr(); N=(M.T@M).tocsc()
    for k in range(2): UV[free,k]=spsolve(N,M.T@rhs[:,k])
    return UV
def solve_free(UV,F,faces,scale,lab,fw=None,anchor=None,UV0=None):
    """per island: free boundary, area-normalised target scales, one vertex pinned at island UV centroid afterwards."""
    UV=UV.copy(); out=UV.copy()
    for isl in np.unique(lab[faces]):
        fi=faces[lab[faces]==isl]; Fs=F[fi]; verts=np.unique(Fs); sc=scale[lab[faces]==isl]
        U=UV[Fs]; ar=np.abs((U[:,1,0]-U[:,0,0])*(U[:,2,1]-U[:,0,1])-(U[:,1,1]-U[:,0,1])*(U[:,2,0]-U[:,0,0]))/2
        norm=np.sqrt(ar.sum()/(ar*sc**2).sum()); sc=sc*norm
        idx=-np.ones(len(UV),int); idx[verts]=np.arange(len(verts)); pin=verts[0]
        E=np.vstack([Fs[:,[0,1]],Fs[:,[1,2]],Fs[:,[2,0]]]); sf=np.tile(sc,3); a,b=E[:,0],E[:,1]; tgt=(UV[b]-UV[a])*sf[:,None]
        wv=np.ones(len(E)) if fw is None else np.tile(fw[lab[faces]==isl],3)
        rows=np.arange(len(E)); M=sp.coo_matrix((np.r_[wv,-wv],(np.r_[rows,rows],np.r_[idx[b],idx[a]])),shape=(len(E),len(verts))).tocsr(); tgt=tgt*wv[:,None]
        # pin: add row for pin vertex
        if anchor is not None and (anchor[verts]>0).any():
            av=verts[anchor[verts]>0]; wa=anchor[av]
            Mp=sp.vstack([M,sp.coo_matrix((wa,(np.arange(len(av)),idx[av])),shape=(len(av),len(verts)))]).tocsr(); N=(Mp.T@Mp).tocsc()
            sol=np.zeros((len(verts),2))
            for k in range(2): sol[:,k]=spsolve(N,Mp.T@np.r_[tgt[:,k],wa*UV0[av,k]])
        else:
            Mp=sp.vstack([M,sp.coo_matrix(([1.0],([0],[idx[pin]])),shape=(1,len(verts)))]).tocsr(); N=(Mp.T@Mp).tocsc()
            sol=np.zeros((len(verts),2))
            for k in range(2): sol[:,k]=spsolve(N,Mp.T@np.r_[tgt[:,k],UV[pin,k]])
            sol+=UV[verts].mean(0)-sol.mean(0)
        out[verts]=sol
    return out

def solve_pinned(UV,F,faces,scale,fw):
    """island boundary verts fixed; interior solved with per-face weights."""
    UV=UV.copy(); Fs=F[faces]; verts=np.unique(Fs)
    E=np.vstack([Fs[:,[0,1]],Fs[:,[1,2]],Fs[:,[2,0]]]); key=np.sort(E,1)
    u,c=np.unique(key,axis=0,return_counts=True); bverts=np.unique(u[c==1])
    free=np.setdiff1d(verts,bverts); idx=-np.ones(len(UV),int); idx[free]=np.arange(len(free))
    sf=np.tile(scale,3); wv=np.tile(fw,3); a,b=E[:,0],E[:,1]; rhs=(UV[b]-UV[a])*sf[:,None]*wv[:,None]
    rows=np.arange(len(E)); Mi=[];Mj=[];Mv=[]
    for col,sg in ((b,1.0),(a,-1.0)):
        fr=idx[col]>=0; Mi+=list(rows[fr]); Mj+=list(idx[col][fr]); Mv+=list(sg*wv[fr])
        rhs[~fr]-=(sg*wv[~fr])[:,None]*UV[col[~fr]]
    M=sp.coo_matrix((Mv,(Mi,Mj)),shape=(len(E),len(free))).tocsr(); N=(M.T@M).tocsc()
    for k in range(2): UV[free,k]=spsolve(N,M.T@rhs[:,k])
    return UV
