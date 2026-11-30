"""[v5b] CRATE carry only (Compass ruling 2026-11-30 12:48: crate top = MEASURED chin - 0.06 m; crate face >= 5 cm in front of the chest;
palms on the end walls at mid-height, elbows bent, forearms roughly level). Axe pose/props are left untouched. Derived from ik_props_v5.py.
[v5] Two-handed AXE grip and CRATE carry poses for the game-camera evidence (Loom). Arms are posed by numeric IK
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
import os
m=load(os.environ.get('MODEL',H+'mobile/c1_coatA_mobile_rigged.glb'))
poses=json.load(open(H+'work/poses.json')); handle=json.load(open(H+'work/handle_axe_thin.json'))  # thin-grip axe variant, r 19 mm at the grip bands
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

props=json.load(open(H+'work/props_v5.json')); rep={'model':os.environ.get('MODEL')}
rng=np.random.default_rng(1)
# ---------- crate (station_kit cargo_crate.glb x0.418848, 40.0 x 20.5 x 29.5 cm; top just below the measured chin) ----------
SC=0.418848; RAW_MIN=np.array([-0.4775,-0.0005,-0.352]); RAW_MAX=np.array([0.4775,0.4875,0.352])
half=(RAW_MAX-RAW_MIN)/2*SC
CHIN=float(os.environ.get('CHIN','1.565')); GAP=float(os.environ.get('CHIN_GAP','0.06')); CLEAR=float(os.environ.get('CLEAR','0.05'))
top=float(os.environ.get('TOP',CHIN-GAP))   # Compass ruling 12:48: top = measured chin - 0.06 m
_b=m.P[(m.P[:,1]>top-2*half[1])&(m.P[:,1]<top)&(np.abs(m.P[:,0])<0.2)]; chest_front=float(_b[:,2].max())
crate_c=np.array([0.0,top-half[1],chest_front+CLEAR+half[2]])
carry=dict({f'{s}Hand{f}{k}':[['x',v]] for s in SIDES for f in FING[:4] for k,v in zip((1,2,3),(5,5,5))})
carry.update({f'{s}HandThumb{k}':[['x',v]] for s in SIDES for k,v in zip((2,3),(0,5))})
carry['LeftHandThumb1']=[['x',-10],['y',0],['z',40]]; carry['RightHandThumb1']=[['x',-10],['y',20],['z',-20]]   # thumb laid back out of the palm plane: searched for least palmar protrusion (25 -> 12-13 mm) with no hand self-intersection
carry['LeftHandThumb2']=[['x',10]]; carry['RightHandThumb2']=[['x',10]]
pc={}; pn={}; pf={}; FDIR=np.array([0,0.35,1.0]); FDIR/=np.linalg.norm(FDIR)   # fingers forward and a little up along the end wall
for s in SIDES:
    hv=np.where(hand_mask(m,s,0)&(m.dom==m.nm.index(f'{s}Hand')))[0]
    Q=m.P[hv]; low=Q[Q[:,1]<np.percentile(Q[:,1],15)]          # palm skin (T-pose palms face -y)
    pc[s]=np.linalg.inv(rest[s])@np.r_[low.mean(0),1]; pn[s]=np.linalg.inv(rest[s])[:3,:3]@np.array([0,-1.0,0])
    fd=m.jw[f'{s}HandMiddle1']-m.jw[f'{s}Hand']; fd[1]=0; fd/=np.linalg.norm(fd); pf[s]=np.linalg.inv(rest[s])[:3,:3]@fd
XW=None
FL=float(os.environ.get('FL','20')); PZ=float(os.environ.get('PZ','0')); FIN=float(os.environ.get('FIN','25')); FWT=float(os.environ.get('FWT','40'))
def solve_crate(off):
    def cost(x):
        p=mk(x,carry); c=0
        for i,(s,sg) in enumerate((('Left',1),('Right',-1))):
            Hm=fk(s,x[9*i:9*i+9].reshape(3,3)); pt=(Hm@pc[s])[:3]; nn=Hm[:3,:3]@pn[s]
            tgt=crate_c+np.array([sg*(half[0]+off[s]),0.0,PZ])   # PZ<0: palm on the rear part of the end wall so the sleeve cuff sits behind the crate
            ff=Hm[:3,:3]@pf[s]; ff=ff/np.linalg.norm(ff)
            c+=300*np.sum((pt-tgt)**2)+10*np.sum((nn-np.array([-sg,0,0]))**2)+3*np.sum((ff-FDIR)**2)
            M_=_par[s].copy(); t,r,sc_=_loc[f'{s}Arm']; L=np.eye(4); L[:3,:3]=(r*Rot.from_euler('XYZ',x[9*i:9*i+3],degrees=True)).as_matrix()*sc_; L[:3,3]=t; M_=M_@L
            el=(M_@np.r_[_loc[f'{s}ForeArm'][0],1])[:3]; fa=Hm[:3,3]-el; fa/=np.linalg.norm(fa)
            c+=FL*fa[1]**2   # forearm roughly level
            c+=FWT*max(0,np.sin(np.radians(FIN))-(-sg*fa[0]))**2   # elbow outboard of the end wall so the sleeve cuff clears the crate
        return c+200*elbow_pen(p,x)+1e-6*np.sum(x**2)
    global XW
    b=None
    starts=[XW] if XW is not None else [rng.normal(0,35,18) for _ in range(6)]
    for x0 in starts:
        r=minimize(cost,x0,method='Powell',options={'maxiter':8000,'xtol':1e-4,'ftol':1e-9})
        if b is None or r.fun<b.fun: b=r
    XW=b.x; return b
def crate_metrics(pose):
    X=skin(m,pose); out={}
    for s in SIDES:
        hv=hand_mask(m,s,0); q=np.abs(X[hv]-crate_c)-half; sd=q.max(1)   # signed distance to the box (<0 inside)
        palm=(m.dom[hv]==m.nm.index(f'{s}Hand'))
        out[s]={'pen_max_mm':round(float(max(0,-sd.min())*1000),2),'verts_inside_gt1mm':int((sd<-0.001).sum()),
                'palm_contact_verts_within_4mm':int(((sd>-0.001)&(sd<0.004)&palm).sum()),'hand_contact_verts_within_4mm':int(((sd>-0.001)&(sd<0.004)).sum())}
    return out
off={'Left':0.004,'Right':0.004}; hist=[]
for it in range(int(os.environ.get('CRATE_IT','10'))):
    b=solve_crate(off); pcr=mk(b.x,carry); cm=crate_metrics(pcr); hist.append({'off_mm':{k:round(v*1000,1) for k,v in off.items()},'m':cm,'cost':float(b.fun)}); print('crate it',it,hist[-1],flush=True)
    done=True
    for s in SIDES:
        if cm[s]['pen_max_mm']>1.0: off[s]+=cm[s]['pen_max_mm']/1000*0.9; done=False
        elif cm[s]['palm_contact_verts_within_4mm']==0: off[s]-=0.0015; done=False
    if done: break
# mesh-aware settle: small extra rotation of each Hand bone so the palm skin sits on the end wall (0-4 mm) with no vertex inside
from scipy.optimize import minimize as _mn
for s_ in SIDES:
    hv=np.where(hand_mask(m,s_,0))[0]; palm=m.dom[hv]==m.nm.index(f'{s_}Hand'); base=[list(r_) for r_ in pcr[f'{s_}Hand']]
    def setp(d):
        q=dict(pcr); q[f'{s_}Hand']=[[a_[0],a_[1]+float(d[i])] for i,a_ in enumerate(base)]; return q
    def f_(d):
        Y=skin_subset(m,setp(d),hv); sd=(np.abs(Y-crate_c)-half).max(1)
        return 1e5*np.sum(np.clip(-sd-0.0005,0,None)**2)+1e3*(max(0,np.sort(sd[palm])[min(5,palm.sum()-1)]-0.002))**2+1e-6*np.sum(np.asarray(d)**2)
    r_=_mn(f_,np.zeros(3),method='Nelder-Mead',options={'xatol':0.05,'fatol':1e-10,'maxiter':600})
    pcr=setp(r_.x); hist.append({'settle':s_,'hand_extra_deg':np.round(r_.x,2).tolist(),'f':float(r_.fun)})
cm=crate_metrics(pcr); hist.append({'after_settle':cm}); hist[-1]['m']=cm; print('settled',cm,flush=True)
poses['crate2h_v5b']=pcr
HLc=bw('LeftHand',pcr); Pw=np.eye(4); Pw[:3,:3]=np.eye(3)*SC; Pw[:3,3]=crate_c-np.array([0,half[1],0])-np.array([0,RAW_MIN[1]*SC,0])
props['crate']={'file':'res://crate_station_kit.glb','pose':'crate2h_v5b','bone':'LeftHand','rel':(np.linalg.inv(HLc)@Pw).tolist(),'scale':SC}
rep['crate']={'file':'HavenlineLevel1/assets/station_kit/cargo_crate.glb','scale':SC,'size_cm':(2*half*100).round(1).tolist(),'chin_y_m':CHIN,'top_y_m':round(top,4),'body_front_z_in_crate_band_m':round(chest_front,4),'chin_gap_m':round(CHIN-top,4),
              'centre_m':crate_c.round(4).tolist(),'bottom_y_m':round(top-2*half[1],4),'iterations':hist,'final':hist[-1]['m'],'finger_pose':'flat 5/5/5, thumb 5/5/5'}
json.dump(poses,open(H+'work/poses.json','w'),indent=1); json.dump(props,open(H+'work/props_v5.json','w'),indent=1)
json.dump(rep,open(H+'work/ik_crate_v5b_report.json','w'),indent=1); print(rep['crate']['final'])
