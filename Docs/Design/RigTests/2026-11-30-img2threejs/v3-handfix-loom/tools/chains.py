"""Find the 6 finger slits (holes left when the old v2 fan caps are removed) and split each hole loop into its
two finger-side chains (dorsal knuckle end -> dorsal crease -> apex -> palmar crease -> palmar knuckle end)."""
import sys; sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from collections import defaultdict
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
LUV=np.array([[0.671787,0.175917],[0.964985,0.918518]])
FZ={'Index':0.0111,'Middle':-0.026,'Ring':-0.0557,'Pinky':-0.0854}
def weld(P,tol=5e-6):
    pr=cKDTree(P).query_pairs(tol,output_type='ndarray'); n=len(P)
    A=coo_matrix((np.ones(len(pr)),(pr[:,0],pr[:,1])),shape=(n,n)) if len(pr) else coo_matrix((n,n))
    return connected_components(A,directed=False)[1]
def find_slits(m,UV,F=None):
    F=m.F if F is None else F
    isc=(np.abs(UV[:,None,:]-LUV[None]).max(2)<2e-6).any(1)
    capF=np.where(isc[F].all(1))[0]; restF=np.setdiff1d(np.arange(len(F)),capF)
    capV=np.setdiff1d(np.unique(F[capF]),np.unique(F[restF]))
    winv=weld(m.P)
    cnt=defaultdict(list)
    for fi,t in zip(restF,F[restF]):
        for i in range(3):
            a,b=t[i],t[(i+1)%3]; wa,wb=winv[a],winv[b]
            if wa!=wb: cnt[(min(wa,wb),max(wa,wb))].append((fi,a,b))
    bnd={k:v[0] for k,v in cnt.items() if len(v)==1}
    adj=defaultdict(list)
    for (wa,wb) in bnd: adj[wa].append(wb); adj[wb].append(wa)
    bad=[w for w,n in adj.items() if len(n)!=2]; assert not bad, ('non-simple hole boundary',len(bad))
    seen=set(); slits=[]
    for s0 in list(adj):
        if s0 in seen: continue
        loop=[s0]; prev=None
        while True:
            nx=[x for x in adj[loop[-1]] if x!=prev]
            if nx[0]==s0: break
            prev=loop[-1]; loop.append(nx[0])
        seen.update(loop); n=len(loop)
        ed=[bnd[(min(loop[i],loop[(i+1)%n]),max(loop[i],loop[(i+1)%n]))] for i in range(n)]
        sc=[]; pos={}
        for i,(fi,a,b) in enumerate(ed):
            c=m.P[F[fi]].mean(0); mid=(m.P[a]+m.P[b])/2; sc.append((c[2]-mid[2])*1000)
            pos.setdefault(winv[a],set()).add(int(a)); pos.setdefault(winv[b],set()).add(int(b))
        sc=np.array(sc)
        best=None
        for i in range(n):
            for j in range(i+1,n):
                lab=np.full(n,-1.0); lab[i:j]=1.0; sco=(lab*sc).sum()
                if best is None or sco>best[0]: best=(sco,i,j)
        _,i,j=best
        P=np.array([m.P[next(iter(pos[w]))] for w in loop]); side='Left' if P[:,0].mean()>0 else 'Right'
        zm=P[:,2].mean(); fings=sorted(FZ,key=lambda f:abs(FZ[f]-zm))[:2]
        fplus=max(fings,key=lambda f:FZ[f]); fminus=min(fings,key=lambda f:FZ[f])
        plus=[loop[k] for k in range(i,j+1)]; minus=[loop[k%n] for k in range(j,i+n+1)]
        sl={'side':side,'z_mid':float(zm),'loop_len':n,'disagree':int(((np.where((np.arange(n)>=i)&(np.arange(n)<j),1,-1))*sc<0).sum()),'chains':{}}
        for f,ch,sg in ((fplus,plus,1),(fminus,minus,-1)):
            # orient dorsal end first
            if m.P[next(iter(pos[ch[0]]))][1]<m.P[next(iter(pos[ch[-1]]))][1]: ch=ch[::-1]
            sl['chains'][f]={'sign':sg,'welded':ch,'ids':[sorted(pos[w]) for w in ch]}
        slits.append(sl)
    return slits,capF,restF,capV,winv
if __name__=='__main__':
    m=load('/workspace/c1-rig-test/handfix-loom/work/before_rigged_reweighted.glb')
    UV=m.acc(m.g.meshes[0].primitives[0].attributes.TEXCOORD_0)
    slits,capF,restF,capV,winv=find_slits(m,UV)
    print('capF',len(capF),'cap-only verts',len(capV),'hole edges',sum(s['loop_len'] for s in slits))
    for s in slits:
        print(s['side'],round(s['z_mid'],4),'loop',s['loop_len'],'disagree',s['disagree'])
        for f,c in s['chains'].items():
            P=np.array([m.P[i[0]] for i in c['ids']]); sg=1 if s['side']=='Left' else -1
            ap=np.argmax(P[:,0]*sg); print('   ',f,len(P),'apex',ap,'start',np.round(P[0]*1000,1),'end',np.round(P[-1]*1000,1),'apex',np.round(P[ap]*1000,1))
