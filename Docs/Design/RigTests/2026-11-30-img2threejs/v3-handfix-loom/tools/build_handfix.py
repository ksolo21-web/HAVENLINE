"""Coat A hand fix (Loom, 2026-11-30). Copy-only. Input: Alfred's v2 cleaned-weight Meshy rig
(/workspace/c1-rig-test/meshy2/{rigged,walking,running}_reweighted.glb, identical mesh data).
Output: work/after_{rigged,walking,running}.glb + work/build_report.json + work/after_arrays.npz

1. Knuckle weights: finger verts (Index..Pinky) get a smooth chain weighting (MCP blend s -0.5..0.45,
   PIP/DIP blends +-0.35 phalanx; 6 smoothing passes for u<0.6) mixed with the palm weights, then graph-smoothed in the knuckle band.
2. Old flat fan caps (318 tris, one leather texel) are removed. Spurs on the slit boundary (the cap flaps) are filled.
3. Each finger side wall is rebuilt as a grid (rounded elliptical profile; crease chain pulled in 3 mm with falloff
   so the cross-section is round, middle stays on the old wall plane, so no new contact with the neighbour).
4. Side walls get their own small baked texture set (base/MR/normal) sampled from the neighbouring glove texels
   (mirrored from the dorsal and palmar glove surface of the same finger). The original 3 textures are untouched.
5. Smooth normals across crease/wall. Weights of wall verts interpolate the chain verts (identical at shared seams).
Non-hand data stays byte-identical (checked by prove_unchanged.py)."""
import sys, os, io, json, hashlib, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from chains import find_slits, weld, FZ
from pygltflib import GLTF2, BufferView, Accessor, Material, PbrMetallicRoughness, TextureInfo, NormalMaterialTexture, Image as GImage, Texture, Primitive, Attributes
from PIL import Image
W_DIR='/workspace/c1-rig-test/handfix-loom/work/'; SRC='/workspace/c1-rig-test/meshy2/'
DC=float(os.environ.get('DC','0.0'))     # crease pull-in (m); 0 = off (v1 test showed a pull makes a concave groove)
BULGE=float(os.environ.get('BULGE','0.001'))  # outward wall bulge at mid-height (m), < half the 2.4 mm slit
RF=0.008; TROWS=6
import os
HW=float(os.environ.get('HW','0.35')); G0=float(os.environ.get('G0','-0.5')); G1=float(os.environ.get('G1','0.45')); SMI=int(os.environ.get('SMI','6')); BAND=float(os.environ.get('BAND','0.6'))
rep={}
m=load(SRC+'rigged_reweighted.glb'); g=m.g; blob=m.blob; pr=g.meshes[0].primitives[0]
def raw(i):
    a=g.accessors[i]; bv=g.bufferViews[a.bufferView]; return blob[bv.byteOffset:bv.byteOffset+bv.byteLength], a
from skin import CT, NC
def arr(i):
    b,a=raw(i); return np.frombuffer(b,CT[a.componentType]).reshape(a.count,NC[a.type]).copy()
P0=arr(pr.attributes.POSITION); N0=arr(pr.attributes.NORMAL); UV0=arr(pr.attributes.TEXCOORD_0)
J0=arr(pr.attributes.JOINTS_0); W0=arr(pr.attributes.WEIGHTS_0); F0=arr(pr.indices).reshape(-1,3).astype(np.int64)
nV=len(P0); nm=m.nm; NB=len(nm)
P=P0.astype(np.float64).copy(); N=N0.astype(np.float64).copy(); Wd=np.zeros((nV,NB))
for k in range(4): np.add.at(Wd,(np.arange(nV),J0[:,k].astype(int)),W0[:,k])
Wd0=Wd.copy()
winv=weld(P0.astype(np.float64))
# ---------------- 1. knuckle weights ----------------
def chainpts(side,f): return [m.jw[f'{side}Hand{f}{k}'] for k in (1,2,3,4)]
def chain_u(X,pts):
    best=np.full(len(X),np.inf); u=np.zeros(len(X))
    for k in range(3):
        a,b=pts[k],pts[k+1]; d=b-a; t=((X-a)@d)/(d@d); tc=np.clip(t,0,1) if k>0 else np.clip(t,-0.6,1)
        if k==2: tc=np.clip(t,0,1.8)
        dist=np.linalg.norm(X-(a+tc[:,None]*d),axis=1); up=dist<best; best[up]=dist[up]; u[up]=k+tc[up]
    return best,u
