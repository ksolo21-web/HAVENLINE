import sys; sys.path.insert(0,'.')
from skin import M
import numpy as np, collections
for f in ('meshy/walking.glb','meshy/running.glb'):
    a=M(f); nm=[n.replace('mixamorig:','') for n in a.names]
    dom=a.Jt[np.arange(len(a.P)),a.W.argmax(1)]
    E=np.vstack([a.F[:,[0,1]],a.F[:,[1,2]],a.F[:,[2,0]]]); E=np.unique(np.sort(E,1),axis=0)
    L0=np.linalg.norm(a.P[E[:,0]]-a.P[E[:,1]],axis=1)
    # rest pose of anim file is bind pose; compare to t=0 animated A/T pose? use frame-to-frame relative to bind
    c=collections.Counter(); worst=0
    for t in np.linspace(0,a.duration(0),24):
        X=a.pose(a.anim_ov(0,t)); r=np.linalg.norm(X[E[:,0]]-X[E[:,1]],axis=1)/np.maximum(L0,1e-7)
        bad=np.where(r>2.0)[0]; c.update(nm[dom[E[b,0]]] for b in bad)
    print(f, 'edges >2x by region (summed over 24 frames):', c.most_common(8))
