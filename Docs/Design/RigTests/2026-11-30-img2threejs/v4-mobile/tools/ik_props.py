"""Two-handed AXE grip and CRATE carry poses for the game-camera evidence (Loom). Arms are posed by numeric IK
(scipy) on the unchanged 66-bone skeleton; fingers use the v3 'grip' pose (axe) or a light 'carry' curl (crate).
Axe: both hands' handle frames (authored axe.glb handle, r 71 mm, open-hand grip 'grip_axe') lie on ONE line 16 cm apart (catalog grip_socket y-0.10 / second_hand_socket y-0.26), handle in front of the body.
Crate: cargo_crate.glb scaled to carry size (0.45 m wide, as carry_stack.gd scales carried pieces); palms on its sides.
Outputs work/poses.json entries axe2h / crate2h and work/props.json (prop transform relative to the LeftHand bone).
Reports hand-vs-prop penetration measured on the skinned mesh."""
import sys, json, numpy as np
sys.path.insert(0,'/workspace/c1-rig-test/handfix-loom/scripts')
from hflib import *
from scipy.optimize import minimize
from scipy.spatial.transform import Rotation as Rot
H='/workspace/c1-rig-test/handfix-loom/'
m=load(H+'mobile/c1_coatA_mobile_rigged.glb')
poses=json.load(open(H+'work/poses.json')); handle=json.load(open(H+'work/handle_axe.json'))  # axe handle r=71 mm (authored axe.glb)
inv0=np.linalg.inv(m.world(m.meshnode,None,{}))
def bw(name,pose):
    ov=pose_ov(m,pose); return inv0@m.world(m.J[m.nm.index(name)],ov,{})
# fast FK for the arm chain only (shoulder world is unchanged by the arm angles; fingers do not move the hand bone)
_par={s:inv0@m.world(m.parent[m.J[m.nm.index(f'{s}Arm')]],None,{}) for s in SIDES}
_loc={}
for s in SIDES:
    for b in (f'{s}Arm',f'{s}ForeArm',f'{s}Hand'):
        n=m.g.nodes[m.J[m.nm.index(b)]]; _loc[b]=(np.array(n.translation or [0,0,0]),Rot.from_quat(n.rotation or [0,0,0,1]),np.array(n.scale or [1,1,1]))
def fk(s,angles):
    M_=_par[s].copy()
    for b,a in zip((f'{s}Arm',f'{s}ForeArm',f'{s}Hand'),angles):
        t,r,sc_=_loc[b]; L=np.eye(4); L[:3,:3]=(r*Rot.from_euler('XYZ',a,degrees=True)).as_matrix()*sc_; L[:3,3]=t; M_=M_@L
    return M_
CH={s:[f'{s}Arm',f'{s}ForeArm',f'{s}Hand'] for s in SIDES}
def mk(x,base):
    p=dict(base); k=0
    for s in SIDES:
        for b in CH[s]: p[b]=[['x',float(x[k])],['y',float(x[k+1])],['z',float(x[k+2])]]; k+=3
    return p
rest={s:bw(f'{s}Hand',{}) for s in SIDES}
hc={s:np.linalg.inv(rest[s])@np.r_[handle[s]['c'],1] for s in SIDES}
ha={s:np.linalg.inv(rest[s])[:3,:3]@np.array(handle[s]['axis']) for s in SIDES}
def frames(x,base):
    p=mk(x,base); out={}
    for i,s in enumerate(SIDES):
        Hm=fk(s,x[9*i:9*i+9].reshape(3,3)); a=Hm[:3,:3]@ha[s]; out[s]=((Hm@hc[s])[:3],a/np.linalg.norm(a),Hm)
    return out,p
