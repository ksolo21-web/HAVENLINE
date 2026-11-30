"""Hand rig fix v5 (Loom, free tools only: numpy/scipy, verified in Godot + Blender-free CPU skinning).
1. JOINT RELOCATION (all 4 fingers, both hands; thumb unchanged): Meshy placed PIP/DIP/tip joints at even thirds of a
   short chain (PIP 15-25 mm from the MCP, e.g. pinky ~15 mm too proximal) and up to 7 mm toward the back of the finger.
   New joints sit on the measured finger centreline (cross-section centroids of the separated finger piece) at the
   anatomical phalanx proportions 1 : 0.63 : 0.45 of the MCP->tip length (PIP 48.1 %, DIP 78.4 %, tip end 100 %).
   The MCP joint is kept. Bone rotations are unchanged; only rest translations move (walk/run translation tracks of these
   bones are constant = rest, so they are rewritten to the new rest).
2. CHAIN WEIGHTS: each separated finger piece is weighted ONLY to its own chain (Hand/F1/F2/F3) by its position along the
   new centreline, with smoothstep blends (MCP +-MCPW, PIP/DIP +-JW). Palm vertices: Hand, blending into the Finger1 of the
   two nearest fingers (lateral interpolation) over the knuckle band. Thumb vertices keep rig-B weights restricted to the
   thumb chain + Hand. -> finger isolation by construction.
usage: rigfix.py <in arrays.npz> <skeleton glb> <out arrays.npz> <out rig_edits.json>"""
import sys, os, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
H='/workspace/c1-rig-test/handfix-loom/'
A=dict(np.load(sys.argv[1])); m=load(sys.argv[2])
MCPW=float(os.environ.get('MCPW','0.012')); MCPO=float(os.environ.get('MCPO','0.0')); JW=float(os.environ.get('JW','0.006'))
PROP=np.array([1.0,0.63,0.45]); FR=np.cumsum(PROP)/PROP.sum()
mb=np.load('/workspace/c1-rig-test/meshy2/membership_v2.npz'); keep=np.load(H+'work/compact_keep.npy'); n0=int(keep.sum()); kidx=np.where(keep)[0]
src=A['src']; orig=np.where(src<n0,kidx[np.minimum(src,n0-1)],-1); ok=orig>=0
P=A['P'].astype(np.float64); J=A['J'].astype(int).copy(); Wt=A['W'].astype(np.float64).copy()
nm=m.nm; bi={n:i for i,n in enumerate(nm)}
dom=J[np.arange(len(P)),Wt.argmax(1)]
c={}
def wmat(name): return m.world(m.J[bi[name]],None,c)
edits={}; chains={}; DEEP=[]; rep={'params':{'MCPW':MCPW,'MCPO':MCPO,'JW':JW,'proportions':PROP.tolist()},'joints':{}}
def sstep(x): x=np.clip(x,0,1); return x*x*(3-2*x)
for si,side in enumerate(SIDES):
    handbones=[i for i,n in enumerate(nm) if n.startswith(side+'Hand')]
    for fi,f in enumerate(FING[:4]):
        mem=np.zeros(len(P),bool); mem[ok]=(mb['lab'][orig[ok]]==fi)&(mb['side'][orig[ok]]==si)
        V=P[mem]
        fb=[bi[f'{side}Hand{f}{k}'] for k in (1,2,3,4)]
        memw=(~ok)&np.isin(dom,fb)   # finger side-wall vertices (not in the v2 membership): own finger by dominant bone
        j1=m.jw[f'{side}Hand{f}1']; j4=m.jw[f'{side}Hand{f}4']; ax=(j4-j1)/np.linalg.norm(j4-j1)
        t=(V-j1)@ax; L=float(np.percentile(t,99.5))
        def cen(tq,w=0.006):
            s=np.abs(t-tq)<w
            return V[s].mean(0) if s.sum()>=6 else j1+ax*tq
        newp=[j1]+[cen(fr*L) for fr in FR[:2]]+[cen(L-0.006)+ax*0.006]
        # optional palmar shift of the PIP/DIP pivots (fraction PALM of the local palmar half-thickness): a pivot near the
        # palmar skin keeps the palmar crease from folding into itself when the joint flexes
        PALM=float(os.environ.get('PALM','0'))
        if PALM>0:
            xw=m.jframe[f'{side}Hand{f}1'][:,0]; xw=xw/np.linalg.norm(xw)
            for k in (1,2):
                tq=FR[k-1]*L; sl=np.abs(t-tq)<0.006
                dk=newp[k+1]-newp[k-1]; dk/=np.linalg.norm(dk); n=np.cross(xw,dk); n/=np.linalg.norm(n)
                h=float(np.percentile((V[sl]-newp[k])@n,98)) if sl.sum()>=6 else 0.0   # extent toward the palm
                newp[k]=newp[k]+PALM*max(h,0)*n
        # centreline polyline for weighting
        chains[(side,f)]=dict(mem=mem|memw,pts=np.array(newp),L=L)
        # local translations
        Mp=wmat(f'{side}Hand{f}1').copy()
        for k in (2,3,4):
            nmk=f'{side}Hand{f}{k}'; node=m.g.nodes[m.J[bi[nmk]]]
            lt=(np.linalg.inv(Mp)@np.r_[newp[k-1],1])[:3]
            rep['joints'][nmk]={'old_local':node.translation,'new_local':lt.tolist(),'old_world_mm':(m.jw[nmk]*1000).round(1).tolist(),'new_world_mm':(newp[k-1]*1000).round(1).tolist(),
                                'moved_mm':round(float(np.linalg.norm(newp[k-1]-m.jw[nmk])*1000),1)}
            edits['mixamorig:'+nmk]=lt.tolist()
            # next parent world: same rotation/scale, new translation
            Mloc=np.eye(4); Mloc[:3,:3]=(np.linalg.inv(Mp[:3,:3])@wmat(nmk)[:3,:3]) if False else np.eye(3)
            Wk=wmat(nmk).copy(); Wk[:3,3]=newp[k-1]; Mp=Wk
        rep['joints'][f'{side}Hand{f}_finger_length_mm']=round(L*1000,1)
    # ---- weights ----
    hv=np.isin(dom,handbones)
    fins=FING[:4]
    def chain_t(pts,X):
        """arc-length coordinate of X along polyline pts (t<0 before first joint), plus segment index"""
        seg=np.diff(pts,axis=0); sl=np.linalg.norm(seg,axis=1); cum=np.r_[0,np.cumsum(sl)]
        best_d=np.full(len(X),np.inf); tt=np.zeros(len(X))
        for k in range(3):
            u=seg[k]/sl[k]; s=np.clip((X-pts[k])@u,-1 if k==0 else 0,1 if k==2 else sl[k]) if False else (X-pts[k])@u
            sc=np.clip(s,-np.inf if k==0 else 0,np.inf if k==2 else sl[k]); d=np.linalg.norm(X-(pts[k]+np.outer(sc,u)),axis=1)
            b=d<best_d; best_d[b]=d[b]; tt[b]=cum[k]+sc[b]
        return tt,cum,best_d
    def finger_w(tt,cum,f):
        b=[bi[f'{side}Hand']]+[bi[f'{side}Hand{f}{k}'] for k in (1,2,3)]
        w=np.zeros((len(tt),4))
        a1=sstep((tt-(MCPO-MCPW))/(2*MCPW)); a2=sstep((tt-(cum[1]-JW))/(2*JW)); a3=sstep((tt-(cum[2]-JW))/(2*JW))
        w[:,0]=1-a1; w[:,1]=a1*(1-a2); w[:,2]=a1*a2*(1-a3); w[:,3]=a1*a2*a3
        return np.array(b),w
    newJ={}; 
    thumbb=[bi[f'{side}HandThumb{k}'] for k in (1,2,3,4)]
    memall=np.zeros(len(P),bool)
    for f in fins:
        ch=chains[(side,f)]; idx=np.where(ch['mem']&hv)[0]; memall|=ch['mem']
        tt,cum,_=chain_t(ch['pts'],P[idx]); bset,w=finger_w(tt,cum,f)
        for v,ww in zip(idx,w): newJ[v]=(bset,ww)
    # thumb: restrict rig-B weights to thumb chain + Hand
    thumbv=np.where(hv&np.isin(dom,thumbb)&~memall)[0]
    for v in thumbv:
        keepw=np.isin(J[v],thumbb+[bi[f'{side}Hand']]); w=Wt[v]*keepw
        if w.sum()>0: newJ[v]=(J[v].copy(),w/w.sum())
    # palm: Hand + Finger1 of the two nearest fingers by lateral distance, over the knuckle band
    palm=np.where(hv&~memall&~np.isin(dom,thumbb))[0]
    T=[];D=[]
    for f in fins:
        tt,cum,d=chain_t(chains[(side,f)]['pts'],P[palm]); T.append(tt); D.append(d)
    T=np.array(T); D=np.array(D)
    o=np.argsort(D,0); f1=o[0]; f2=o[1]; d1=D[f1,np.arange(len(palm))]; d2=D[f2,np.arange(len(palm))]
    lam=d2/(d1+d2+1e-9)  # weight of nearest
    deep_side=palm[T.max(0)<(MCPO-1.5*MCPW)]
    DEEP.extend(deep_side.tolist())
    for i,v in enumerate(palm):
        a1=sstep((T[f1[i],i]-(MCPO-MCPW))/(2*MCPW)); a2=sstep((T[f2[i],i]-(MCPO-MCPW))/(2*MCPW))
        wf1=lam[i]*a1; wf2=(1-lam[i])*a2; wh=1-wf1-wf2
        newJ[v]=(np.array([bi[f'{side}Hand'],bi[f'{side}Hand{fins[f1[i]]}1'],bi[f'{side}Hand{fins[f2[i]]}1'],bi[f'{side}Hand']]),np.array([wh,wf1,wf2,0.0]))
    for v,(bs,ww) in newJ.items():
        # merge duplicates, top-4
        acc_={}
        for b_,w_ in zip(bs,ww): acc_[int(b_)]=acc_.get(int(b_),0)+float(w_)
        it=sorted(acc_.items(),key=lambda x:-x[1])[:4]
        while len(it)<4: it.append((it[0][0],0.0))
        jj=np.array([x[0] for x in it]); wv=np.array([x[1] for x in it]); wv/=wv.sum()
        J[v]=jj; Wt[v]=wv
    rep[f'{side}_reweighted']={'finger_piece_verts':int(sum((chains[(side,f)]['mem']&hv).sum() for f in fins)),'thumb_verts':int(len(thumbv)),'palm_verts':int(len(palm))}
