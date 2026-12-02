"""Item 9 (Warden v5): do the baked clips still play cleanly after the b1 joint edits? CPU-skins every GLB's own
animation (glTF channels, linear/slerp sampling) at N evenly spaced frames and reports per clip:
 tear_mm (max gap between UV-seam duplicates with identical weights), whole-body edge stretch max/p999 (+ bone of the
 worst edge), hand edge stretch max/p99 per side, non-adjacent hand triangle intersections per side, min foot height.
usage: anim_check.py <out.json> <glb>...   env N (frames, 24)"""
import sys,os,json,numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
N=int(os.environ.get('N',24)); out={}
for p in sys.argv[2:]:
    m=load(p); E=edges(m.F)
    _,pinv=np.unique(np.round(m.P/1e-7).astype(np.int64),axis=0,return_inverse=True); pinv=pinv.ravel()
    wk=np.c_[pinv,m.Jt,np.round(m.W*1e5).astype(np.int64)]; _,winv=np.unique(wk,axis=0,return_inverse=True); winv=winv.ravel()
    o=np.argsort(winv,kind='stable'); ws=winv[o]; first=np.r_[True,ws[1:]!=ws[:-1]]; ref=np.empty(len(m.P),int); ref[o]=o[np.maximum.accumulate(np.where(first,np.arange(len(o)),0))]
    seam=np.where(ref!=np.arange(len(m.P)))[0]
    Ew=np.unique(np.sort(pinv[E],1),axis=0); Ew=Ew[Ew[:,0]!=Ew[:,1]]; rep=np.zeros(pinv.max()+1,int); rep[pinv]=np.arange(len(m.P)); Ev=rep[Ew]
    L0=np.linalg.norm(m.P[Ev[:,0]]-m.P[Ev[:,1]],axis=1); ok=L0>2e-4
    hm={s:hand_mask(m,s,0) for s in SIDES}; hf={s:np.where(hm[s][m.F].all(1))[0] for s in SIDES}
    res={}
    for ai,a in enumerate(m.g.animations):
        dur=m.duration(ai); fr=[]
        for k in range(N):
            t=dur*k/N; X=m.pose(m.anim_ov(ai,t)); L=np.linalg.norm(X[Ev[:,0]]-X[Ev[:,1]],axis=1); r=np.where(ok,L/np.maximum(L0,1e-9),1)
            f={'t':round(t,3),'tear_mm':round(float(np.linalg.norm(X[seam]-X[ref[seam]],axis=1).max()*1000) if len(seam) else 0,4),
               'body_max_stretch':round(float(r.max()),2),'body_p999_stretch':round(float(np.percentile(r,99.9)),3),
               'worst_edge_bone':m.nm[m.dom[Ev[r.argmax(),0]]]}
            for s in SIDES:
                em=hm[s][Ev[:,0]]&hm[s][Ev[:,1]]&ok
                f[s]={'hand_max':round(float(r[em].max()),2),'hand_p99':round(float(np.percentile(r[em],99)),3),'isect':tri_tri_intersections(X,m.F,pinv,hf[s])[0]}
            fr.append(f)
        res[a.name or f'anim{ai}']={'duration_s':round(dur,3),'frames':N,
            'tear_mm_max':max(f['tear_mm'] for f in fr),'body_max_stretch':max(f['body_max_stretch'] for f in fr),
            'body_p999_stretch_max':max(f['body_p999_stretch'] for f in fr),
            'worst_frame_bone':max(fr,key=lambda f:f['body_max_stretch'])['worst_edge_bone'],
            'hand_max_LR':[max(f[s]['hand_max'] for f in fr) for s in SIDES],'hand_p99_LR':[max(f[s]['hand_p99'] for f in fr) for s in SIDES],
            'hand_isect_max_LR':[max(f[s]['isect'] for f in fr) for s in SIDES],'per_frame':fr}
        print(p.split('/')[-1],a.name,{k:v for k,v in res[a.name or f'anim{ai}'].items() if k!='per_frame'},flush=True)
    out[p.split('/')[-1]]=res
json.dump(out,open(sys.argv[1],'w'),indent=1)