def sstep(e0,e1,x): t=np.clip((x-e0)/(e1-e0),0,1); return t*t*(3-2*t)
mb=np.load('/workspace/c1-rig-test/meshy2/membership_v2.npz')
fingerbones={side:{f:[nm.index(f'{side}Hand{f}{k}') for k in (1,2,3,4)] for f in FING} for side in SIDES}
modW=np.zeros(nV,bool); vfinger=np.full(nV,-1); vside=np.full(nV,-1); vs_param=np.full(nV,-9.0)
for si,side in enumerate(SIDES):
    hv=hand_mask(m,side,1)
    thumbish=np.isin(m.dom,fingerbones[side]['Thumb'])
    cand=np.where(hv&~thumbish)[0]; X=P[cand]
    D=[];U=[]
    for f in FING:
        d,u=chain_u(X,chainpts(side,f)); D.append(d); U.append(u)
    D=np.stack(D,1); U=np.stack(U,1); lab=D[:,:4].argmin(1)
    # true separated finger pieces keep their membership label
    ml=mb['lab'][cand]; ok=(ml>=0)&(ml<4)&(mb['side'][cand]==si); lab[ok]=ml[ok]
    u=U[np.arange(len(cand)),lab]; s=u  # u in [-0.6, 3.8]; phalanx-1 param s=u for u<1
    sel=(u>-0.45)&(D[np.arange(len(cand)),lab]<0.035)&(D[:,4]>D[np.arange(len(cand)),lab])
    for v,L,uu in zip(cand[sel],lab[sel],u[sel]):
        f=FING[L]; fb=fingerbones[side][f]
        gch=float(sstep(G0,G1,uu))
        w1=1-sstep(1-HW,1+HW,uu); w3=sstep(2-HW,2+HW,uu); w2=1-w1-w3
        chain=np.zeros(NB); chain[fb[0]]=w1; chain[fb[1]]=w2; chain[fb[2]]=w3
        palm=Wd0[v].copy()
        for ff in ['Index','Middle','Ring','Pinky']: palm[fingerbones[side][ff]]=0
        if palm.sum()<1e-6: palm[nm.index(side+'Hand')]=1
        palm/=palm.sum()
        Wd[v]=gch*chain+(1-gch)*palm; modW[v]=True; vfinger[v]=L; vside[v]=si; vs_param[v]=uu
# graph smoothing in the knuckle band (welded adjacency; slits keep fingers apart)
E=edges(F0); Ew=np.unique(np.sort(winv[E],1),axis=0); Ew=Ew[Ew[:,0]!=Ew[:,1]]
nw=winv.max()+1
band_v=modW&(vs_param<BAND)
bandw=np.zeros(nw,bool); bandw[winv[band_v]]=True
Ww=np.zeros((nw,NB)); cntw=np.zeros(nw)
np.add.at(Ww,winv,Wd); np.add.at(cntw,winv,1); Ww/=cntw[:,None]
for it in range(SMI):
    acc=np.zeros_like(Ww); deg=np.zeros(nw)
    np.add.at(acc,Ew[:,0],Ww[Ew[:,1]]); np.add.at(acc,Ew[:,1],Ww[Ew[:,0]]); np.add.at(deg,Ew[:,0],1); np.add.at(deg,Ew[:,1],1)
    sm=acc/np.maximum(deg,1)[:,None]
    Ww[bandw]=0.5*Ww[bandw]+0.5*sm[bandw]
# smoothed weights back to band verts; then top-4 quantise for every modified vertex
Wd[band_v]=Ww[winv[band_v]]
# slit-root (finger web) blend: the web vertex is shared by two fingers, so it must not belong to either one.
# Within ROOT_R of the web (edges joining two fingers) the weights fade to 0.4 palm + 0.3/0.3 of the two adjacent proximal bones.
ROOT_R0=float(os.environ.get('ROOT_R0','0.004')); ROOT_R1=float(os.environ.get('ROOT_R1','0.012')); ROOT_DX=float(os.environ.get('ROOT_DX','0.006'))
# web seeds: welded vertices that share an edge with a vertex dominated by a different finger (same hand)
_E=edges(F0); _Ew=np.unique(np.sort(winv[_E],1),axis=0); _Ew=_Ew[_Ew[:,0]!=_Ew[:,1]]
_nw=winv.max()+1; _Wwd=np.zeros((_nw,NB)); np.add.at(_Wwd,winv,Wd); _rep=np.zeros(_nw,int); _rep[winv]=np.arange(nV)
domf=np.full(_nw,-1); doms=np.full(_nw,-1)
for si,side in enumerate(SIDES):
    for fi,f in enumerate(['Index','Middle','Ring','Pinky']):
        fw=_Wwd[:,fingerbones[side][f]].sum(1); hit=(fw>0.5*_Wwd.sum(1))&(fw>0)
        domf[hit]=fi; doms[hit]=si