# ---- weight smoothing on the welded graph (no edges between different fingers; seam copies share a welded id) ----
NS=int(os.environ.get('NSMOOTH','150')); LAM=0.5
grp=np.full(len(P),-9)
for si,side in enumerate(SIDES):
    for fi,f in enumerate(FING[:4]): grp[chains[(side,f)]['mem']]=fi+10*si
wel=A['welded']; nwel=wel.max()+1
deep=np.zeros(len(P),bool); deep[DEEP]=True
hand_any=np.isin(dom,[i for i,n in enumerate(nm) if 'Hand' in n])
Wd=np.zeros((len(P),len(nm))); np.add.at(Wd,(np.repeat(np.arange(len(P)),4),J.ravel()),Wt.ravel())
gw=np.full(nwel,-9); gw[wel]=grp
Ww=np.zeros((nwel,len(nm))); cnt=np.zeros(nwel); np.add.at(Ww,wel,Wd); np.add.at(cnt,wel,1); Ww/=np.maximum(cnt,1)[:,None]
hw=np.zeros(nwel,bool); hw[wel[hand_any]]=True
E=edges(wel[A['F']]); E=E[E[:,0]!=E[:,1]]
cross=hw[E[:,0]]&hw[E[:,1]]&(gw[E[:,0]]>=0)&(gw[E[:,1]]>=0)&(gw[E[:,0]]!=gw[E[:,1]])
cvs=np.unique(E[cross].ravel())
pair={}
for a_,b_ in E[cross]:
    pair[a_]=(gw[a_],gw[b_]); pair[b_]=(gw[b_],gw[a_])
