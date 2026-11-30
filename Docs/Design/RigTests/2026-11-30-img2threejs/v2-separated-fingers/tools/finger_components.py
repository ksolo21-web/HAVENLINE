import sys, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test')
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
FING=['Index','Middle','Ring','Pinky','Thumb']
def finger_membership(m, jw, side, s_min=0.3):
    """Return {finger: vertex ids} using connected pieces of the distal glove surface (welded by position)."""
    key=np.round(m.P/1e-6).astype(np.int64); _,weld=np.unique(key,axis=0,return_inverse=True); weld=weld.ravel()
    near=np.where(np.linalg.norm(m.P-jw[side+'Hand'],axis=1)<0.25)[0]
    def segd(X,a,b):
        d=b-a; t=np.clip(((X-a)@d)/(d@d),0,1); return np.linalg.norm(X-(a+t[:,None]*d),axis=1)
    X=m.P[near]
    Dm=np.stack([np.min(np.stack([segd(X,jw[f'{side}Hand{g}{k}'],jw[f'{side}Hand{g}{k+1}']) for k in (1,2,3)]),0) for g in FING],1)
    lab=Dm.argmin(1)
    s=np.array([((X[i]-jw[f'{side}Hand{FING[l]}1'])@(jw[f'{side}Hand{FING[l]}2']-jw[f'{side}Hand{FING[l]}1']))/np.sum((jw[f'{side}Hand{FING[l]}2']-jw[f'{side}Hand{FING[l]}1'])**2) for i,l in enumerate(lab)])
    distal=np.zeros(len(m.P),bool); distal[near[(s>s_min)&(lab<4)&(Dm.min(1)<0.03)]]=True
    labv=np.full(len(m.P),-1); labv[near]=lab
    fm=np.where(distal[m.F].all(1))[0]; Fw=weld[m.F[fm]]
    e=np.vstack([Fw[:,[0,1]],Fw[:,[1,2]],Fw[:,[2,0]]]); n=weld.max()+1
    A=coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n))
    nc,comp=connected_components(A,directed=False)
    used=np.unique(Fw); cw=comp[used]; sizes={c:int((cw==c).sum()) for c in np.unique(cw)}
    big=[c for c,sz in sorted(sizes.items(),key=lambda x:-x[1]) if sz>=30]
    out={}; info=[]
    for c in big:
        wv=used[cw==c]; verts=np.where(np.isin(weld,wv)&distal)[0]
        votes=np.bincount(labv[verts][labv[verts]>=0],minlength=5); f=FING[int(votes.argmax())]
        info.append((f,len(verts),votes.tolist()))
        out.setdefault(f,[]).append(verts)
    return {f:np.concatenate(v) for f,v in out.items()}, info
