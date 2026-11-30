"""thumb Nelder-Mead: usage tnm.py arr side posein.json poseout.json"""
import sys,json,time; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from crease import classify
from scipy.optimize import minimize
from posebuild import full_pose
arr,side,pi,po=sys.argv[1:5]; h=HM(dict(np.load(arr))); S=h.sets(side); m=h.m; F=m.F; d=json.load(open(pi)); fp=d['pose']
def th(p): return {'Thumb1':[['z',p[1]],['y',p[2]],['x',p[0]]],'Thumb2':[['x',p[3]]],'Thumb3':[['x',p[4]]]}
def ev(p):
    dd=dict(d); dd['thumb']=th(p); X=m.skin(full_pose(side,dd)); n,pr=tri_intersections(X,F,S['HF'],m.weld)
    new=sorted({tuple(sorted(q)) for q in pr.tolist()}-S['k0'])
    g=signed_dist(X[S['DIST']['Thumb']],X,F,S['CF']['Thumb'],radius=0.05); gap=float(np.nanmin(np.abs(g))*1000) if np.isfinite(g).any() else 60
    return gap,len(new)
best=[None]
def f(p):
    gap,n=ev(p); v=max(gap,0.5)+5*n
    if best[0] is None or v<best[0][0]: best[0]=(v,list(map(float,p)),gap,n); print(round(v,2),np.round(p,1),round(gap,2),n,flush=True)
    return v
t=d.get('thumb',{}); 
x0=[0,0,0,55,40]
if 'Thumb1' in t:
    dd={a:b for a,b in t['Thumb1']}; x0=[dd.get('x',0),dd.get('z',0),dd.get('y',0),t['Thumb2'][0][1],t['Thumb3'][0][1]]
if len(sys.argv)>6: x0=json.loads(sys.argv[6])
for start in [x0]:
    minimize(f,start,method='Nelder-Mead',options={'maxfev':int(sys.argv[5]) if len(sys.argv)>5 else 150,'initial_simplex':np.array(start)+np.vstack([np.zeros(5),np.eye(5)*15])})
d['thumb']=th(best[0][1]); json.dump(d,open(po,'w')); print('FINAL',best[0])