E=E[hw[E[:,0]]&hw[E[:,1]]]
WEB=float(os.environ.get('WEB','0.008'))
webv=np.zeros(nwel,bool)
Pw_=np.zeros((nwel,3)); Pw_[wel]=P
cv=np.unique(np.r_[E[:,0][cross[hw[E[:,0]]&hw[E[:,1]]]] if False else np.zeros(0,int)])

# only smooth the knuckle zone: palm + proximal finger segment (distal joints keep their crisp chain weights)
zone=np.zeros(nwel,bool)
prox=np.zeros(len(P),bool)
for si,side in enumerate(SIDES):
    for f in FING[:4]:
        ch=chains[(side,f)]; idx=np.where(ch['mem'])[0]
        if len(idx)==0: continue
        tt,cum,_=chain_t(ch['pts'],P[idx]) if False else (None,None,None)
        d=np.linalg.norm(P[idx]-ch['pts'][0],axis=1); prox[idx[d<np.linalg.norm(ch['pts'][1]-ch['pts'][0])*0.8]]=True
zone[wel[hand_any&(grp==-9)]]=True       # harmonic interpolation over the PALM only; finger pieces are fixed boundary
thumbmask=np.zeros(len(P),bool)
for side in SIDES: thumbmask|=np.isin(dom,[bi[f'{side}HandThumb{k}'] for k in (1,2,3,4)])&(grp==-9)
zone[wel[thumbmask]]=False
zone[wel[deep]]=False
if len(cvs):
    from scipy.spatial import cKDTree as _KT
    dd,nn=_KT(Pw_[cvs]).query(Pw_)
