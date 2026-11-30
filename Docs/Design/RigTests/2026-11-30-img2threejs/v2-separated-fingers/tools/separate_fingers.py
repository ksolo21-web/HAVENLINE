"""Separate webbed glove fingers on a COPY of Coat A. Reads coatA_copy.glb (never modified), writes repair/coatA_fingers_separated.glb.
Finger regions come from the first Meshy rig's finger bones (same vertex order; source = rig - offset)."""
import sys, json, struct, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test')
from pygltflib import GLTF2
from skin import M
SRC='/workspace/c1-rig-test/coatA_copy.glb'; OUT='/workspace/c1-rig-test/repair/coatA_fingers_separated.glb'
INSET=float(sys.argv[1]) if len(sys.argv)>1 else 0.0012
KNUCKLE_S=float(sys.argv[2]) if len(sys.argv)>2 else 0.0   # cut down to finger joint 1 (MCP knuckle) + this fraction of phalanx 1
g=GLTF2().load(SRC); blob=g.binary_blob()
def acc(i,dt,n):
    a=g.accessors[i]; bv=g.bufferViews[a.bufferView]
    return np.frombuffer(blob,dtype=dt,count=a.count*n,offset=(bv.byteOffset or 0)+(a.byteOffset or 0)).reshape(a.count,n).copy()
pr=g.meshes[0].primitives[0]
P=acc(pr.attributes.POSITION,np.float32,3).astype(np.float64); N=acc(pr.attributes.NORMAL,np.float32,3).astype(np.float64)
UV=acc(pr.attributes.TEXCOORD_0,np.float32,2).astype(np.float64); F=acc(pr.indices,np.uint32,1).reshape(-1,3).astype(np.int64)
r=M('/workspace/c1-rig-test/meshy/rigged.glb'); off=(r.P-P).mean(0); assert np.abs(r.P-off-P).max()<1e-4
c={}; jw={n.replace('mixamorig:',''):(r.world(r.J[k],None,c)[:3,3]) for k,n in enumerate(r.names)}
mn=r.world(r.meshnode,None,{}); inv_mn=np.linalg.inv(mn)
jw={k:(inv_mn@np.r_[v,1])[:3]-off for k,v in jw.items()}
dom=r.Jt[np.arange(len(P)),r.W.argmax(1)]; nm=[n.replace('mixamorig:','') for n in r.names]
key=np.round(P/1e-6).astype(np.int64); _,weld=np.unique(key,axis=0,return_inverse=True); weld=weld.ravel()
FING=['Index','Middle','Ring','Pinky','Thumb']
def segdist(X,a,b):
    d=b-a; t=np.clip(((X-a)@d)/(d@d),0,1); return np.linalg.norm(X-(a+t[:,None]*d),axis=1)
