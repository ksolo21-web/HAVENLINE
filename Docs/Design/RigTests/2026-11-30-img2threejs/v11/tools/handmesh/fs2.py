"""fist search step 1 (Loom): per-finger grid with crease pairs tolerated (fixed later by weight work); non-crease pairs not.
usage: fs2.py arr.npz side out.json [thumbposejson]"""
import sys,json,itertools,time; sys.path.insert(0,'/tmp/c1dbg/hm'); from hm import *
arr,side,outp=sys.argv[1:4]; A=dict(np.load(arr)); h=HM(A); S=h.sets(side); m=h.m; F=m.F; L=len(side)+4
thumb=json.loads(sys.argv[4]) if len(sys.argv)>4 else {}
FG=['Index','Middle','Ring','Pinky']
def fdom(fc):
    from collections import Counter
    return Counter(h.dn[F[fc]]).most_common(1)[0][0][L:]
def classify(new,ignore_thumb=True):
    cre=0;non=0
    for a,b in new:
        x,y=fdom(a),fdom(b)
        if ignore_thumb and ('Thumb' in x or 'Thumb' in y): continue
        fx=x.rstrip('1234'); fy=y.rstrip('1234')
        if fx==fy or (x=='' and y.endswith('1')) or (y=='' and x.endswith('1')): cre+=1
        else: non+=1
    return cre,non
cur={f:[75,95,55] for f in FG}
def pose(c): return fpose(side,{f:tuple(v) for f,v in c.items()},thumb)
t0=time.time(); log=[]
for sweep in range(2):
    for f in FG:
        best=None
        for a,b,c in itertools.product(range(60,106,15),range(70,116,15),range(30,81,25)):
            cc=dict(cur); cc[f]=[a,b,c]; X=m.skin(pose(cc))
            n,pr=tri_intersections(X,F,S['HF'],m.weld); new=sorted({tuple(sorted(p)) for p in pr.tolist()}-S['k0']); cre,non=classify(new)
            g=signed_dist(X[S['DIST'][f]],X,F,S['CF'][f],radius=0.05); gap=float(np.nanmin(np.abs(g))*1000) if np.isfinite(g).any() else 999
            sc=(non, max(gap,0.8), cre)
            if best is None or sc<best[0]: best=(sc,[a,b,c],round(gap,2),cre,non)
        cur[f]=best[1]; print(sweep,f,best,round(time.time()-t0),flush=True)
json.dump({'pose':cur},open(outp,'w')); print('FINAL',cur)
