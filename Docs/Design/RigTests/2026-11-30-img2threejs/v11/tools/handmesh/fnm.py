"""NM over a set of fingers (mcp,pip,dip,spreadZ) to reach gaps<=1 with 0 non-thumb new pairs. usage fnm.py arr side posein poseout fingers(comma) maxfev"""
import sys,json; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from crease import classify
from scipy.optimize import minimize
arr,side,pi,po,fl,mf=sys.argv[1:7]; FG=fl.split(','); h=HM(dict(np.load(arr))); S=h.sets(side); m=h.m; F=m.F; d=json.load(open(pi))
sp0=d.get('spread',{})
def build(p):
    pose=fpose(side,{k:tuple(v) for k,v in d['pose'].items()},d.get('thumb',{})); spd=dict(sp0)
    for i,f in enumerate(FG):
        a,b,c,z=p[4*i:4*i+4]; pose[f'{side}Hand{f}1']=[['z',z],['x',a]]; pose[f'{side}Hand{f}2']=[['x',b]]; pose[f'{side}Hand{f}3']=[['x',c]]; spd[f]=z
    for f,z in sp0.items():
        if f not in FG: pose[f'{side}Hand{f}1']=[['z',z]]+pose[f'{side}Hand{f}1']
    return pose,spd
best=[None]
def obj(p):
    pose,_=build(p); X=m.skin(pose); n,pr=tri_intersections(X,F,S['HF'],m.weld); new=sorted({tuple(sorted(q)) for q in pr.tolist()}-S['k0'])
    cre,non=classify(h,side,new); bad=len([x for x in cre+non if 'Thumb' not in x[2]+x[3]]); gs=[]
    for f in FG:
        g=signed_dist(X[S['DIST'][f]],X,F,S['CF'][f],radius=0.05); gs.append(float(np.nanmin(np.abs(g))*1000) if np.isfinite(g).any() else 60)
    v=sum(max(g,0.6) for g in gs)+4*bad
    if best[0] is None or v<best[0][0]: best[0]=(v,list(map(float,p)),gs,bad); print(round(v,2),np.round(p,1),np.round(gs,2),bad,flush=True)
    return v
x0=[]
for f in FG: x0+=list(d['pose'][f])+[sp0.get(f,0.0)]
x0=np.array(x0,float); simplex=np.vstack([x0]+[x0+np.eye(len(x0))[i]*(8 if i%4!=3 else 6) for i in range(len(x0))])
minimize(obj,x0,method='Nelder-Mead',options={'maxfev':int(mf),'initial_simplex':simplex})
p=best[0][1]
for i,f in enumerate(FG): d['pose'][f]=[round(p[4*i],2),round(p[4*i+1],2),round(p[4*i+2],2)]; sp0[f]=round(p[4*i+3],2)
d['spread']=sp0; json.dump(d,open(po,'w')); print('FINAL',best[0])