spine=bw('Spine1',{})[:3,3]
def elbow_pen(p,x=None):
    pen=0
    for i,s in enumerate(SIDES):
        e=(_par[s]@np.r_[0,0,0,1])[:3] if x is None else None
        M_=_par[s].copy(); t,r,sc_=_loc[f'{s}Arm']; L=np.eye(4); L[:3,:3]=(r*Rot.from_euler('XYZ',x[9*i:9*i+3],degrees=True)).as_matrix()*sc_; L[:3,3]=t; M_=M_@L
        t2=_loc[f'{s}ForeArm'][0]; e=(M_@np.r_[t2,1])[:3]; d=np.hypot(e[0]-spine[0],(e[2]-spine[2])*1.3)
        pen+=max(0,0.24-d)**2
    return pen
# ---------- axe ----------
def cost_axe(x):
    fr,p=frames(x,poses['grip_axe']); (cL,aL,_),(cR,aR,_)=fr['Left'],fr['Right']
    par=1-abs(aL@aR); d=cR-cL; along=d@aL; perp=d-along*aL
    mid=(cL+cR)/2; tgt=np.array([0.05,1.02,0.38])
    return 40*par+400*perp@perp+60*(abs(along)-0.16)**2+8*np.sum((mid-tgt)**2)+2*max(0,0.1-aL[1]*np.sign(aL[1]))**2+200*elbow_pen(p,x)+1e-6*np.sum(x**2)
best=None
rng=np.random.default_rng(1)
for trial in range(5):
    x0=rng.normal(0,35,18); x0[[0,9]]+=0
    r=minimize(cost_axe,x0,method='Powell',options={'maxiter':6000,'xtol':1e-3,'ftol':1e-7})
    if best is None or r.fun<best.fun: best=r
    print('axe trial',trial,round(r.fun,6),flush=True)
fr,pa=frames(best.x,poses['grip_axe']); (cL,aL,HL),(cR,aR,_)=fr['Left'],fr['Right']
lo,hi=(cL,cR) if cL[1]<cR[1] else (cR,cL); ax=(hi-lo)/np.linalg.norm(hi-lo)
rep={'axe':{'cost':float(best.fun),'hand_spacing_m':float(np.linalg.norm(cR-cL)),'axis_parallel_err_deg':float(np.degrees(np.arccos(min(1,abs(aL@aR))))),
     'right_offset_from_left_line_mm':float(np.linalg.norm((cR-cL)-((cR-cL)@aL)*aL)*1000)}}
poses['axe2h']=pa
# axe asset: handle axis is +y in its file (bbox y -0.44..0.27)
up=ax if ax[1]>0 else -ax
Rz=np.eye(3); yv=up; xv=np.cross(yv,np.array([0,0,1.0])); xv/=np.linalg.norm(xv); zv=np.cross(xv,yv)
Rm=np.c_[xv,yv,zv]; pos=lo-yv*(-0.26)  # lower hand on the catalog second_hand_socket (file y=-0.26)
Pw=np.eye(4); Pw[:3,:3]=Rm; Pw[:3,3]=pos
props={'axe':{'file':'res://axe.glb','pose':'axe2h','bone':'LeftHand','rel':(np.linalg.inv(HL)@Pw).tolist(),'scale':1.0}}
# ---------- crate ----------
CW=0.45; sc=CW/1.70; crate_c=np.array([0.0,1.02,0.36]); half=np.array([0.85*sc,0.49*sc,0.68*sc])
carry=dict({f'{s}Hand{f}{k}':[['x',v]] for s in SIDES for f in FING[:4] for k,v in zip((1,2,3),(15,20,12))})
carry.update({f'{s}HandThumb{k}':[['x',v]] for s in SIDES for k,v in zip((1,2,3),(5,10,10))})
pc={s:np.linalg.inv(rest[s])@np.r_[(m.jw[f'{s}Hand']+m.jw[f'{s}HandMiddle1'])/2+np.array([0,-0.022,0]),1] for s in SIDES}
pn={s:np.linalg.inv(rest[s])[:3,:3]@np.array([0,-1.0,0]) for s in SIDES}
def cost_crate(x):
    p=mk(x,carry); c=0
    for i,(s,sg) in enumerate((('Left',1),('Right',-1))):
        Hm=fk(s,x[9*i:9*i+9].reshape(3,3)); pt=(Hm@pc[s])[:3]; nn=Hm[:3,:3]@pn[s]
        tgt=crate_c+np.array([sg*(half[0]+0.004),0.02,0.0])
        c+=300*np.sum((pt-tgt)**2)+3*(1+nn@np.array([-sg,0,0]))**2*0+3*np.sum((nn-np.array([-sg,0,0]))**2)
    return c+200*elbow_pen(p,x)+1e-6*np.sum(x**2)
