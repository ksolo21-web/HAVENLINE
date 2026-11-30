"""local refine: per-finger grid around current pose, all non-thumb new pairs must be 0. usage: fs3.py arr side posein.json poseout.json [step]"""
import sys,json,itertools,time; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from crease import classify
arr,side,pi,po=sys.argv[1:5]; st=int(sys.argv[5]) if len(sys.argv)>5 else 5
h=HM(dict(np.load(arr))); S=h.sets(side); m=h.m; F=m.F; d=json.load(open(pi)); cur=d['pose']; thumb=d.get('thumb',{})
def ev(cc,f):
    X=m.skin(fpose(side,{k:tuple(v) for k,v in cc.items()},thumb)); n,pr=tri_intersections(X,F,S['HF'],m.weld)
    new=sorted({tuple(sorted(p)) for p in pr.tolist()}-S['k0']); cre,non=classify(h,side,new)
    non=[x for x in non if 'Thumb' not in x[2]+x[3]]
    g=signed_dist(X[S['DIST'][f]],X,F,S['CF'][f],radius=0.05); gap=float(np.nanmin(np.abs(g))*1000) if np.isfinite(g).any() else 999
    return len(cre)+len(non),gap
t0=time.time()
for sweep in range(2):
  for f in ['Index','Middle','Ring','Pinky']:
    a0,b0,c0=cur[f]; best=None
    for da,db,dc in itertools.product((-2*st,-st,0,st),(-2*st,-st,0,st),(-2*st,-st,0,st)):
        cc=dict(cur); cc[f]=[a0+da,b0+db,c0+dc]; n,g=ev(cc,f); sc=(n,max(g,0.8),-(da+db+dc))
        if best is None or sc<best[0]: best=(sc,cc[f],round(g,2),n)
    cur[f]=best[1]; print(sweep,f,best,round(time.time()-t0),flush=True)
d['pose']=cur; json.dump(d,open(po,'w')); print('FINAL',cur)
