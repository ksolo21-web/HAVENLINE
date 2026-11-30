"""Texture-shard fix (Loom v5). A 'shard' is a triangle whose UVs sit in a different atlas island from all of its
edge neighbours, so it shows a foreign colour (blue scarf texels on the beard, skin on the collar...). Detection: the
mean base-colour of the triangle's UV footprint differs from every edge-neighbour by > TH (RGB distance /255) while the
neighbours agree with each other. Fix: re-map the shard's corners through the 3D->UV affine map of its most similar...
the neighbour with the largest shared-edge, which is in the surrounding island; changed corners get new vertices.
usage: shard_fix.py <in.npz> <base atlas png> <out.npz> <report.json>   env TH (0.25), REGIONS (all)"""
import sys, os, json, numpy as np
from PIL import Image
from collections import defaultdict
A=dict(np.load(sys.argv[1])); P,UV,F,wel=A['P'].astype(float),A['UV'].astype(float),A['F'],A['welded']
im=np.asarray(Image.open(sys.argv[2]).convert('RGB')).astype(float)/255; S=im.shape[0]
TH=float(os.environ.get('TH','0.25'))
def fcol(f):
    t=UV[F[f]]; ws=np.array([[1/3,1/3,1/3],[.6,.2,.2],[.2,.6,.2],[.2,.2,.6]]); pts=ws@t
    px=np.clip((pts*S).astype(int),0,S-1); return im[px[:,1],px[:,0]].mean(0)
C=np.array([fcol(f) for f in range(len(F))])
Fw=wel[F]; ed=defaultdict(list)
for f,(a,b,c) in enumerate(Fw):
    for e in ((a,b),(b,c),(c,a)): ed[tuple(sorted(e))].append(f)
nb=defaultdict(set)
for fs in ed.values():
    for x in fs:
        for y in fs:
            if x!=y: nb[x].add(y)
shards=[]
for f in range(len(F)):
    n=list(nb[f])
    if len(n)<2: continue
    d=np.linalg.norm(C[n]-C[f],axis=1); dn=np.linalg.norm(C[n]-C[n].mean(0),axis=1)
    if d.min()<=TH or os.environ.get('ONLY_WRONG'): continue
    # at least two neighbours agree with each other (a surrounding island) and the triangle differs from all of them
    agree=any(np.linalg.norm(C[n[i]]-C[n[j]])<TH*0.6 for i in range(len(n)) for j in range(i+1,len(n)))
    if agree: shards.append(f)
# wrong-class rule: blue scarf/coat texels on a face/head triangle, or vivid skin/trim orange on a coat triangle
rf=A['region_f']; cy=P[F][:,:,1].mean(1)
blue=(C[:,2]>C[:,0]+0.25)&(C[:,2]>0.45); orng=(C[:,0]>0.75)&(C[:,0]-C[:,2]>0.45)&(C[:,1]<C[:,0]-0.15)
wrong=np.where(((rf==1)&blue)|(np.isin(rf,[0,2])&(cy>0.6)&(cy<1.45)&orng))[0]   # coat between boots and neck
shards=set(shards)|set(int(f) for f in wrong if len(nb[f])>=2)
shards=set(shards); A2={k:v.copy() for k,v in A.items()}
def wrongc(col,f):
    bl=(col[2]>col[0]+0.25)&(col[2]>0.45); og=(col[0]>0.75)&(col[0]-col[2]>0.45)&(col[1]<col[0]-0.15)
    return bool((rf[f]==1 and bl) or (rf[f] in (0,2) and 0.6<cy[f]<1.45 and og))
def colof(uv3):
    pts=ws@uv3; px=np.clip((pts*S).astype(int),0,S-1); return im[px[:,1],px[:,0]].mean(0)
ws=np.array([[1/3,1/3,1/3],[.6,.2,.2],[.2,.6,.2],[.2,.2,.6]])
CUV={}   # face -> new corner UVs (donor-mapped)
pending=set(shards); done=set()
for it in range(12):
    prog=False
    for f in sorted(pending):
        n=[g for g in nb[f] if g not in pending]
        if not n: continue
        ref=np.median(np.array([C[g] for g in n]),0); best=None
        for g in n:
            Tg=CUV.get(g,UV[F[g]]); X=P[F[g]]; M=np.c_[X[1]-X[0],X[2]-X[0]]
            nu=np.array([Tg[0]+st[0]*(Tg[1]-Tg[0])+st[1]*(Tg[2]-Tg[0]) for st in (np.linalg.lstsq(M,P[v]-X[0],rcond=None)[0] for v in F[f])])
            col=colof(nu)
            if wrongc(col,f): continue
            sc=np.linalg.norm(col-ref)-0.002*len(set(Fw[g])&set(Fw[f]))
            if best is None or sc<best[0]: best=(sc,g,nu,col)
        if best is None: continue
        CUV[f]=best[2]; C[f]=best[3]; pending.discard(f); done.add(f); prog=True
    if not prog: break
newP=[];newN=[];newUV=[];newJ=[];newW=[];newsrc=[];newwel=[]; nv=len(P); fixed=[]
for f in sorted(done):
    for k,v in enumerate(F[f]):
        newP.append(A['P'][v]); newN.append(A['N'][v]); newUV.append(CUV[f][k]); newJ.append(A['J'][v]); newW.append(A['W'][v]); newsrc.append(A['src'][v]); newwel.append(wel[v])
        A2['F'][f,k]=nv; nv+=1
    fixed.append(int(f))
if newP:
    for k,arr in (('P',newP),('N',newN),('UV',newUV),('J',newJ),('W',newW),('src',newsrc),('welded',newwel)):
        A2[k]=np.concatenate([A[k],np.array(arr).astype(A[k].dtype)])
np.savez(sys.argv[3],**A2)
names=['body','face/head','belt','hands']
rep={'threshold':TH,'wrong_class':int(len(wrong)),'shards_detected':len(shards),'shards_fixed':len(fixed),'unfixed':sorted(int(f) for f in pending),'by_region':{names[i]:int(sum(rf[f]==i for f in fixed)) for i in range(4)},'new_vertices':len(newP),'faces':fixed}
json.dump(rep,open(sys.argv[4],'w'),indent=1); print({k:v for k,v in rep.items() if k!='faces'})