rep['web']={'cross_finger_edge_verts':int(len(cvs)),'web_zone_verts':int((hw&(gw>=0)&(dd<WEB)).sum()) if len(cvs) else 0}                   # palm far behind the knuckle line stays pure Hand
from scipy.sparse import coo_matrix as _coo
Adj=_coo((np.ones(2*len(E)),(np.r_[E[:,0],E[:,1]],np.r_[E[:,1],E[:,0]])),shape=(nwel,nwel)).tocsr(); deg=np.asarray(Adj.sum(1)).ravel()
upd=zone&(deg>0)
for it in range(NS):
    Ww[upd]=(1-LAM)*Ww[upd]+LAM*(Adj[upd]@Ww)/deg[upd][:,None]
# v3-style web blend on finger verts near a finger-finger junction: fade to 0.4 Hand + 0.3/0.3 of both proximal bones
W0=float(os.environ.get('WEB0','0.004'))
if len(cvs):
    sel=np.where(hw&(gw>=0)&(dd<WEB))[0]
    for v in sel:
        ga,gb=pair[cvs[nn[v]]]; sd=SIDES[ga//10]
        wweb=np.zeros(len(nm)); wweb[bi[sd+'Hand']]=0.4; WO=float(os.environ.get('WOTHER','0.3')); wweb[bi[f'{sd}Hand{FING[ga%10]}1']]+=0.6-WO; wweb[bi[f'{sd}Hand{FING[gb%10]}1']]+=WO
        al=1-np.clip((dd[v]-W0)/max(WEB-W0,1e-6),0,1); al=al*al*(3-2*al)
        Ww[v]=(1-al)*Ww[v]+al*wweb
    # relax the ring just outside the web blend so the web->pure-chain transition spans >1 edge
    NR=int(os.environ.get('WRELAX','0')); RR=int(os.environ.get('WRING','2'))
    if NR>0:
        core=np.zeros(nwel,bool); core[sel]=True
        ring=core.copy()
        for _ in range(RR): ring=ring|(Adj@ring.astype(float)>0)
        ring&=hw&(gw>=0)&~(core&(dd<W0+1e-9))
        allow=np.zeros((nwel,len(nm)),bool); ri=np.where(ring)[0]
        for v in ri:
            g=gw[v]; sd=SIDES[g//10]; allow[v,bi[sd+'Hand']]=True
            for k in (1,2,3): allow[v,bi[f'{sd}Hand{FING[g%10]}{k}']]=True
        OWN=os.environ.get('WOWN','1')=='1'
        for _ in range(NR):
            Ww[ring]=0.5*Ww[ring]+0.5*(Adj[ring]@Ww)/deg[ring][:,None]
            if OWN: Ww[ri]=Ww[ri]*allow[ri]; Ww[ri]/=np.maximum(Ww[ri].sum(1,keepdims=True),1e-9)
        rep['web']['relax_verts']=int(ring.sum())
# thumb/finger exclusivity: a vertex dominated by a finger chain carries no Thumb2-4 weight (and vice versa)
if os.environ.get('TXCL','1')=='1':
    thb=[bi[f'{sd}HandThumb{k}'] for sd in SIDES for k in (2,3,4)]
    fgb=[bi[f'{sd}Hand{f}{k}'] for sd in SIDES for f in FING[:4] for k in (1,2,3,4)]
    domw=Ww.argmax(1); fx=np.isin(domw,fgb)&hw; tx=np.isin(domw,thb)&hw
    Ww[np.ix_(fx,thb)]=0; Ww[np.ix_(tx,fgb)]=0
    Ww[fx|tx]/=np.maximum(Ww[fx|tx].sum(1,keepdims=True),1e-9)
    rep['thumb_finger_exclusive']={'finger_dom_verts':int(fx.sum()),'thumb_dom_verts':int(tx.sum())}
Wd2=Ww[wel]
ch_=np.where(hand_any)[0]
for v in ch_:
    o=np.argsort(-Wd2[v])[:4]; w=Wd2[v,o]; J[v]=o; Wt[v]=w/w.sum()
rep['smoothing']={'iterations':NS,'lambda':LAM,'edges':int(len(E))}
A['J']=J.astype(np.uint8); A['W']=Wt.astype(np.float32)
np.savez(sys.argv[3],**A); json.dump(edits,open(sys.argv[4],'w'),indent=1)
json.dump(rep,open(sys.argv[4].replace('.json','_report.json'),'w'),indent=1)
print(json.dumps({k:v['moved_mm'] for k,v in rep['joints'].items() if isinstance(v,dict)}))
print(rep['Left_reweighted'],rep['Right_reweighted'])