newP=[P];newN=[N];newUV=[UV];F2=F.copy(); report={}
nextv=len(P); cutlabel={}  # new/kept vertex -> (side,label)
for side in ['Left','Right']:
    handbones=[i for i,n in enumerate(nm) if n.startswith(side+'Hand')]
    hv=np.isin(dom,handbones)
    # grow by 2 rings over welded topology to catch blend verts
    hf=np.where(hv[F].any(1))[0]; hv[F[hf].ravel()]=True
    idx=np.where(hv)[0]; X=P[idx]
    D=np.stack([np.min(np.stack([segdist(X,jw[f'{side}Hand{f}{k}'],jw[f'{side}Hand{f}{k+1}']) for k in (1,2,3)]),0) for f in FING],1)
    lab=np.full(len(P),-1); lab[idx]=D.argmin(1)
    # distal parameter along each finger's phalanx-1 direction
    sval=np.full((len(P),5),-9.0)
    for fi,f in enumerate(FING):
        a=jw[f'{side}Hand{f}1']; b=jw[f'{side}Hand{f}2']; d=b-a
        sval[idx,fi]=((X-a)@d)/(d@d)
    # palm: vertices proximal to their finger's knuckle
    palm=np.zeros(len(P),bool); palm[idx]=sval[idx,lab[idx]]<KNUCKLE_S
    flab=np.full(len(F),-2)  # -2 other
    hfaces=np.where(hv[F].all(1))[0]
    C=P[F[hfaces]].mean(1)
    Dc=np.stack([np.min(np.stack([segdist(C,jw[f'{side}Hand{f}{k}'],jw[f'{side}Hand{f}{k+1}']) for k in (1,2,3)]),0) for f in FING],1)
    fl=Dc.argmin(1)
    sc=np.array([((C[i]-jw[f'{side}Hand{FING[l]}1'])@(jw[f'{side}Hand{FING[l]}2']-jw[f'{side}Hand{FING[l]}1']))/np.sum((jw[f'{side}Hand{FING[l]}2']-jw[f'{side}Hand{FING[l]}1'])**2) for i,l in enumerate(fl)])
    fl=np.where(sc<KNUCKLE_S,-1,fl)    # -1 palm
    flab[hfaces]=fl
    # vertex -> set of face labels (per welded vertex, so UV-seam copies agree)
    from collections import defaultdict
    wl=defaultdict(set)
    for fidx in np.where(flab!=-2)[0]:
        for v in F[fidx]: wl[weld[v]].add(int(flab[fidx]))
    for fidx in np.where(flab==-2)[0]:
        for v in F[fidx]:
            if weld[v] in wl: wl[weld[v]].add(-2)
    cutw={w for w,s in wl.items() if len(s)>=2 and all(0<=x<=3 for x in s)}
    report[side]={'hand_verts':int(hv.sum()),'face_labels':{FING[k] if k>=0 else ('palm' if k==-1 else 'other'):int((flab[hfaces]==k).sum()) for k in range(-1,5)},'cut_welded_verts':len(cutw)}
    # duplicate
    for fidx in np.where((flab>=0)&(flab<=3))[0]:
        L=int(flab[fidx])
        for j in range(3):
            v=F2[fidx,j]; vo=v if v<len(P) else None
            if vo is None: continue
            w=weld[vo]
            if w not in cutw: continue
            kk=(side,vo,L)
            if kk not in cutlabel:
                first=[x for x in cutlabel if x[0]==side and x[1]==vo]
                if not first:
                    cutlabel[kk]=vo
                else:
                    newP.append(P[vo:vo+1]);newN.append(N[vo:vo+1]);newUV.append(UV[vo:vo+1]); cutlabel[kk]=nextv; nextv+=1
            F2[fidx,j]=cutlabel[kk]
P2=np.vstack(newP);N2=np.vstack(newN);UV2=np.vstack(newUV)
origv=np.r_[np.arange(len(P)),np.zeros(nextv-len(P),int)]
for (side,vo,L),nv in cutlabel.items(): origv[nv]=vo
vlab={nv:(side,L) for (side,vo,L),nv in cutlabel.items()}
# welded key for new mesh: (weld of original, label if cut copy)
wk=np.array([weld[origv[v]]*8+(vlab[v][1]+1 if v in vlab else 0) for v in range(nextv)])
def edge_stats(Fx):
    E=np.sort(np.vstack([wk[Fx[:,[0,1]]],wk[Fx[:,[1,2]]],wk[Fx[:,[2,0]]]]),1)
    u,c=np.unique(E,axis=0,return_counts=True); return u,c
u,c=edge_stats(F2); bnd=u[c==1]
report['after_cut']={'boundary_edges':int(len(bnd)),'nonmanifold':int((c>2).sum())}
# boundary loops in wk space, then map wk->a representative vertex (prefer the copy used by the hole side)
rep={}
for v in range(nextv): rep.setdefault(wk[v],v)
from collections import defaultdict
adj=defaultdict(list)
for a,b in bnd: adj[a].append(b); adj[b].append(a)
seen=set(); loops=[]
for s in list(adj):
    if s in seen: continue
    loop=[s]; seen.add(s); prev=None; cur=s
    while True:
        nxt=[x for x in adj[cur] if x!=prev and (x not in seen or (x==s and len(loop)>2))]
        if not nxt: break
        n=nxt[0]
        if n==s: break
        loop.append(n); seen.add(n); prev,cur=cur,n
    loops.append(loop)