best=None
for trial in range(5):
    r=minimize(cost_crate,rng.normal(0,35,18),method='Powell',options={'maxiter':6000,'xtol':1e-3,'ftol':1e-7})
    if best is None or r.fun<best.fun: best=r
    print('crate trial',trial,round(r.fun,6),flush=True)
pcr=mk(best.x,carry); poses['crate2h']=pcr
HLc=bw('LeftHand',pcr); Pw=np.eye(4); Pw[:3,:3]=np.eye(3)*sc; Pw[:3,3]=crate_c-np.array([0,0.49*sc-0.03*sc,0])*1.0
Pw[:3,3]=crate_c-np.array([0,(0.95+(-0.03))/2*sc+(-0.03)*sc,0])
props['crate']={'file':'res://crate.glb','pose':'crate2h','bone':'LeftHand','rel':(np.linalg.inv(HLc)@Pw).tolist(),'scale':sc}
# ---------- penetration (skinned mobile mesh vs props) ----------
X=skin(m,pa); hm={s:hand_mask(m,s,0) for s in SIDES}
for s in SIDES:
    d=X[hm[s]]-pos; along=d@yv; rad=np.linalg.norm(d-np.outer(along,yv),axis=1); R_=0.071
    on=(along>-0.44)&(along<-0.04)  # handle part of the axe (file y -0.44..-0.04)
    rep['axe'][f'{s}_pen_max_mm']=round(float(max(0,(R_-rad[on]).max())*1000),2) if on.any() else 0
    rep['axe'][f'{s}_contact_verts_within_4mm']=int(((rad[on]>R_-0.001)&(rad[on]<R_+0.004)).sum())
X=skin(m,pcr)
for s in SIDES:
    Y=X[hand_mask(m,s,0)]; inb=(np.abs(Y[:,1]-crate_c[1])<half[1])&(np.abs(Y[:,2]-crate_c[2])<half[2])
    rep.setdefault('crate',{})[f'{s}_inner_x']=float(np.abs(Y[inb,0]).min()) if inb.any() else None
hx=min(v for k,v in rep['crate'].items() if k.endswith('inner_x') and v)-0.001; sc=2*hx/1.70; half=np.array([0.85*sc,0.49*sc,0.68*sc])
Pw=np.eye(4); Pw[:3,:3]=np.eye(3)*sc; Pw[:3,3]=crate_c-np.array([0,(0.95-0.03)/2*sc-0.03*sc*0,0])-np.array([0,0.03*sc*0,0])
props['crate']['rel']=(np.linalg.inv(HLc)@Pw).tolist(); props['crate']['scale']=sc
rep.setdefault('crate',{})
for s in SIDES:
    q=np.abs(X[hm[s]]-crate_c)-half; inside=(q<0).all(1)
    rep['crate'][f'{s}_pen_max_mm']=round(float((-q.max(1))[inside].max()*1000) if inside.any() else 0.0,2)
    rep['crate'][f'{s}_contact_verts_within_4mm']=int(((np.abs(q.max(1))<0.004)).sum())
rep['crate'].update({'scale':sc,'center':crate_c.tolist(),'half_extents_m':half.tolist(),'cost':float(best.fun)})
json.dump(poses,open(H+'work/poses.json','w'),indent=1); json.dump(props,open(H+'work/props.json','w'),indent=1)
json.dump(rep,open(H+'work/ik_props_report.json','w'),indent=1); print(json.dumps(rep,indent=1))
