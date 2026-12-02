"""Loom hand-mesh ops: palm-side crease edge loops (plane cuts at finger joints) + finger chain reweight.
Arrays dict A: P,N,UV,J,W,F,src,welded,region_f (arr_v5c layout)."""
import numpy as np
FING=['Index','Middle','Ring','Pinky','Thumb']
def bind(m):
    B=np.linalg.inv(m.ibm); return B
def chain(m,B,side,f):
    ks=[m.names.index(f'{side}Hand{f}{i}') for i in (1,2,3,4)]
    Jp=np.array([B[k][:3,3] for k in ks]); xa=np.array([B[k][:3,0]/np.linalg.norm(B[k][:3,0]) for k in ks]); return ks,Jp,xa
def weldkey(P): 
    key=np.round(P/1e-6).astype(np.int64); _,w=np.unique(key,axis=0,return_inverse=True); return w.ravel()
def split_plane(A,c,n,edge_ok):
    """split every edge (i,j) with edge_ok(i,j) True that crosses plane (c,n). returns new A and number of new verts."""
    P,F=A['P'],A['F']; s=(P-c)@n
    E=np.sort(np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1); E=np.unique(E,axis=0)
    cr=(s[E[:,0]]*s[E[:,1]]<0)&(np.abs(s[E[:,0]])>1.2e-3)&(np.abs(s[E[:,1]])>1.2e-3)
    E=E[cr]; E=E[np.array([edge_ok(i,j) for i,j in E],bool)] if len(E) else E
    if len(E)==0: return A,0
    wk=weldkey(P); nv=len(P); new={}; NP=[];NN=[];NUV=[];NW=[];NJ=[];NS=[];NWd=[]
    for i,j in E:
        a,b=(i,j) if (wk[i],tuple(P[i]))<(wk[j],tuple(P[j])) else (j,i)
        t=s[a]/(s[a]-s[b]); 
        NP.append(P[a]+(P[b]-P[a])*t); nn=A['N'][a]*(1-t)+A['N'][b]*t; NN.append(nn/max(np.linalg.norm(nn),1e-12))
        NUV.append(A['UV'][a]*(1-t)+A['UV'][b]*t)
        acc={}
        for v,wt in ((a,1-t),(b,t)):
            for jj,ww in zip(A['J'][v],A['W'][v]):
                if ww>0: acc[int(jj)]=acc.get(int(jj),0)+ww*wt
        it=sorted(acc.items(),key=lambda kv:-kv[1])[:4]; jj=[k for k,_ in it]+[0]*(4-len(it)); ww=np.array([v for _,v in it]+[0]*(4-len(it))); ww/=ww.sum()
        NJ.append(jj); NW.append(ww); NS.append(A['src'][a] if t<0.5 else A['src'][b]); NWd.append(A['welded'][a] if t<0.5 else A['welded'][b])
        new[(min(i,j),max(i,j))]=nv; nv+=1
    nf=[];nr=[]
    for fi,(a,b,cc) in enumerate(F):
        tri=[a,b,cc]; mids=[new.get((min(tri[k],tri[(k+1)%3]),max(tri[k],tri[(k+1)%3]))) for k in range(3)]
        cnt=sum(x is not None for x in mids); r=A['region_f'][fi]
        if cnt==0: nf.append(tri); nr.append(r); continue
        if cnt==3:
            mab,mbc,mca=mids; nf+= [[a,mab,mca],[mab,b,mbc],[mca,mbc,cc],[mab,mbc,mca]]; nr+=[r]*4; continue
        if cnt==1:
            k=[x is not None for x in mids].index(True); v0,v1,v2=tri[k],tri[(k+1)%3],tri[(k+2)%3]; mm=mids[k]
            nf+=[[v0,mm,v2],[mm,v1,v2]]; nr+=[r]*2; continue
        # cnt==2: apex is the vertex shared by both split edges; rotate so tri=(v,p,q) with edges v-p (k) and q-v (k+2) split
        k=[x is None for x in mids].index(True)  # unsplit edge k: tri[k]-tri[k+1]; apex = tri[k+2]
        v=tri[(k+2)%3]; p=tri[k]; q=tri[(k+1)%3]  # cyclic order (p,q,v) -> (v,p,q)
        m_vp=mids[(k+2)%3]; m_qv=mids[(k+1)%3]
        nf.append([v,m_vp,m_qv]); 
        Pall=np.vstack([P,np.array(NP)])
        if np.linalg.norm(Pall[m_vp]-Pall[q])<=np.linalg.norm(Pall[p]-Pall[m_qv]): nf+=[[m_vp,p,q],[m_vp,q,m_qv]]
        else: nf+=[[m_vp,p,m_qv],[p,q,m_qv]]
        nr+=[r]*3
    B={'P':np.vstack([P,NP]),'N':np.vstack([A['N'],NN]),'UV':np.vstack([A['UV'],NUV]),'J':np.vstack([A['J'],NJ]).astype(A['J'].dtype),
       'W':np.vstack([A['W'],NW]),'F':np.array(nf,dtype=F.dtype),'src':np.r_[A['src'],NS].astype(A['src'].dtype),'welded':np.r_[A['welded'],NWd].astype(A['welded'].dtype),'region_f':np.array(nr,dtype=A['region_f'].dtype)}
    return B,len(NP)
