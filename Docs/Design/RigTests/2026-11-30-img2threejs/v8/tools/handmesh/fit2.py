"""place each relaxed island (from arr_v7pre) by translate+uniform-scale search so it only covers its own old area (dil 2px) or empty atlas."""
import sys,json; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from rebake import coverage; from uvrelax import islands,sig; from posebuild import full_pose
from scipy import ndimage
B=dict(np.load('/tmp/c1dbg/hm/arr_v7pre.npz')); F=B['F']; UV0=dict(np.load('/tmp/c1dbg/hm/arrR_6.npz'))['UV']; UV=B['UV'].copy(); R=2048
lab=islands(F,len(UV)); moved=np.where(np.abs(UV-UV0).max(1)>1e-9)[0]; mi=np.unique(lab[np.where(np.isin(F,moved).any(1))[0]])
allf=np.where(np.isin(lab,mi))[0]
anyold=coverage(UV0,F,np.arange(len(F)),R)>=0
rep={}
for i in mi:
    fs=allf[lab[allf]==i]; vs=np.unique(F[fs]); own=ndimage.binary_dilation(coverage(UV0,F,fs,R)>=0,iterations=2); bad=anyold&~own
    c0=UV0[vs].mean(0); base=UV[vs].copy(); best=None
    for s in [1.0,0.98,0.96,0.94,0.92,0.9,0.87,0.84,0.8]:
        for dx in range(-6,7,2):
            for dy in range(-6,7,2):
                cand=c0+(base-base.mean(0))*s+np.array([dx,dy])/R+ (base.mean(0)-c0)
                tmp=UV.copy(); tmp[vs]=cand; c=coverage(tmp,F,fs,R)>=0; v=int((c&bad).sum())
                sc=(v,-s,abs(dx)+abs(dy))
                if best is None or sc<best[0]: best=(sc,cand,s,dx,dy,v)
        if best[5]==0: break
    UV[vs]=best[1]; rep[int(i)]={'scale':best[2],'dx':best[3],'dy':best[4],'viol_px':best[5]}
    if best[2]!=1.0 or best[5]: print(i,rep[int(i)],flush=True)
B['UV']=UV; np.savez('/tmp/c1dbg/hm/arr_v7uv.npz',**B); json.dump(rep,open('/tmp/c1dbg/hm/fit2.json','w'))
h=HM(B)
for side,pf in [('Left','final_Left2'),('Right','final_Right')]:
    d=json.load(open(f'/tmp/c1dbg/hm/{pf}.json')); r=h.fist(full_pose(side,d),side); print(side,'new',r['new'],'uv',round(r['uv_rest'],2),round(r['uv_pose'],2))
