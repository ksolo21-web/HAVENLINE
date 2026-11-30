import sys,json,numpy as np,collections
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from chains import weld
m=load(sys.argv[1]); pose=sys.argv[2]
poses=json.load(open('/workspace/c1-rig-test/handfix-loom/work/poses.json'))
winv=weld(m.P,5e-6); X=skin(m,poses[pose])
dom=m.Jt[np.arange(len(m.P)),m.W.argmax(1)]
for s in SIDES:
    hm=hand_mask(m,s,0); faces=np.where(hm[m.F].all(1))[0]
    n,pp=tri_tri_intersections(X,m.F,winv,faces)
    c=collections.Counter()
    for a,b in pp:
        ba=m.nm[collections.Counter(dom[m.F[a]]).most_common(1)[0][0]].replace('mixamorig:','').replace(s+'Hand','')
        bb=m.nm[collections.Counter(dom[m.F[b]]).most_common(1)[0][0]].replace('mixamorig:','').replace(s+'Hand','')
        c[tuple(sorted((ba,bb)))]+=1
    print(s,n,c.most_common(14))
