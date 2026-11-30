"""Closed power grip on a thin axe handle (rig B mobile LOD). Handle = cylinder along the rest-pose z axis (across the
fingers), radius R. For every candidate handle centre (x along the fingers from the MCP line, depth below the palm) each
finger (MCP/PIP/DIP independent) and the thumb take the pose that covers the most of the handle circumference (36 angular
bins touched within CONTACT; ties -> more contact verts, then more flexion) without penetrating more than
PEN_MAX (checked on vertices and on 3 sample points per edge, so nothing passes between vertices). The palm is static and
must also clear the handle. The centre that gives the largest wrap wins.
Wrap angle = 360 deg minus the largest angular gap between hand-surface points within CONTACT of the handle surface, measured
around the handle axis (so 360 = fully enclosed; a hook grip is ~60-90).
usage: grip_wrap.py <mobile glb> <R metres> <out pose key> <out handle json> <out report json>"""
import sys, json, itertools, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
W='/workspace/c1-rig-test/handfix-loom/work/'
m=load(sys.argv[1]); R=float(sys.argv[2]); key=sys.argv[3]; PEN_MAX=0.001; CONTACT=0.004; SELF_MAX=int(__import__('os').environ.get('SELF_MAX','0'))
poses=json.load(open(W+'poses.json')); E=edges(m.F); _,_,WINV=welded_groups(m.P)
def samples(X,ed): return np.concatenate([X]+[X[ed[:,0]]*(1-t)+X[ed[:,1]]*t for t in (0.25,0.5,0.75)])
def cover(ang):
    if len(ang)<3: return 0.0
    a=np.sort(ang); return float(360-np.degrees(np.diff(np.r_[a,a[0]+2*np.pi]).max()))
pose_all={}; handle={}; report={}
for side in SIDES:
    sg=1 if side=='Left' else -1
    hv=np.where(hand_mask(m,side,0))[0]
    mcpx=np.mean([m.jw[f'{side}Hand{f}1'][0] for f in FING[:4]])
    nearm=hv[(np.abs(m.P[hv,0]-(mcpx+sg*0.01))<0.012)&(m.P[hv,2]<0.012)&(m.P[hv,2]>-0.1)]
    ypal=float(np.percentile(m.P[nearm,1],1)); zc=float(np.median(m.P[nearm,2]))
    groups={}
    for f in FING:
        ids=[m.nm.index(f'{side}Hand{f}{k}') for k in (1,2,3,4)]
        idx=hv[np.isin(m.dom[hv],ids)]
        loc=-np.ones(len(m.P),int); loc[idx]=np.arange(len(idx)); em=(loc[E]>=0).all(1); ed=loc[E[em]]
        grid=[(a1,a2,a3) for a1 in range(0,91,10) for a2 in range(0,111,10) for a3 in range(0,91,10)] if f!='Thumb' else \
             [(t1,t2,t3) for t1 in range(0,61,10) for t2 in range(0,61,10) for t3 in range(0,81,10)]
        S=[]; SI=[]
        fm=(loc[m.F]>=0).all(1); ff=np.where(fm)[0]; Xf=m.P.copy()
        for a in grid:
            pz={f'{side}Hand{f}{k}':[['x',v]] for k,v in zip((1,2,3),a)}
            Y=skin_subset(m,pz,idx); S.append(samples(Y,ed)[:,:2])
            Xf[idx]=Y; SI.append(tri_tri_intersections(Xf,m.F,WINV,ff)[0])   # finger self-intersections at this config
        groups[f]=(np.array(grid),np.stack(S),len(idx),np.array(SI))
    fing_ids=sum([[m.nm.index(f'{side}Hand{f}{k}') for k in (1,2,3,4)] for f in FING],[])
    palm=hv[~np.isin(m.dom[hv],fing_ids)]
    best=None
    for xo in np.arange(0.01,0.056,0.005):
        for dep in np.arange(-0.002,0.024,0.002):
            c=np.array([mcpx+sg*xo,ypal-R-dep])
            pr=np.linalg.norm(m.P[palm,:2]-c,axis=1)
            if R-pr.min()>PEN_MAX: continue
            pts=[m.P[palm,:2][pr<R+CONTACT]]; choice={}; ok=True
            for f,(grid,S,nv,SI) in groups.items():
                rad=np.linalg.norm(S-c,axis=2); pen=(R-rad.min(1))
                feas=np.where((pen<=PEN_MAX)&(SI<=SELF_MAX))[0]
                if len(feas)==0: ok=False; break
                cm=(rad[feas,:nv]<R+CONTACT); cont=cm.sum(1)
                A=np.arctan2(S[feas,:nv,1]-c[1],S[feas,:nv,0]-c[0]); B=np.floor((A+np.pi)/(2*np.pi)*36).astype(int)
                bins=np.array([len(np.unique(B[i][cm[i]])) for i in range(len(feas))])
                flex=grid[feas].sum(1)
                j=feas[np.lexsort((flex,cont,bins))[-1]]; choice[f]=(grid[j].tolist(),float(max(0,pen[j])),int(cont.max() if False else ((rad[j,:nv]>=R-PEN_MAX)&(rad[j,:nv]<R+CONTACT)).sum()))
                P2=S[j,:nv]; pts.append(P2[np.linalg.norm(P2-c,axis=1)<R+CONTACT])
            if not ok: continue
            Q=np.concatenate(pts); ang=np.arctan2(Q[:,1]-c[1],Q[:,0]-c[0]); cv=cover(ang)
            if best is None or cv>best[0]: best=(cv,float(xo),float(dep),c.copy(),choice,len(Q))
    cv,xo,dep,c,choice,nq=best
    for f,(a,pen,cont) in choice.items():
        for k,v in zip((1,2,3),a): pose_all[f'{side}Hand{f}{k}']=[['x',v]]
    handle[side]={'c':[float(c[0]),float(c[1]),zc],'axis':[0,0,1.0],'r':R,'len':0.30}
    report[side]={'handle_centre_offset_from_MCP_mm':round(xo*1000,1),'depth_below_palm_mm':round(dep*1000,1),'wrap_deg_search':round(cv,1),
                  'contact_points':nq,'fingers':{f:{'angles':a,'pen_mm':round(pen*1000,2),'contact_verts':cont} for f,(a,pen,cont) in choice.items()}}
    print(side,json.dumps(report[side]))
poses[key]=pose_all; json.dump(poses,open(W+'poses.json','w'),indent=1)
json.dump(handle,open(sys.argv[4],'w'),indent=1); json.dump(report,open(sys.argv[5],'w'),indent=1)