report['loops']=[len(l) for l in loops]
caps=[];capP=[];capN=[];capUV=[];capWK=[]; nv=nextv
SMOOTH=int(sys.argv[3]) if len(sys.argv)>3 else 8
# leather UV per side: Middle-finger vertex nearest to Middle2 joint on the dorsal (+Y) side
leather={}
for sd in ['Left','Right']:
    j=jw[f'{sd}HandMiddle2']; cand=np.where((np.linalg.norm(P-j,axis=1)<0.03)&(N[:,1]>0.6))[0]
    leather[sd]=UV[cand[np.argmin(np.linalg.norm(P[cand]-j,axis=1))]] if len(cand) else UV[np.argmin(np.linalg.norm(P-j,axis=1))]
wk_members={}
for v in range(nextv): wk_members.setdefault(wk[v],[]).append(v)
def smooth_chain(seg):
    pts=np.array([P2[rep[k]] for k in seg]); fixed=[label_of_wk(k)<0 for k in seg]
    fixed[0]=True; fixed[-1]=True
    for _ in range(SMOOTH):
        q=pts.copy()
        for i in range(1,len(pts)-1):
            if not fixed[i]: q[i]=pts[i]+0.5*((pts[i-1]+pts[i+1])/2-pts[i])
        pts=q
    for k,pnt in zip(seg,pts):
        for v in wk_members[k]: P2[v]=pnt

def label_of_wk(k): return (k%8)-1
for loop in loops:
    labs=[label_of_wk(k) for k in loop]
    ends=[i for i,l in enumerate(labs) if l<0]
    if len(ends)<2:
        segs=[loop]  # whole ring one cap
    else:
        segs=[]
        for a,b in zip(ends,ends[1:]+[ends[0]+len(loop)]):
            seg=[loop[i%len(loop)] for i in range(a,b+1)]
            if len(seg)>=3: segs.append(seg)
    for seg in segs:
        vs0=[rep[k] for k in seg]
        L=[label_of_wk(k) for k in seg if label_of_wk(k)>=0]
        side=[vlab[v][0] for v in vs0 if v in vlab]
        if not L or not side: continue
        Lm=max(set(L),key=L.count); sd=side[0]
        smooth_chain(seg)
        # dedicated cap vertices (same position/wk, leather UV) so caps never sample other UV islands
        vs=[]
        for k,v in zip(seg,vs0):
            nid=nextv+len(capP); capP.append(P2[v].copy()); capN.append(np.zeros(3)); capUV.append(leather[sd]); capWK.append(k); vs.append(nid)
            if label_of_wk(k)>=0: vlab[nid]=(sd,Lm)
        P2ext=lambda i: (P2[i] if i<len(P2) else capP[i-len(P2)])
        # use the copy carrying label Lm for each wk where available
        vs=[v for v in vs]
        poly=np.array([P2ext(i) for i in vs]); cen=poly.mean(0)
        a=jw[f'{sd}Hand{FING[Lm]}1']; b=jw[f'{sd}Hand{FING[Lm]}4']
        d=b-a; t=np.clip(((cen-a)@d)/(d@d),0,1); axis_pt=a+t*d; outward=cen-axis_pt; outward/=np.linalg.norm(outward)+1e-12
        k=nextv+len(capP)
        capP.append(cen); capN.append(outward); capUV.append(leather[sd]); capWK.append(None)
        for i in range(len(vs)-1):
            tri=[k,vs[i],vs[i+1]]
            nrm=np.cross(poly[i]-cen,poly[i+1]-cen)
            if nrm@outward<0: tri=[k,vs[i+1],vs[i]]
            caps.append(tri)
        if seg[0]!=seg[-1]:
            tri=[k,vs[-1],vs[0]]; nrm=np.cross(poly[-1]-cen,poly[0]-cen)
            if nrm@outward<0: tri=[k,vs[0],vs[-1]]
            caps.append(tri)
        vlab[k]=(sd,Lm)
