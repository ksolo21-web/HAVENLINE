"""thumb search with fingers fixed. usage ts.py arr side posein.json poseout.json"""
import sys,json,itertools,time; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *; from crease import classify
arr,side,pi,po=sys.argv[1:5]; h=HM(dict(np.load(arr))); S=h.sets(side); m=h.m; F=m.F; d=json.load(open(pi)); fp=d['pose']
G=json.loads(sys.argv[5]) if len(sys.argv)>5 else {'t1x':[-30,-10,10,30,50],'t1z':[-40,-20,0,20,40],'t2x':[0,20,40],'t3x':[0,25,50]}
best=None; t0=time.time(); res=[]
for a,b,c,e in itertools.product(G['t1x'],G['t1z'],G['t2x'],G['t3x']):
    th={'Thumb1':[['z',b],['x',a]],'Thumb2':[['x',c]],'Thumb3':[['x',e]]}
    X=m.skin(fpose(side,{k:tuple(v) for k,v in fp.items()},th)); n,pr=tri_intersections(X,F,S['HF'],m.weld)
    new=sorted({tuple(sorted(p)) for p in pr.tolist()}-S['k0']); cre,non=classify(h,side,new)
    nt=[x for x in cre+non if 'Thumb' in x[2]+x[3]]
    g=signed_dist(X[S['DIST']['Thumb']],X,F,S['CF']['Thumb'],radius=0.05); gap=float(np.nanmin(np.abs(g))*1000) if np.isfinite(g).any() else 999
    res.append((len(nt),len(new),round(gap,2),a,b,c,e))
    sc=(len(nt),max(gap,0.8),len(new))
    if best is None or sc<best[0]: best=(sc,th,round(gap,2),len(new)); print(best,round(time.time()-t0),flush=True)
d['thumb']=best[1]; json.dump(d,open(po,'w')); print('FINAL',best)