def finger_frame(m,B,side,f):
    ks,Jp,xa=chain(m,B,side,f)
    d=[(Jp[i+1]-Jp[i])/np.linalg.norm(Jp[i+1]-Jp[i]) for i in range(3)]
    pdv=[np.cross(xa[i],d[i]) for i in range(3)]; pdv=[p/np.linalg.norm(p) for p in pdv]
    return ks,Jp,d,pdv
def add_loops(A,m,side,fingers,offsets,cone_deg,rad,joints=(0,1,2)):
    """palm-side loops: for each finger joint i (0=MCP,1=PIP,2=DIP), planes normal to the bisected bone dir at offsets (m)."""
    Bm=bind(m); names=np.array(m.names); added=0
    for f in fingers:
        ks,Jp,d,pdv=finger_frame(m,Bm,side,f)
        chainj=set(ks)|{m.names.index(f'{side}Hand')}
        for i in joints:
            n=d[i] if i==0 else (d[i-1]+d[i]); n=n/np.linalg.norm(n); pd=pdv[i]; c0=Jp[i]
            for o in offsets:
                c=c0+n*o
                def ok(a,b,A=None):
                    return True
                P=A['P']; dom=A['J'][np.arange(len(P)),A['W'].argmax(1)]
                inchain=np.isin(dom,list(chainj)); 
                r=P-c0; r=r-np.outer(r@n,n); rl=np.linalg.norm(r,axis=1); cosang=(r@pd)/np.maximum(rl,1e-9)
                good=inchain&(rl<rad)&(cosang>np.cos(np.radians(cone_deg)))
                if i==0: good&=~((dom==m.names.index(f'{side}Hand'))&(rl>rad*0.8))
                A,k=split_plane(A,c,n,lambda a,b,g=good:g[a] and g[b]); added+=k
    return A,added
def sstep(x): x=np.clip(x,0,1); return x*x*x*(x*(6*x-15)+10)
def reweight(A,m,side,fingers,prm):
    """finger-chain reweight. prm per joint i: (center_offset_m, half_width_palm_m, half_width_dorsal_m).
    Applies to verts whose dominant bone is in the finger chain (1..4); weights only on Hand + own chain."""
    Bm=bind(m); hand=m.names.index(f'{side}Hand'); A=dict(A); J=A['J'].astype(int).copy(); W=A['W'].astype(float).copy()
    dom=J[np.arange(len(J)),W.argmax(1)]; P=A['P']
    for f in fingers:
        ks,Jp,d,pdv=finger_frame(m,Bm,side,f); V=np.where(np.isin(dom,ks))[0]
        S=[]
        for i in range(3):
            n=d[i] if i==0 else (d[i-1]+d[i]); n=n/np.linalg.norm(n); c,ap,ad=prm[i]
            r=P[V]-Jp[i]; t=r@n; rr=r-np.outer(t,n); cosang=(rr@pdv[i])/np.maximum(np.linalg.norm(rr,axis=1),1e-9)
            a=ad+(ap-ad)*(1+cosang)/2; S.append(sstep((t-c)/(2*a)+0.5))
        s0=S[0]; s1=np.minimum(S[1],s0); s2=np.minimum(S[2],s1)
        WW=np.stack([1-s0,s0-s1,s1-s2,s2],1); JJ=np.tile(np.array([hand,ks[0],ks[1],ks[2]]),(len(V),1))
        J[V]=JJ; W[V]=WW
    A['J']=J.astype(A['J'].dtype); A['W']=W; return A
