"""Scan authored uniform power-grip poses x handle placements (final pose; penetration checked on vertices AND on
edge sample points, so a finger cannot pass through the handle between vertices). Ranks feasible combos by wrap."""
import sys, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
m=load('/workspace/c1-rig-test/handfix-loom/work/after_rigged.glb')
R=0.020; res=[]; seen=[]
for side in SIDES:
    sg=1 if side=='Left' else -1
    mcpx=np.mean([m.jw[f'{side}Hand{f}1'][0] for f in FING[:4]])
    palm=np.where(hand_mask(m,side,0))[0]
    th=[m.nm.index(f'{side}HandThumb{k}') for k in (1,2,3,4)]; palm=palm[~np.isin(m.dom[palm],th)]
    loc=-np.ones(len(m.P),int); loc[palm]=np.arange(len(palm))
    F=m.F; fm=(loc[F]>=0).all(1); FF=loc[F[fm]]
    ed=np.unique(np.sort(np.r_[FF[:,[0,1]],FF[:,[1,2]],FF[:,[0,2]]],axis=1),axis=0)
    for a1 in (20,30,40,50,60,70,80):
      for a2 in (40,50,60,75,90):
        a=(a1,a2,round(0.7*a2))
        pose={f'{side}Hand{f}{k}':[['x',v]] for f in FING[:4] for k,v in zip((1,2,3),a)}
        X=skin_subset(m,pose,palm)
        S=np.concatenate([X]+[X[ed[:,0]]*(1-t)+X[ed[:,1]]*t for t in (0.25,0.5,0.75)])
        for xo in np.arange(-0.004,0.036,0.004):
          for dep in np.arange(0.0,0.030,0.002):
            c=np.array([mcpx+sg*xo,1.3835-R-dep])
            rad=np.linalg.norm(S[:,:2]-c,axis=1); pen=max(0,R-rad.min())*1000
            seen.append(pen)
            if pen<=1.0:
                rv=rad[:len(X)]; contact=int(((rv>=R-0.001)&(rv<R+0.004)).sum())
                ang=np.arctan2(X[:,1]-c[1],X[:,0]-c[0])[(rv<R+0.004)]
                cov=0 if len(ang)<3 else 360-np.degrees(np.diff(np.r_[np.sort(ang),np.sort(ang)[0]+2*np.pi]).max())
                res.append((side,a,round(float(xo)*1000),round(float(dep)*1000),round(pen,2),contact,round(float(cov))))
for side in SIDES:
    r=sorted([x for x in res if x[0]==side],key=lambda x:(-x[6],-x[5]))[:10]
    for x in r: print(x)
print('min pen',min(seen))
json.dump(res,open('/workspace/c1-rig-test/handfix-loom/work/grip_scan.json','w'))
