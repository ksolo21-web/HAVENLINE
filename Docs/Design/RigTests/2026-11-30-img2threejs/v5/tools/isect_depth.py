import sys,json,numpy as np,collections
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from chains import weld
m=load(sys.argv[1]); pose=sys.argv[2]
poses=json.load(open('/workspace/c1-rig-test/handfix-loom/work/poses.json'))
winv=weld(m.P,5e-6); X=skin(m,poses[pose])
dom=m.Jt[np.arange(len(m.P)),m.W.argmax(1)]
def lab(f,s): return m.nm[collections.Counter(dom[m.F[f]]).most_common(1)[0][0]].replace('mixamorig:','').replace(s+'Hand','')
out={}
for s in SIDES:
    hm=hand_mask(m,s,0); faces=np.where(hm[m.F].all(1))[0]
    n,pp=tri_tri_intersections(X,m.F,winv,faces)
    dep=collections.defaultdict(list)
    for a,b in pp:
        la,lb=lab(a,s),lab(b,s)
        for p,q,lp,lq in ((a,b,la,lb),(b,a,lb,la)):
            t=X[m.F[p]]; nrm=np.cross(t[1]-t[0],t[2]-t[0]); nrm/=np.linalg.norm(nrm)+1e-12
            d=(X[m.F[q]]-t[0])@nrm; dep[tuple(sorted((la,lb)))].append(float(-d.min()*1000))
    out[s]={'|'.join(k):{'pairs':len(v)//2,'max_depth_mm':round(max(v),1),'median_mm':round(float(np.median(v)),1)} for k,v in sorted(dep.items(),key=lambda kv:-len(kv[1]))[:10]}
print(json.dumps(out,indent=0))
