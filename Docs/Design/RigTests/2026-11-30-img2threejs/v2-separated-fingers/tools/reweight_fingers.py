"""Post-rig finger weight cleanup for the separated-finger Coat A copy.
Finger-region vertices (past the knuckle) get weights only from their own finger chain; blended into Meshy's weights near the knuckle.
Slit/cap vertices take their finger from the repair map. Writes *_reweighted.glb next to the inputs (box only)."""
import sys, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test')
from pygltflib import GLTF2
from scipy.spatial import cKDTree
from skin import M
D='/workspace/c1-rig-test/meshy2/'
m=M(D+'rigged.glb'); nm=[n.replace('mixamorig:','') for n in m.names]
c={}; inv=np.linalg.inv(m.world(m.meshnode,None,{}))
jw={n:(inv@m.world(m.J[k],None,c))[:3,3] for k,n in enumerate(nm)}
FING=['Index','Middle','Ring','Pinky','Thumb']
# repair map: repaired-source vertex -> (side,label) for cut copies/caps
rg=GLTF2().load('/workspace/c1-rig-test/repair/coatA_fingers_separated.glb'); bl=rg.binary_blob(); a=rg.accessors[rg.meshes[0].primitives[0].attributes.POSITION]; bv=rg.bufferViews[a.bufferView]
RP=np.frombuffer(bl,np.float32,a.count*3,bv.byteOffset or 0).reshape(-1,3).astype(np.float64)
mp=np.load('/workspace/c1-rig-test/repair/repair_maps.npz'); vl={int(k):(s,int(l)) for k,s,l in zip(mp['vlab_keys'],mp['vlab_side'],mp['vlab_lab'])}
off=np.median(m.P[:1000]-RP[:1000],axis=0)
for _ in range(2):
    d,ix=cKDTree(RP+off).query(m.P); off=off+np.median(m.P-(RP[ix]+off),axis=0)
d,ix=cKDTree(RP+off).query(m.P); print('map residual max mm',d.max()*1000)
W=m.W.copy(); Jt=m.Jt.copy(); stats={}
def chain_param(X,side,f):
    pts=[jw[f'{side}Hand{f}{k}'] for k in (1,2,3,4)]
    best=np.full(len(X),np.inf); u=np.zeros(len(X)); s1=np.zeros(len(X))
    for k in range(3):
        a,b=pts[k],pts[k+1]; dd=b-a; t=((X-a)@dd)/(dd@dd); tc=np.clip(t,0,1); dist=np.linalg.norm(X-(a+tc[:,None]*dd),axis=1)
        if k==0: s1=t
        upd=dist<best; best[upd]=dist[upd]; u[upd]=k+tc[upd]
    return best,u,s1
mb=np.load('/workspace/c1-rig-test/repair/membership.npz')
LAB=mb['lab'][ix]; SIDE=mb['side'][ix]; SV=mb['s'][ix]; ok=d<5e-4
np.savez(D+'membership_v2.npz',lab=np.where(ok,LAB,-1),side=SIDE,test=np.where(ok,mb['test'][ix],False))
for si,side in enumerate(['Left','Right']):
    changed=0
    for v in np.where(ok&(LAB>=0)&(LAB<4)&(SIDE==si))[0]:
        L=int(LAB[v]); f=FING[L]
        dist,u,s1=chain_param(m.P[v:v+1],side,f); u=float(u[0])
        own={1:0.0,2:0.0,3:0.0}; own[min(3,int(u)+1)]=1.0
        for bnd in (1,2):
            if abs(u-bnd)<0.15:
                t=(u-(bnd-0.15))/0.3; own={1:0.0,2:0.0,3:0.0}; own[bnd]=1-t; own[bnd+1]=t
        alpha=float(np.clip((SV[v]-0.3)/0.3,0,1))
        new={}
        for kb,w in own.items():
            if w>0: new[nm.index(f'{side}Hand{f}{kb}')]=alpha*w
        orig={}
        for j in range(4):
            jn=nm[Jt[v,j]]
            if W[v,j]>0 and not any(jn.startswith(f'{side}Hand{g}') for g in FING if g!=f): orig[int(Jt[v,j])]=orig.get(int(Jt[v,j]),0)+W[v,j]
        so=sum(orig.values())
        if so<1e-6: orig={nm.index(f'{side}Hand'):1.0}; so=1.0
        for kk,w in orig.items(): new[kk]=new.get(kk,0)+(1-alpha)*w/so
        top=sorted(new.items(),key=lambda x:-x[1])[:4]; tot=sum(w for _,w in top)
        Jt[v]=[t[0] for t in top]+[0]*(4-len(top)); W[v]=[t[1]/tot for t in top]+[0.0]*(4-len(top)); changed+=1
    stats[side]=changed
print('reweighted verts',stats)
for f in ['rigged','walking','running']:
    g=GLTF2().load(D+f+'.glb'); blob=bytearray(g.binary_blob()); p=g.meshes[0].primitives[0]
    for accid,arr,dt in ((p.attributes.JOINTS_0,Jt,np.uint8),(p.attributes.WEIGHTS_0,W,np.float32)):
        ac=g.accessors[accid]; bvv=g.bufferViews[ac.bufferView]; o=(bvv.byteOffset or 0)+(ac.byteOffset or 0)
        b=arr.astype(dt).tobytes(); blob[o:o+len(b)]=b
    g.set_binary_blob(bytes(blob)); g.save_binary(D+f+'_reweighted.glb')
json.dump({'reweighted_vertices':stats,'map_residual_mm':float(d.max()*1000)},open(D+'reweight_report.json','w'),indent=1)
