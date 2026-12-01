"""Hand metrics for a mobile GLB (same definitions as v3 metrics.py, adapted to the decimated mesh):
 tear = max posed gap between vertices sharing rest position AND skin weights (true seams); edge stretch (hand, knuckle
 band = within 2.2 cm of an MCP joint); non-adjacent triangle intersections per hand; grip handle penetration; finger
 isolation (curl one finger 60deg/joint; p95 drift of the other separated fingers; membership = Alfred's v2 pieces).
usage: mobile_metrics.py <glb> <out.json>"""
import sys, os, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
H='/workspace/c1-rig-test/handfix-loom/'
m=load(sys.argv[1]); A=np.load(os.environ.get('ARR',H+'mobile_work/mobile_arrays.npz')); assert len(A['P'])==len(m.P)
poses=json.load(open(H+'work/poses.json')); handle=json.load(open(H+'work/handle.json'))
E=edges(m.F)
key=np.c_[np.round(m.P/1e-7).astype(np.int64)]
_,pinv=np.unique(key,axis=0,return_inverse=True); pinv=pinv.ravel()
wk=np.c_[pinv,m.Jt,np.round(m.W*1e5).astype(np.int64)]; _,winv=np.unique(wk,axis=0,return_inverse=True); winv=winv.ravel()
o=np.argsort(winv,kind='stable'); ws=winv[o]; first=np.r_[True,ws[1:]!=ws[:-1]]; ref=np.empty(len(m.P),int); ref[o]=o[np.maximum.accumulate(np.where(first,np.arange(len(o)),0))]
seam=np.where(ref!=np.arange(len(m.P)))[0]
Ew=np.unique(np.sort(pinv[E],1),axis=0); Ew=Ew[Ew[:,0]!=Ew[:,1]]
rep_of=np.zeros(pinv.max()+1,int); rep_of[pinv]=np.arange(len(m.P)); Ev=rep_of[Ew]
band=np.zeros(len(m.P),bool)
for s in SIDES:
    for f in FING[:4]: band|=np.linalg.norm(m.P-m.jw[f'{s}Hand{f}1'],axis=1)<0.022
hm={s:hand_mask(m,s,0) for s in SIDES}; hf={s:np.where(hm[s][m.F].all(1))[0] for s in SIDES}
res={'file':sys.argv[1],'vertices':int(len(m.P)),'triangles':int(len(m.F)),'true_seam_vertices':int(len(seam)),'poses':{}}
for pn in ['rest','spread','curl','fist','grip','indexcurl','alternate']+[k for k in os.environ.get('EXTRA_POSES','').split(',') if k]:
    X=skin(m,poses[pn]); r={'tear_mm':round(float(np.linalg.norm(X[seam]-X[ref[seam]],axis=1).max()*1000) if len(seam) else 0.0,4)}
    for s in SIDES:
        em=hm[s][Ev[:,0]]&hm[s][Ev[:,1]]; eb=em&band[Ev[:,0]]&band[Ev[:,1]]
        r[s]={'hand':stretch_stats(m.P,X,Ev,em),'knuckle_band':stretch_stats(m.P,X,Ev,eb)}
        n,_=tri_tri_intersections(X,m.F,pinv,hf[s]); r[s]['tri_intersections']=n
        if pn=='grip':
            h=handle[s]; pen,cnt,_=handle_penetration(X,np.where(hm[s])[0],np.array(h['c']),np.array(h['axis']),h['r'])
            r[s]['handle_pen_max_mm']=round(pen,2); r[s]['handle_pen_verts_gt0p5mm']=cnt
    res['poses'][pn]=r; print(pn,json.dumps(r)[:300],flush=True)
mb=np.load('/workspace/c1-rig-test/meshy2/membership_v2.npz'); keep=np.load(H+'work/compact_keep.npy'); n0=int(keep.sum()); kidx=np.where(keep)[0]
src=A['src']; orig=np.where(src<n0,kidx[np.minimum(src,n0-1)],-1)
iso={}
for si,side in enumerate(SIDES):
    member={}
    for fi,f in enumerate(FING[:4]):
        ok=orig>=0; sel=np.zeros(len(m.P),bool); sel[ok]=(mb['lab'][orig[ok]]==fi)&(mb['side'][orig[ok]]==si)&mb['test'][orig[ok]]; member[f]=np.where(sel)[0]
    for f in FING[:4]:
        X=skin(m,{f'{side}Hand{f}{k}':[['x',60]] for k in (1,2,3)}); d=np.linalg.norm(X-m.P,axis=1)
        nb={h:round(float(np.percentile(d[member[h]],95))*1000,2) for h in FING[:4] if h!=f}
        iso[f'{side} {f}']={'own_mean_mm':round(float(d[member[f]].mean()*1000),1),'worst_neighbour_p95_mm':max(nb.values())}
res['finger_isolation']=iso; print('iso worst',max(v['worst_neighbour_p95_mm'] for v in iso.values()))
json.dump(res,open(sys.argv[2],'w'),indent=1)
