"""Hand metrics for a GLB under the test poses: true-seam tearing, edge stretch in the knuckle band and whole hand,
non-adjacent triangle intersections (self-penetration) per hand, handle penetration (grip), finger isolation."""
import sys, json, pickle, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from chains import weld
W_DIR='/workspace/c1-rig-test/handfix-loom/work/'
path=sys.argv[1]; which=sys.argv[2]; out=sys.argv[3]
poses=json.load(open(W_DIR+'poses.json'))
m=load(path); walls=pickle.load(open(W_DIR+'walls.pkl','rb'))
B=load('/workspace/c1-rig-test/meshy2/rigged_reweighted.glb')
if which=='after':
    keep=np.load(W_DIR+'compact_keep.npy'); remap=np.full(len(keep),-1); remap[keep]=np.arange(keep.sum()); n0=int(keep.sum())
else:
    remap=np.arange(len(B.P)); n0=len(B.P)
lab=np.full(len(m.P),-1)
for w in walls:
    L=FING.index(w['finger'])+10*SIDES.index(w['side'])
    for ids in w['allids']:
        for v in ids: lab[remap[v]]=L
    if which=='after':
        for r,row in enumerate(w['rows']):
            for k,vi in enumerate(row):
                lab[n0+vi]=-2 if (k==0 and 0<r<len(w['rows'])-1) else L
if which=='before':
    from chains import LUV
    UV=m.acc(m.g.meshes[0].primitives[0].attributes.TEXCOORD_0); isc=(np.abs(UV[:,None,:]-LUV[None]).max(2)<2e-6).any(1)
    labeled=np.where(lab>=0)[0]; t=cKDTree(m.P[labeled]); _,k=t.query(m.P[isc]); lab[np.where(isc)[0]]=lab[labeled[k]]
winv=weld(m.P,5e-6)
o=np.argsort(winv,kind='stable'); ws=winv[o]; first=np.r_[True,ws[1:]!=ws[:-1]]; ref=o[np.maximum.accumulate(np.where(first,np.arange(len(o)),0))]
pairs=np.stack([o,ref],1); pairs=pairs[pairs[:,0]!=pairs[:,1]]
la,lb=lab[pairs[:,0]],lab[pairs[:,1]]; cut=(la>=0)&(lb>=0)&(la!=lb); pairs=pairs[~cut]
E=edges(m.F)
res={'file':path,'vertices':int(len(m.P)),'triangles':int(len(m.F)),'seam_pairs':int(len(pairs)),'poses':{}}
hm={s:hand_mask(m,s,1) for s in SIDES}
# knuckle band: verts within 2.2 cm of an MCP joint (Index..Pinky)
band=np.zeros(len(m.P),bool)
for s in SIDES:
    for f in FING[:4]: band|=np.linalg.norm(m.P-m.jw[f'{s}Hand{f}1'],axis=1)<0.022
hf={s:np.where(hm[s][m.F].all(1))[0] for s in SIDES}
handle=json.load(open(W_DIR+'handle.json')) if len(sys.argv)>4 else None
for pn,pose in poses.items():
    X=skin(m,pose); r={}
    r['tear_mm']=round(float(np.linalg.norm(X[pairs[:,0]]-X[pairs[:,1]],axis=1).max()*1000),4)
    for s in SIDES:
        em=hm[s][E[:,0]]&hm[s][E[:,1]]; eb=em&band[E[:,0]]&band[E[:,1]]
        r[s]={'hand':stretch_stats(m.P,X,E,em),'knuckle_band':stretch_stats(m.P,X,E,eb)}
        n,pp=tri_tri_intersections(X,m.F,winv,hf[s]); r[s]['tri_intersections']=n
        if handle and pn.startswith('grip'):
            h=handle[s]; c0=np.array(h['c']); ax=np.array(h['axis'])
            # handle is attached to the hand bone: transform with the posed hand
            c={}; ov=pose_ov(m,pose); inv=np.linalg.inv(m.world(m.meshnode,None,{}))
            Hm=inv@m.world(m.J[m.nm.index(s+'Hand')],ov,c); H0=inv@m.world(m.J[m.nm.index(s+'Hand')],None,{})
            T=Hm@np.linalg.inv(H0); c0=(T@np.r_[c0,1])[:3]; ax=T[:3,:3]@ax
            pen,cnt,_=handle_penetration(X,np.where(hm[s])[0],c0,ax,h['r'])
            r[s]['handle_pen_max_mm']=round(pen,2); r[s]['handle_pen_verts_gt0p5mm']=cnt
    res['poses'][pn]=r
    print(pn,json.dumps(r)[:600],flush=True)
# finger isolation (Alfred's v2 test: curl one finger 60deg/joint, p95 move of the other separated fingers)
mb=np.load('/workspace/c1-rig-test/meshy2/membership_v2.npz')
iso={}
for si,side in enumerate(SIDES):
    member={f:(lambda r:r[r>=0])(remap[np.where((mb['lab']==fi)&(mb['side']==si)&mb['test'])[0]]) for fi,f in enumerate(FING[:4])}
    for f in FING[:4]:
        X=skin(m,{f'{side}Hand{f}{k}':[['x',60]] for k in (1,2,3)}); d=np.linalg.norm(X-m.P,axis=1)
        nb={h:round(float(np.percentile(d[member[h]],95))*1000,2) for h in FING[:4] if h!=f}
        iso[f'{side} {f}']={'own_mean_mm':round(float(d[member[f]].mean()*1000),1),'worst_neighbour_p95_mm':max(nb.values())}
res['finger_isolation']=iso; print('iso',iso)
json.dump(res,open(out,'w'),indent=1)
