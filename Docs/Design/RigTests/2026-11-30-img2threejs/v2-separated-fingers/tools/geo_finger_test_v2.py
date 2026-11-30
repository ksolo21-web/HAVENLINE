"""Finger isolation on v2 using membership transferred from the separated repaired mesh (true physical finger pieces, s>0.5)."""
import sys; sys.path.insert(0,'/workspace/c1-rig-test')
from skin import M
import numpy as np, json
from scipy.spatial.transform import Rotation as R
f=sys.argv[1]; m=M(f); nm=[n.replace('mixamorig:','') for n in m.names]
mb=np.load(sys.argv[3] if len(sys.argv)>3 else '/workspace/c1-rig-test/meshy2/membership_v2.npz'); FING=['Index','Middle','Ring','Pinky']
out={}
for si,side in enumerate(['Left','Right']):
    member={g:np.where((mb['lab']==gi)&(mb['side']==si)&mb['test'])[0] for gi,g in enumerate(FING)}
    for g in FING:
        ids=[nm.index(f'{side}Hand{g}{k}') for k in (1,2,3)]; best=None
        for ax in ('x','z'):
            ov={}
            for j in ids:
                node=m.J[j]; q=np.array(m.g.nodes[node].rotation or [0,0,0,1])
                ov[node]={'r':(R.from_quat(q)*R.from_euler(ax,60,degrees=True)).as_quat()}
            Xp=m.pose(ov); d=np.linalg.norm(Xp-m.P,axis=1); mv=d[member[g]].mean()
            if best is None or mv>best[0]: best=(mv,d)
        mv,d=best
        nb={h:round(float(np.percentile(d[member[h]],95))*1000,1) for h in FING if h!=g and len(member[h])}
        out[f'{side} {g}']={'own_mean_mm':round(float(mv)*1000,1),'neighbour_p95_mm':nb,'worst_neighbour_mm':max(nb.values())}
        print(side,g,out[f'{side} {g}'],flush=True)
json.dump(out,open(sys.argv[2],'w'),indent=1)