import scipy.sparse as sp
def smooth_weights(A,m,side,fingers,iters,lam=0.5,keep_cross=True,zone=None):
    """Laplacian-smooth skin weights (over welded topology) on verts dominated by each finger chain; top-4 renormalised."""
    A=dict(A); P=A['P']; F=A['F']; J=A['J'].astype(int); W=A['W']/A['W'].sum(1,keepdims=True); nb=len(m.names); n=len(P)
    wk=weldkey(P); nw=wk.max()+1
    D=np.zeros((nw,nb)); cnt=np.zeros(nw)
    for k in range(4): np.add.at(D,(wk,J[:,k]),W[:,k])
    np.add.at(cnt,wk,1); D/=cnt[:,None]
    E=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); E=wk[E]; E=np.unique(np.sort(E,1),axis=0)
    Adj=sp.coo_matrix((np.ones(2*len(E)),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(nw,nw)).tocsr()
    deg=np.asarray(Adj.sum(1)).ravel(); Lm=sp.diags(1/np.maximum(deg,1))@Adj
    dom=J[np.arange(n),W.argmax(1)]; sel=np.zeros(nw,bool)
    for f in fingers:
        ks=[m.names.index(f'{side}Hand{f}{i}') for i in (1,2,3,4)]; v=np.isin(dom,ks)
        if zone is not None: v&=zone
        sel[wk[v]]=True
    for _ in range(iters):
        D2=Lm@D; D[sel]=(1-lam)*D[sel]+lam*D2[sel]
    Jn=J.copy(); Wn=W.copy(); idx=np.where(sel[wk])[0]
    for i in idx:
        row=D[wk[i]]; top=np.argsort(-row)[:4]; ww=row[top]; ww=ww/ww.sum(); Jn[i]=top; Wn[i]=ww
    A['J']=Jn.astype(A['J'].dtype); A['W']=Wn; return A
def collapse_short(A,n_orig,minlen=6e-4):
    """collapse edges shorter than minlen whose both verts are new (index>=n_orig); seam copies handled via adjacency."""
    A=dict(A); F=A['F'].copy(); RF=A['region_f'].copy(); P=A['P']; wk=weldkey(P)
    while True:
        E=np.unique(np.sort(np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1),axis=0)
        L=np.linalg.norm(P[E[:,0]]-P[E[:,1]],axis=1); c=np.where((L<minlen)&(E[:,0]>=n_orig)&(E[:,1]>=n_orig))[0]
        if len(c)==0: break
        i,j=E[c[np.argmin(L[c])]]; gi,gj=wk[i],wk[j]
        # all edges between group gi and group gj copies
        pairs=[(a,b) for a,b in E if (wk[a]==gi and wk[b]==gj) or (wk[a]==gj and wk[b]==gi)]
        rep={}
        for a,b in pairs:
            if wk[a]==gj: a,b=b,a
            rep[b]=a   # j-copy -> i-copy
        kill=np.zeros(len(F),bool)
        for jc,ic in rep.items(): kill|=(F==jc).any(1)&(F==ic).any(1)
        F=F[~kill]; RF=RF[~kill]
        for jc,ic in rep.items(): F[F==jc]=ic
    # drop unreferenced verts
    used=np.unique(F); keep=np.zeros(len(P),bool); keep[used]=True; keep[:n_orig]=True; remap=-np.ones(len(P),int); remap[keep]=np.arange(keep.sum())
    for k in ['P','N','UV','J','W','src','welded']: A[k]=A[k][keep]
    A['F']=remap[F].astype(A['F'].dtype); A['region_f']=RF; return A
def strip_cross(A,m,side,fingers,thr=1.0):
    """on verts dominated by a finger chain, drop weights of OTHER fingers' bones (keep Hand + own chain + non-hand bones)."""
    A=dict(A); J=A['J'].astype(int).copy(); W=(A['W']/A['W'].sum(1,keepdims=True)).copy(); dom=J[np.arange(len(J)),W.argmax(1)]
    allf={f:[m.names.index(f'{side}Hand{f}{i}') for i in (1,2,3,4)] for f in ['Thumb','Index','Middle','Ring','Pinky']}
    for f in fingers:
        own=allf[f]; other=sum([v for k,v in allf.items() if k!=f],[])
        V=np.where(np.isin(dom,own))[0]
        for v in V:
            msk=np.isin(J[v],other); 
            if msk.any(): W[v][msk]=0; W[v]/=W[v].sum()
    A['J']=J.astype(A['J'].dtype); A['W']=W; return A