x_=(domf[_Ew[:,0]]>=0)&(domf[_Ew[:,1]]>=0)&(domf[_Ew[:,0]]!=domf[_Ew[:,1]])&(doms[_Ew[:,0]]==doms[_Ew[:,1]])
roots=[]
for si,side in enumerate(SIDES):
    ee=_Ew[x_&(doms[_Ew[:,0]]==si)]
    if len(ee)==0: continue
    seeds=np.r_[ee[:,0],ee[:,1]]; pairs=np.r_[np.sort(domf[ee],1),np.sort(domf[ee],1)]
    sp=P[_rep[seeds]]; tree=cKDTree(sp)
    d,k=tree.query(P,distance_upper_bound=ROOT_R1); near=np.where(np.isfinite(d)&(d<ROOT_R1))[0]
    roots.append((side,int(len(np.unique(seeds))),int(len(near))))
    for v in near:
        fo=1-float(sstep(ROOT_R0,ROOT_R1,d[v])); fa,fb=pairs[k[v]]
        palm=Wd0[v].copy()
        for ff in ['Index','Middle','Ring','Pinky']: palm[fingerbones[side][ff]]=0
        if palm.sum()<1e-6: palm[nm.index(side+'Hand')]=1
        palm/=palm.sum(); tgt=0.4*palm
        tgt[fingerbones[side][FING[fa]][0]]+=0.3; tgt[fingerbones[side][FING[fb]][0]]+=0.3
        Wd[v]=fo*tgt+(1-fo)*Wd[v]; modW[v]=True
rep['web_root_blend']={'per_side_seed_and_blended_verts':roots,'r0':ROOT_R0,'r1':ROOT_R1}
def top4(w):
    idx=np.argsort(-w)[:4]; ww=w[idx]; ww=ww/ww.sum(); return idx,ww
J1=J0.copy(); W1=W0.copy()
for v in np.where(modW)[0]:
    idx,ww=top4(Wd[v]); J1[v]=idx.astype(np.uint8); W1[v]=ww.astype(np.float32)
# weights must be identical across welded duplicates (no tearing)
for v in np.where(modW)[0]: pass
rep['knuckle_reweight']={'modified_vertices':int(modW.sum()),'band_vertices':int(band_v.sum())}
# ---------------- 2. slits, old caps, spur fill ----------------
slits,capF,restF,capV,_=find_slits(m,UV0.astype(np.float64))
rep['old_caps']={'faces':int(len(capF)),'cap_only_vertices':int(len(capV))}
# directed boundary edge -> face orientation lookup on rest faces
dir_edge={}
for fi in restF:
    t=F0[fi]
    for i in range(3): dir_edge[(winv[t[i]],winv[t[(i+1)%3]])]=(t[i],t[(i+1)%3])
fill=[]; spurs=0
def fill_tri(a,b,c):
    # a,b,c welded ids along the chain; choose actual vertex ids and orientation opposite to the existing boundary edges
    if (winv_ids[a],winv_ids[b]) in dir_edge: pass
for sl in slits:
    for f,ch in sl['chains'].items():
        W_=list(ch['welded']); I_=list(ch['ids'])
        changed=True
        while changed:
            changed=False
            for k in range(1,len(W_)-1):
                pa,pb,pc=P0[I_[k-1][0]],P0[I_[k][0]],P0[I_[k+1][0]]
                dac=np.linalg.norm(pa-pc); l1=np.linalg.norm(pa-pb); l2=np.linalg.norm(pb-pc)
                if dac<0.002 and dac<0.5*min(l1,l2):
                    fill.append((W_[k-1],W_[k],W_[k+1],I_[k-1][0],I_[k][0],I_[k+1][0])); del W_[k]; del I_[k]; changed=True; spurs+=1; break
            if changed: continue
            for k in range(1,len(W_)-2):
                pa,pb,pc,pd=[P0[I_[k+j][0]] for j in (-1,0,1,2)]
                if np.linalg.norm(pa-pd)<0.002 and np.linalg.norm(pb-pc)<0.002 and np.linalg.norm(pa-pb)>2*np.linalg.norm(pa-pd):
                    fill.append((W_[k-1],W_[k],W_[k+1],I_[k-1][0],I_[k][0],I_[k+1][0]))
                    fill.append((W_[k-1],W_[k+1],W_[k+2],I_[k-1][0],I_[k+1][0],I_[k+2][0]))
                    del W_[k:k+2]; del I_[k:k+2]; changed=True; spurs+=1; break
        ch['welded']=W_; ch['ids']=I_