if capP:
    P2=np.vstack([P2,np.array(capP)]);N2=np.vstack([N2,np.array(capN)]);UV2=np.vstack([UV2,np.array(capUV)])
    origv=np.r_[origv,np.full(len(capP),-1)]
    wk=np.r_[wk,np.array([kk if kk is not None else 10**12+i for i,kk in enumerate(capWK)])]
F3=np.vstack([F2,np.array(caps,dtype=np.int64)]) if caps else F2
u,c=edge_stats(F3)
report['after_cap']={'boundary_edges':int((c==1).sum()),'nonmanifold':int((c>2).sum()),'triangles':int(len(F3)),'cap_tris':len(caps),'cap_centers':len(capP)}
# inset cut copies + cap centres toward own finger axis, tapered near slit ends
for v,(sd,L) in vlab.items():
    a=jw[f'{sd}Hand{FING[L]}1']; b=jw[f'{sd}Hand{FING[L]}4']; d=b-a
    t=np.clip(((P2[v]-a)@d)/(d@d),0,1); ax=a+t*d; o=P2[v]-ax; dist=np.linalg.norm(o)
    taper=np.clip(t/0.15,0,1)
    if dist>1e-6: P2[v]-=o/dist*min(INSET*taper,dist*0.3)
# cap normals: recompute from cap faces
capset=np.arange(nextv,len(P2))
if len(capset):
    acc_n=np.zeros((len(P2),3))
    for tri in caps:
        n=np.cross(P2[tri[1]]-P2[tri[0]],P2[tri[2]]-P2[tri[0]]); acc_n[tri[0]]+=n; acc_n[tri[1]]+=n; acc_n[tri[2]]+=n
    N2[capset]=acc_n[capset]/np.maximum(np.linalg.norm(acc_n[capset],axis=1,keepdims=True),1e-12)
report['vertices']=int(len(P2)); report['inset_m']=INSET; report['knuckle_s']=KNUCKLE_S
# write GLB: keep images/materials, replace primitive data
imgs=[blob[(g.bufferViews[i.bufferView].byteOffset or 0):(g.bufferViews[i.bufferView].byteOffset or 0)+g.bufferViews[i.bufferView].byteLength] for i in g.images]
chunks=[F3.astype(np.uint32).tobytes(),P2.astype(np.float32).tobytes(),UV2.astype(np.float32).tobytes(),N2.astype(np.float32).tobytes()]+imgs
out=bytearray(); views=[]
for ch in chunks:
    while len(out)%4: out+=b'\0'
    views.append((len(out),len(ch))); out+=ch
from pygltflib import BufferView, Accessor
g.bufferViews=[BufferView(buffer=0,byteOffset=o,byteLength=l,target=(34963 if i==0 else (34962 if i<4 else None))) for i,(o,l) in enumerate(views)]
P32=P2.astype(np.float32)
g.accessors=[Accessor(bufferView=0,componentType=5125,count=int(F3.size),type='SCALAR'),
             Accessor(bufferView=1,componentType=5126,count=len(P2),type='VEC3',min=P32.min(0).tolist(),max=P32.max(0).tolist()),
             Accessor(bufferView=2,componentType=5126,count=len(P2),type='VEC2'),
             Accessor(bufferView=3,componentType=5126,count=len(P2),type='VEC3')]
pr.indices=0; pr.attributes.POSITION=1; pr.attributes.TEXCOORD_0=2; pr.attributes.NORMAL=3
for i,im in enumerate(g.images): im.bufferView=4+i
g.buffers[0].byteLength=len(out); g.set_binary_blob(bytes(out)); g.save_binary(OUT)
np.savez('/workspace/c1-rig-test/repair/repair_maps.npz',origv=origv,vlab_keys=np.array(list(vlab.keys())),vlab_side=np.array([v[0] for v in vlab.values()]),vlab_lab=np.array([v[1] for v in vlab.values()]))
json.dump(report,open('/workspace/c1-rig-test/repair/repair_report.json','w'),indent=1)
print(json.dumps(report,indent=1))
