import sys; sys.path.insert(0,'.')
from skin import M
import numpy as np
from scipy.spatial.transform import Rotation as R
m=M('meshy/rigged.glb')
nm=[n.replace('mixamorig:','') for n in m.names]
dom=m.Jt[np.arange(len(m.P)),m.W.argmax(1)]
key=np.round(m.P/1e-5).astype(np.int64)
_,inv,cnts=np.unique(key,axis=0,return_inverse=True,return_counts=True)
inv=inv.ravel(); seam=np.where(cnts[inv]>1)[0]
g=inv[seam]; o=np.argsort(g,kind='stable'); gs=g[o]; vs=seam[o]
first=np.r_[True,gs[1:]!=gs[:-1]]; ref=vs[np.maximum.accumulate(np.where(first,np.arange(len(vs)),0))]
def tear(X): return np.linalg.norm(X[vs]-X[ref],axis=1).max() if len(vs) else 0.0
E=np.vstack([m.F[:,[0,1]],m.F[:,[1,2]],m.F[:,[2,0]]]); E=np.unique(np.sort(E,1),axis=0)
L0=np.linalg.norm(m.P[E[:,0]]-m.P[E[:,1]],axis=1)
def stretch(X,mask=None):
    L=np.linalg.norm(X[E[:,0]]-X[E[:,1]],axis=1); r=L/np.maximum(L0,1e-7)
    if mask is not None: r=r[mask]
    return r.max(), int((r>1.5).sum())
print('verts',len(m.P),'seam vertices',len(seam))
fingers=['Thumb','Index','Middle','Ring','Pinky']
for side in ['Left','Right']:
  handmask=np.isin(dom,[i for i,n in enumerate(nm) if side+'Hand' in n])
  emask=handmask[E[:,0]]|handmask[E[:,1]]
  for f in fingers:
    ids=[nm.index(f'{side}Hand{f}{k}') for k in (1,2,3)]
    best=None
    for ax in ('x','z'):
        ov={}
        for j in ids:
            node=m.J[j]; n=m.g.nodes[node]; q=np.array(n.rotation or [0,0,0,1])
            ov[node]={'r':(R.from_quat(q)*R.from_euler(ax,60,degrees=True)).as_quat()}
        X=m.pose(ov); d=np.linalg.norm(X-m.P,axis=1)
        mv=d[np.isin(dom,ids)].mean()
        if best is None or mv>best[0]: best=(mv,ax,X,d)
    mv,ax,X,d=best
    res={gg:round(float(np.percentile(d[np.isin(dom,[nm.index(f'{side}Hand{gg}{k}') for k in (1,2,3)])],95))*1000,1) for gg in fingers if gg!=f}
    sm,sc=stretch(X,emask)
    print(f'{side} {f}: curl 60deg x3 joints (axis {ax}) own-vert mean move {mv*1000:.1f} mm | other fingers p95 move mm {res} | hand max edge stretch x{sm:.2f}, edges>1.5x {sc} | seam gap {tear(X)*1000:.3f} mm',flush=True)
for f in ('meshy/walking.glb','meshy/running.glb'):
    a=M(f); dur=a.duration(0); worst=[0,0,0]
    for t in np.linspace(0,dur,24):
        X=a.pose(a.anim_ov(0,t)); sm,sc=stretch(X); tg=tear(X)
        worst=[max(worst[0],sm),max(worst[1],sc),max(worst[2],tg)]
    print(f, f'dur {dur:.2f}s, 24 samples: max edge stretch x{worst[0]:.2f}, max edges>1.5x {worst[1]}, max seam gap {worst[2]*1000:.3f} mm',flush=True)