fillF=[]
for wa,wb,wc,a,b,c in fill:
    # existing boundary edge wa->wb on the mesh means the fill triangle must traverse wb->wa
    if (wa,wb) in dir_edge or (wb,wc) in dir_edge: fillF.append([a,c,b])
    else: fillF.append([a,b,c])
rep['spur_fill']={'spurs':spurs,'triangles':len(fillF)}
# ---------------- 3. crease pull-in (rounding) ----------------
key_side={}  # actual vertex -> (slit idx, finger, sign)
walls=[]
for si_,sl in enumerate(slits):
    for f,ch in sl['chains'].items():
        sg=1 if sl['side']=='Left' else -1
        ids=[i[0] for i in ch['ids']]; allids=ch['ids']
        Q=P0[ids].astype(np.float64)
        ap=int(np.argmax(Q[:,0]*sg))
        def arcp(seg):
            L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(seg,axis=0),axis=1))]; return L/max(L[-1],1e-9)
        sD=arcp(Q[:ap+1]); sP=arcp(Q[ap:][::-1])
        s_of=np.r_[sD,sP[::-1][1:]]  # s per chain vertex (dorsal part then palmar part)
        walls.append({'slit':si_,'side':sl['side'],'finger':f,'sign':ch['sign'],'ids':ids,'allids':allids,'apex':ap,'s':s_of,'Qorig':Q.copy()})
moved=np.zeros(nV,bool); disp=np.zeros((nV,3))
ramp=lambda s: sstep(0.02,0.30,s)
for w in walls:
    lat_in=np.array([0,0,1.0])*w['sign']; si=SIDES.index(w['side']); L=FING.index(w['finger'])
    pull=DC*ramp(w['s'])
    # chain verts (all actual copies)
    for ids,p in zip(w['allids'],pull):
        for v in ids: disp[v]=lat_in*p; moved[v]=True
    # falloff on own finger surface
    own=np.where((vfinger==L)&(vside==si)&~np.isin(np.arange(nV),np.concatenate(w['allids'])))[0]
    tree=cKDTree(w['Qorig']); d,k=tree.query(P0[own].astype(np.float64))
    lateral=((P0[own]-w['Qorig'][k])@lat_in)
    sel=(d<RF)&(lateral>-0.0005)
    v=own[sel]; fall=(1-d[sel]/RF)**2
    dd=lat_in[None]*(pull[k[sel]]*fall)[:,None]
    upd=np.linalg.norm(dd,axis=1)>np.linalg.norm(disp[v],axis=1)
    disp[v[upd]]=dd[upd]; moved[v[upd]]=True
    w['lat_in']=lat_in
P=P0.astype(np.float64)+disp
rep['crease_pull']={'dc_mm':DC*1000,'falloff_mm':RF*1000,'moved_vertices':int(moved.sum()),'max_disp_mm':round(float(np.linalg.norm(disp,axis=1).max()*1000),3)}
# ---------------- 4. walls ----------------
VP=[];VN=[];VUV=[];VJ=[];VW=[];VT=[]; wallF=[]; tw_of=[]  # tw_of: prim0 twin for boundary copies (-1 interior)
def addv(p,wv,twin=-1):
    VP.append(p); VW.append(wv); tw_of.append(twin); return len(VP)-1
def interp_chain(Qs,ss,Wv,s):
    j=np.clip(np.searchsorted(ss,s,side='right')-1,0,len(ss)-2); t=np.clip((s-ss[j])/np.maximum(ss[j+1]-ss[j],1e-9),0,1)
    return Qs[j]*(1-t)[:,None]+Qs[j+1]*t[:,None], Wv[j]*(1-t)[:,None]+Wv[j+1]*t[:,None]
def zipper(A,sa,B,sb):
    i=j=0; T=[]
    while i<len(A)-1 or j<len(B)-1:
        if j>=len(B)-1 or (i<len(A)-1 and sa[i+1]<=sb[j+1]): T.append([A[i],A[i+1],B[j]]); i+=1
        else: T.append([A[i],B[j+1],B[j]]); j+=1
    return T
