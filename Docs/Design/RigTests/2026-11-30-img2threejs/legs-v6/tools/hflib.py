"""Shared helpers for the Coat A hand fix (Loom, 2026-11-30). CPU skinning, hand poses, hand metrics.
Pose convention (same in Godot runner): bone local rotation = rest_rotation * R(local axis, deg)."""
import sys, os, json, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from skin import M
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as R
FING=['Index','Middle','Ring','Pinky','Thumb']
SIDES=['Left','Right']
def load(path):
    m=M(path); m.nm=[n.replace('mixamorig:','') for n in m.names]
    c={}; inv=np.linalg.inv(m.world(m.meshnode,None,{}))
    m.jw={n:(inv@m.world(m.J[k],None,c))[:3,3] for k,n in enumerate(m.nm)}
    m.jframe={n:(inv@m.world(m.J[k],None,c))[:3,:3] for k,n in enumerate(m.nm)}
    m.dom=m.Jt[np.arange(len(m.P)),m.W.argmax(1)]
    return m
def pose_ov(m,pose):
    """pose: {boneName: [[axis,deg],...]} -> skin override dict"""
    ov={}
    for b,rots in pose.items():
        node=m.J[m.nm.index(b)]; q=R.from_quat(np.array(m.g.nodes[node].rotation or [0,0,0,1]))
        for ax,deg in rots: q=q*R.from_euler(ax,deg,degrees=True)
        ov[node]={'r':q.as_quat()}
    return ov
def skin(m,pose): return m.pose(pose_ov(m,pose)) if pose else m.P.copy()
def hand_mask(m,side,grow=1):
    ids=[i for i,n in enumerate(m.nm) if n.startswith(side+'Hand')]
    hv=np.isin(m.dom,ids)
    key=np.round(m.P/1e-6).astype(np.int64); _,weld=np.unique(key,axis=0,return_inverse=True); weld=weld.ravel()
    for _ in range(grow):
        f=hv[m.F].any(1); hv[m.F[f].ravel()]=True
        hw=np.zeros(weld.max()+1,bool); hw[weld[hv]]=True; hv=hw[weld]
    return hv
def welded_groups(P,tol=1e-5):
    key=np.round(P/tol).astype(np.int64); _,inv,cnts=np.unique(key,axis=0,return_inverse=True,return_counts=True)
    inv=inv.ravel(); seam=np.where(cnts[inv]>1)[0]; g=inv[seam]; o=np.argsort(g,kind='stable'); gs=g[o]; vs=seam[o]
    first=np.r_[True,gs[1:]!=gs[:-1]]; ref=vs[np.maximum.accumulate(np.where(first,np.arange(len(vs)),0))]
    return vs,ref,inv
def tear_mm(X,vs,ref): return float(np.linalg.norm(X[vs]-X[ref],axis=1).max()*1000) if len(vs) else 0.0
def edges(F):
    E=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); return np.unique(np.sort(E,1),axis=0)
def stretch_stats(P0,X,E,emask):
    L0=np.linalg.norm(P0[E[:,0]]-P0[E[:,1]],axis=1); L=np.linalg.norm(X[E[:,0]]-X[E[:,1]],axis=1)
    ok=emask&(L0>2e-4); r=L[ok]/L0[ok]
    return {'max_stretch':round(float(r.max()),3),'p99_stretch':round(float(np.percentile(r,99)),3),'edges_gt1p5':int((r>1.5).sum()),
            'min_compress':round(float(r.min()),3),'edges_lt0p5':int((r<0.5).sum())}
def tri_tri_intersections(X,F,weldinv,faces):
    """count pairs of non-adjacent triangles (within `faces`) that intersect (segment-vs-triangle, both directions)."""
    T=X[F[faces]]; C=T.mean(1); rad=np.linalg.norm(T-C[:,None],axis=2).max(1)
    tree=cKDTree(C); pairs=tree.query_pairs(2*rad.max(),output_type='ndarray')
    if len(pairs)==0: return 0,np.zeros((0,2),int)
    a,b=pairs[:,0],pairs[:,1]
    d=np.linalg.norm(C[a]-C[b],axis=1); keep=d<=rad[a]+rad[b]; a,b=a[keep],b[keep]
    Wf=weldinv[F[faces]]
    adj=np.zeros(len(a),bool)
    for i in range(3):
        for j in range(3): adj|=Wf[a,i]==Wf[b,j]
    a,b=a[~adj],b[~adj]
    def seg_hits(ta,tb):  # edges of ta vs triangle tb
        hit=np.zeros(len(ta),bool)
        v0,v1,v2=tb[:,0],tb[:,1],tb[:,2]; e1=v1-v0; e2=v2-v0
        for i in range(3):
            p=ta[:,i]; q=ta[:,(i+1)%3]; dvec=q-p
            h=np.cross(dvec,e2); det=np.einsum('ij,ij->i',e1,h); ok=np.abs(det)>1e-14
            inv=np.where(ok,1/np.where(ok,det,1),0); s=p-v0
            u=inv*np.einsum('ij,ij->i',s,h); qq=np.cross(s,e1); v=inv*np.einsum('ij,ij->i',dvec,qq); t=inv*np.einsum('ij,ij->i',e2,qq)
            eps=1e-6
            hit|=ok&(u>eps)&(v>eps)&(u+v<1-eps)&(t>eps)&(t<1-eps)
        return hit
    TA,TB=T[a],T[b]
    hit=seg_hits(TA,TB)|seg_hits(TB,TA)
    return int(hit.sum()), np.stack([faces[a[hit]],faces[b[hit]]],1)
def handle_penetration(X,verts,c0,axis,r):
    d=X[verts]-c0; along=d@axis; radial=np.linalg.norm(d-np.outer(along,axis),axis=1)
    pen=np.clip(r-radial,0,None); return float(pen.max()*1000), int((pen>5e-4).sum()), radial
def skin_subset(m,pose,idx):
    ov=pose_ov(m,pose); c={}; mn=m.world(m.meshnode,ov,c); inv=np.linalg.inv(mn)
    JM=np.stack([inv@m.world(j,ov,c)@m.ibm[k] for k,j in enumerate(m.J)])
    Ph=np.c_[m.P[idx],np.ones(len(idx))]; out=np.zeros((len(idx),3))
    for k in range(4): out+=m.W[idx,k:k+1]*np.einsum('nij,nj->ni',JM[m.Jt[idx,k]],Ph)[:,:3]
    return out
