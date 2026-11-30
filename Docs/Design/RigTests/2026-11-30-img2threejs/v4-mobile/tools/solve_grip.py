"""Solve a power grip around an axe/pickaxe handle (cylinder r=22 mm default; stylised 1.9 m character with 13 cm palms) per hand: for each finger choose MCP/PIP/DIP
(DIP=0.65*PIP) that maximises surface contact with <=1 mm penetration; thumb wraps the other side. Writes poses.json
(adds 'grip') and handle.json (cylinder in rest/mesh space, attached to the Hand bone)."""
import sys, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
W='/workspace/c1-rig-test/handfix-loom/work/'
path=sys.argv[1] if len(sys.argv)>1 else W+'after_rigged.glb'
m=load(path); R_=float(sys.argv[3]) if len(sys.argv)>3 else 0.022
poses=json.load(open(W+'poses_base.json'))
grip={}; handle={}; report={}
for side in SIDES:
    sg=1 if side=='Left' else -1
    fb={f:[m.nm.index(f'{side}Hand{f}{k}') for k in (1,2,3)] for f in FING}
    hv=np.where(hand_mask(m,side,0))[0]
    mcpx=np.mean([m.jw[f'{side}Hand{f}1'][0] for f in FING[:4]])
    nearm=hv[(np.abs(m.P[hv,0]-(mcpx+sg*0.01))<0.012)&(m.P[hv,2]<0.012)&(m.P[hv,2]>-0.1)]
    ypal=np.percentile(m.P[nearm,1],1)
    XOFF=float(sys.argv[2]) if len(sys.argv)>2 else 0.0
    c=np.array([mcpx+sg*XOFF,ypal-R_-0.001,-0.037]); ax=np.array([0,0,1.0])
    handle[side]={'c':c.tolist(),'axis':ax.tolist(),'r':R_,'len':0.30}
    pose={}
    for f in FING[:4]:
        idx=hv[np.isin(m.dom[hv],fb[f]+[m.nm.index(f'{side}Hand{f}4')])]
        best=None
        for a1 in range(0,100,5):
            for a2 in range(0,115,5):
                a3=round(0.65*a2)
                pz={f'{side}Hand{f}1':[['x',a1]],f'{side}Hand{f}2':[['x',a2]],f'{side}Hand{f}3':[['x',a3]]}
                X=skin_subset(m,pz,idx); d=X-c; rad=np.linalg.norm(d-np.outer(d@ax,ax),axis=1)
                pen=max(0,R_-rad.min()); contact=int(((rad>=R_-0.001)&(rad<R_+0.004)).sum())
                if pen<=0.001:
                    sc=(a1+a2+a3,contact)
                    if best is None or sc>best[0]: best=(sc,a1,a2,a3,pen)
        _,a1,a2,a3,pen=best; report[f'{side} {f}']={'mcp':a1,'pip':a2,'dip':a3,'contact_verts':best[0][1],'pen_mm':round(pen*1000,2)}
        pose[f'{side}Hand{f}1']=[['x',a1]]; pose[f'{side}Hand{f}2']=[['x',a2]]; pose[f'{side}Hand{f}3']=[['x',a3]]
    # thumb
    idx=hv[np.isin(m.dom[hv],fb['Thumb']+[m.nm.index(f'{side}HandThumb4')])]
    others=hv[np.isin(m.dom[hv],sum([fb[f] for f in FING[:4]],[]))]
    best=None
    for t1 in range(0,65,5):
        for t2 in range(0,65,5):
            for t3 in range(0,75,5):
                pz={f'{side}HandThumb1':[['x',t1]],f'{side}HandThumb2':[['x',t2]],f'{side}HandThumb3':[['x',t3]]}
                X=skin_subset(m,pz,idx); d=X-c; rad=np.linalg.norm(d-np.outer(d@ax,ax),axis=1)
                pen=max(0,R_-rad.min()); contact=int(((rad>=R_-0.001)&(rad<R_+0.004)).sum())
                if pen<=0.001:
                    sc=(min(contact,25),-(t1+t2+t3))
                    if best is None or sc>best[0]: best=(sc,t1,t2,t3,pen)
    _,t1,t2,t3,pen=best; report[f'{side} Thumb']={'t1':t1,'t2':t2,'t3':t3,'contact_verts':best[0][1],'pen_mm':round(pen*1000,2)}
    pose[f'{side}HandThumb1']=[['x',t1]]; pose[f'{side}HandThumb2']=[['x',t2]]; pose[f'{side}HandThumb3']=[['x',t3]]
    grip.update(pose)
poses['grip']=grip
poses['indexcurl']={f'{s}HandIndex{k}':[['x',a]] for s in SIDES for k,a in zip((1,2,3),(45,70,50))}
poses['alternate']={f'{s}Hand{f}{k}':[['x',a]] for s in SIDES for f in ('Index','Ring') for k,a in zip((1,2,3),(45,70,50))}
json.dump(poses,open(W+'poses.json','w'),indent=1); json.dump(handle,open(W+'handle.json','w'),indent=1)
json.dump(report,open(W+'grip_solve.json','w'),indent=1); print(json.dumps(report,indent=0)); print(handle)