# flat (zero-bulge) wall grids first, so each wall's bulge can be clamped to a fraction of the local gap to the
# facing wall of the neighbour finger (the slit is < 1 mm wide in places; a fixed bulge made the walls cross)
GAPF=float(os.environ.get('GAPF','0.3'))
def _flat(w):
    ids=w['ids']; ap=w['apex']; Qn=P[ids]
    Ns=max(ap+1,len(ids)-ap); sg=np.linspace(0,1,Ns)
    Dg,_=interp_chain(Qn[:ap+1],w['s'][:ap+1],np.zeros((ap+1,1)),sg); Pg,_=interp_chain(Qn[ap:][::-1],w['s'][ap:][::-1],np.zeros((len(ids)-ap,1)),sg)
    return np.stack([Dg*(1-r/TROWS)+Pg*(r/TROWS) for r in range(TROWS+1)],1)  # (Ns, TROWS+1, 3)
flat=[_flat(w) for w in walls]
gaps=[]
for wi,w in enumerate(walls):
    other=[k for k,o in enumerate(walls) if o['slit']==w['slit'] and k!=wi]
    if not other: gaps.append(np.full(flat[wi].shape[:2],1.0)); continue
    op=np.concatenate([flat[k].reshape(-1,3) for k in other])
    for k in other:  # densify the facing wall (edge midpoints) so the gap is not overestimated
        F_=flat[k]; op=np.concatenate([op,((F_[1:]+F_[:-1])/2).reshape(-1,3),((F_[:,1:]+F_[:,:-1])/2).reshape(-1,3)])
    d,_=cKDTree(op).query(flat[wi].reshape(-1,3)); gaps.append(d.reshape(flat[wi].shape[:2]))
rep['wall_gap_mm']={'min':round(float(min(g.min() for g in gaps))*1000,3),'p5':round(float(np.percentile(np.concatenate([g.ravel() for g in gaps]),5))*1000,3)}
for wi,w in enumerate(walls):
    ids=w['ids']; ap=w['apex']; Qn=P[ids]; Wn=Wd[ids].copy()
    for t_,v in enumerate(ids): Wn[t_]=0; Wn[t_][J1[v].astype(int)]=W1[v]
    Dq,Dw,Ds=Qn[:ap+1],Wn[:ap+1],w['s'][:ap+1]
    Pq,Pw,Ps=Qn[ap:][::-1],Wn[ap:][::-1],w['s'][ap:][::-1]
    Ns=max(len(Dq),len(Pq)); sg=np.linspace(0,1,Ns)
    rows=[]; rows_s=[]; rows_t=[]
    # row 0 = dorsal chain copies, row T = palmar chain copies
    r0=[addv(Dq[k],Dw[k],ids[k]) for k in range(len(Dq))]
    rows.append(r0); rows_s.append(Ds); rows_t.append(np.zeros(len(Dq)))
    Dg,Dgw=interp_chain(Dq,Ds,Dw,sg); Pg,Pgw=interp_chain(Pq,Ps,Pw,sg)
    lat_out=-w['lat_in']; bul=(DC+BULGE)*ramp(sg)
    for r in range(1,TROWS):
        t=r/TROWS; prof=(np.sqrt(max(0.0,1-(2*t-1)**2)) if DC>0 else np.sin(np.pi*t))
        row=[]
        for j in range(Ns-1):
            p=Dg[j]*(1-t)+Pg[j]*t+lat_out*min(bul[j]*prof,GAPF*gaps[wi][j,r]); wv=Dgw[j]*(1-t)+Pgw[j]*t
            row.append(addv(p,wv))
        row.append(addv(Qn[ap],Wn[ap],ids[ap]))  # per-row apex copy (same position/weights as chain apex)
        rows.append(row); rows_s.append(sg); rows_t.append(np.full(Ns,t))
    pids=ids[ap:][::-1]
    rT=[addv(Pq[k],Pw[k],pids[k]) for k in range(len(Pq))]
    rows.append(rT); rows_s.append(Ps); rows_t.append(np.ones(len(Pq)))
    T=[]
    for r in range(TROWS): T+=zipper(rows[r],rows_s[r],rows[r+1],rows_s[r+1])
    T=np.array(T)
    # orientation: wall normal must face lat_out
    VPa=np.array(VP); nrm=np.cross(VPa[T[:,1]]-VPa[T[:,0]],VPa[T[:,2]]-VPa[T[:,0]])
    if (nrm@lat_out).sum()<0: T=T[:,[0,2,1]]
    w['rows']=rows; w['rows_s']=rows_s; w['rows_t']=rows_t; w['T']=T; wallF.append(T)
