"""Square up finger flexion axes (Loom v5). After the PIP/DIP/tip joints were moved onto the finger centreline, each
finger bone's local x (the flexion axis used by every pose and by Godot) was no longer perpendicular to its segment
(|x.d| up to 0.44), so curling swept fingers sideways into their neighbours. For Finger1..3 of all four fingers this sets
the rest world frame to y'=segment direction, x'=old x with its along-bone part removed, z'=x' x y', stored as a local
correction C (q' = q*C) under "__rot__" in the rig-edits json; write_mobile.py compensates children and animation tracks.
usage: fix_axes.py <skeleton glb> <rig_edits.json>   (edits json updated in place)"""
import sys,os,json,numpy as np
MODE=os.environ.get('AXMODE','bone')
from pygltflib import GLTF2
from scipy.spatial.transform import Rotation as Rr
g=GLTF2().load(sys.argv[1]); E=json.load(open(sys.argv[2]))
idx={n.name:i for i,n in enumerate(g.nodes)}; par={}
for i,n in enumerate(g.nodes):
    for c in (n.children or []): par[c]=i
def local(i):
    n=g.nodes[i]; M=np.eye(4); M[:3,:3]=Rr.from_quat(n.rotation or [0,0,0,1]).as_matrix()@np.diag(n.scale or [1,1,1])
    M[:3,3]=E[n.name] if n.name in E else (n.translation or [0,0,0]); return M
def world(i): return world(par[i])@local(i) if i in par else local(i)
pre=[k for k in idx if k.endswith('LeftHandIndex1')][0].replace('LeftHandIndex1','')
rot={}; rep={}
for s in ('Left','Right'):
    for f in ('Index','Middle','Ring','Pinky'):
        for k in (1,2,3):
            b=f'{pre}{s}Hand{f}{k}'; c=f'{pre}{s}Hand{f}{k+1}'
            Wb=world(idx[b]); Wc=world(idx[c])
            S=np.linalg.norm(Wb[:3,:3],axis=0); Rw=Wb[:3,:3]/S
            d=Wc[:3,3]-Wb[:3,3]; d/=np.linalg.norm(d)
            x=Rw[:,0]
            if MODE=='lat':
                lat=world(idx[f'{pre}{s}HandPinky1'])[:3,3]-world(idx[f'{pre}{s}HandIndex1'])[:3,3]; lat/=np.linalg.norm(lat)
                if lat@x<0: lat=-lat
                x=lat
            xn=x-(x@d)*d; xn/=np.linalg.norm(xn); z=np.cross(xn,d)
            Rn=np.stack([xn,d,z],1); C=Rw.T@Rn
            rot[b]=Rr.from_matrix(C).as_quat().tolist(); rep[b]={'x_dot_dir_before':round(float(x@d),3),'y_dot_dir_before':round(float(Rw[:,1]@d),3),'correction_deg':round(float(np.degrees(Rr.from_matrix(C).magnitude())),2)}
E['__rot__']=rot; json.dump(E,open(sys.argv[2],'w'),indent=1)
json.dump(rep,open(sys.argv[2].replace('.json','_axes_report.json'),'w'),indent=1)
print('max correction deg',max(v['correction_deg'] for v in rep.values()))
