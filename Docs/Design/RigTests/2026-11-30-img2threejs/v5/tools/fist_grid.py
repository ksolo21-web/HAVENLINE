"""Collision-aware fist, uniform-family search (Loom v5). Fingers share one (MCP, PIP, DIP) with a pinky-ward MCP cascade
(MCP_i = MCP + i*CAS, i=0 index..3 pinky); the thumb is then solved with the fingers fixed. Objective: the most-closed fist
(sum of finger flexion) whose non-adjacent triangle intersections per hand are <= TOL; ties -> fewer intersections.
usage: fist_grid.py <rigged.glb> <pose_key_out> [TOL]   writes work/poses.json[key], work/fist_grid_report.json"""
import sys,json,itertools,collections,numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
H='/workspace/c1-rig-test/handfix-loom/'
m=load(sys.argv[1]); KEY=sys.argv[2]; TOLS=[int(x) for x in (sys.argv[3] if len(sys.argv)>3 else '4').split(',')]; TOL=TOLS[0]
_,_,winv=welded_groups(m.P)
faces={s:np.where(hand_mask(m,s,1)[m.F].all(1))[0] for s in SIDES}
hidx={s:np.unique(m.F[faces[s]].ravel()) for s in SIDES}
SG={'Left':1,'Right':-1}
def pose_side(s,mcp,pip,dip,cas,th,ps=0):
    p={}
    for i,f in enumerate(FING[:4]):
        p[f'{s}Hand{f}1']=([['z',ps]] if (f=='Pinky' and ps) else [])+[['x',mcp+i*cas]]; p[f'{s}Hand{f}2']=[['x',pip]]; p[f'{s}Hand{f}3']=[['x',dip]]
    for k in (1,2,3): p[f'{s}HandThumb{k}']=[['x',th[k-1]]]
    return p
def count(s,p):
    X=m.P.copy(); X[hidx[s]]=skin_subset(m,p,hidx[s])
    n,pr=tri_tri_intersections(X,m.F,winv,faces[s]); return n,pr
def lab(fc):
    b=m.nm[collections.Counter(m.dom[m.F[fc]]).most_common(1)[0][0]]; return b.replace('LeftHand','').replace('RightHand','') or 'Palm'
poses=json.load(open(H+'work/poses.json')); out={}; rep={'tol':TOL,'reference_fist':'MCP 80-86 / PIP 95 / DIP 60, thumb 25/35/35'}
for s in SIDES:
    TOL=TOLS[min(SIDES.index(s),len(TOLS)-1)]; best=None; tried=0
    for mcp,pip,dip,cas,ps in itertools.product([85,80,75,70,65,60,55,50],[95,90,85,80,75,70,65,60],[60,50,40],[2,0],[0,8,16,24]):
        tot=4*mcp+6*cas+4*(pip+dip)-0.01*ps
        if best and tot<=best[0]: continue
        n,pr=count(s,pose_side(s,mcp,pip,dip,cas,(0,0,0),ps)); tried+=1
        n-=sum(1 for a,b in pr if 'Thumb' in lab(a)+lab(b))   # fingers first; the thumb is solved next
        if n<=TOL and (best is None or tot>best[0] or (tot==best[0] and n<best[1])): best=(tot,n,mcp,pip,dip,cas,ps)
    _,_,mcp,pip,dip,cas,ps=best; bt=None
    for t1,t2,t3 in itertools.product([30,25,20,15,10],[40,30,20,10,0],[35,25,15,5]):
        tot=t1+t2+t3
        if bt and tot<=bt[0]: continue
        n,_=count(s,pose_side(s,mcp,pip,dip,cas,(t1,t2,t3),ps))
        if n<=TOL and (bt is None or tot>bt[0]): bt=(tot,n,(t1,t2,t3))
    th=bt[2] if bt else (0,0,0)
    p=pose_side(s,mcp,pip,dip,cas,th,ps); n,pr=count(s,p); out.update(p)
    rep[s]={'tol':TOL,'MCP':[mcp+i*cas for i in range(4)],'PIP':pip,'pinky_spread_deg':ps,'DIP':dip,'thumb':th,'intersections':n,'pairs':collections.Counter(f'{lab(a)}-{lab(b)}' for a,b in pr).most_common(6),'finger_configs_tried':tried}
    print(s,rep[s],flush=True)
poses[KEY]=out; json.dump(poses,open(H+'work/poses.json','w'),indent=1); json.dump(rep,open(H+'work/fist_grid_report.json','w'),indent=1)