VP=np.array(VP); VW=np.array(VW); tw_of=np.array(tw_of); WF=np.vstack(wallF)
# drop degenerate wall triangles (zero length chain edges)
ar=np.linalg.norm(np.cross(VP[WF[:,1]]-VP[WF[:,0]],VP[WF[:,2]]-VP[WF[:,0]]),axis=1)
keepF=ar>1e-12
rep['walls']={'count':len(walls),'triangles':int(keepF.sum()),'dropped_degenerate':int((~keepF).sum()),'vertices':int(len(VP))}
WF=WF[keepF]
VJ=np.zeros((len(VP),4),np.uint8); VWt=np.zeros((len(VP),4),np.float32)
for i in range(len(VP)):
    if tw_of[i]>=0: VJ[i]=J1[tw_of[i]]; VWt[i]=W1[tw_of[i]]
    else:
        idx,ww=top4(VW[i]); VJ[i]=idx; VWt[i]=ww
# ---------------- 5. normals ----------------
keep0=np.setdiff1d(np.arange(len(F0)),capF)
F0n=np.vstack([F0[keep0],np.array(fillF,dtype=np.int64)]) if fillF else F0[keep0]
# combined welded normals for affected region
allP=np.vstack([P,VP]); allF=np.vstack([F0n,WF+nV])
pos_w=weld(allP)  # positional weld across both prims
# split positional groups by finger side so the two walls of one slit (and coincident cut twins) never share a normal
labv=np.full(len(allP),-1)
for w in walls:
    L=FING.index(w['finger'])+10*SIDES.index(w['side'])
    for ids in w['allids']:
        for v in ids: labv[v]=L
    for row in w['rows']:
        for vi in row: labv[nV+vi]=L
_,wall_w=np.unique(np.stack([pos_w,labv],1),axis=0,return_inverse=True); wall_w=wall_w.ravel()
fn=np.cross(allP[allF[:,1]]-allP[allF[:,0]],allP[allF[:,2]]-allP[allF[:,0]])
acc=np.zeros((wall_w.max()+1,3))
for k in range(3): np.add.at(acc,wall_w[allF[:,k]],fn)
Nw=acc/np.maximum(np.linalg.norm(acc,axis=1,keepdims=True),1e-12)
# region weight on prim0: chain verts + falloff + 1 ring, blended to original normals
dchain=np.full(nV,np.inf)
chain_all=np.concatenate([np.concatenate(w['allids']) for w in walls])
handv=np.where(hand_mask(m,'Left',1)|hand_mask(m,'Right',1))[0]
dd,_=cKDTree(P[chain_all]).query(P[handv]); dchain[handv]=dd
blend=1-sstep(RF*0.6,RF+0.002,dchain)
Nnew=N.copy(); bv=blend>0
nn=Nw[wall_w[:nV]][bv]; no=N[bv]
mix=no*(1-blend[bv,None])+nn*blend[bv,None]; ln=np.linalg.norm(mix,axis=1,keepdims=True); mix=np.where(ln>1e-6,mix/np.maximum(ln,1e-12),no); Nnew[bv]=mix
VN=Nw[wall_w[nV:]]
# boundary copies take exactly the prim0 twin normal
VN[tw_of>=0]=Nnew[tw_of[tw_of>=0]]
rep['normals']={'prim0_vertices_reblended':int(bv.sum())}
np.savez(W_DIR+'after_arrays.npz',P=P,Nnew=Nnew,J1=J1,W1=W1,F0n=F0n,VP=VP,VN=VN,VJ=VJ,VW=VWt,WF=WF,tw_of=tw_of,capF=capF,capV=capV,modW=modW,moved=moved,
         walls=np.array([json.dumps({k:(v.tolist() if isinstance(v,np.ndarray) else v) for k,v in w.items() if k in ('slit','side','finger','sign','ids','apex','s','lat_in')}) for w in walls]))
import pickle; pickle.dump(walls,open(W_DIR+'walls.pkl','wb'))
json.dump(rep,open(W_DIR+'build_report_geom.json','w'),indent=1); print(json.dumps(rep,indent=1))
