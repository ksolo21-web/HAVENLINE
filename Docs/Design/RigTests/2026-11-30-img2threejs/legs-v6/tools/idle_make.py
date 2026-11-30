"""Idle cycle for Coat A (Loom, 2026-11-30). Built on the walk GLB's skeleton/mesh; replaces its single clip with 'idle'.
Upper body = per-bone mean of the authored walk cycle (natural arms-down neutral), plus breathing (spine/shoulders),
slow weight shift (hips sway) and a small head drift. Legs: feet planted on fixed world targets (rest stance, flat), knees
soft (KNEE deg at centre, varies with the sway), solved per frame by two-bone IK with the knee pointing forward.
usage: idle_make.py walk.glb out.glb report.json  env KNEE (deg, 9) PERIOD (s, 4.0) SWAY (m, 0.012) FPS (30)"""
import sys,os,json,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); sys.path.insert(1,'/workspace/c1-rig-test'); from skin import M
from scipy.spatial.transform import Rotation as R
from pygltflib import BufferView,Accessor,AnimationSampler,Animation,AnimationChannel,AnimationChannelTarget
src,dst,rep=sys.argv[1:4]
KNEE=float(os.environ.get('KNEE',9)); PER=float(os.environ.get('PERIOD',4.0)); SWAY=float(os.environ.get('SWAY',0.012)); FPS=float(os.environ.get('FPS',30))
m=M(src); g=m.g; an=g.animations[0]; dur=m.duration(0)
nid={n.name.replace('mixamorig:',''):i for i,n in enumerate(g.nodes) if n.name}
S=['Left','Right']; HIP=nid['Hips']; LEG=set(nid[s+b] for s in S for b in ('UpLeg','Leg','Foot','ToeBase','Toe_End'))
# mean authored pose over the walk cycle
samp=[m.anim_ov(0,t) for t in np.linspace(0,dur,60,endpoint=False)]
base={}
for node in samp[0]:
    d={}
    if 'r' in samp[0][node]:
        Q=np.array([s_[node]['r'] for s_ in samp]); Q[(Q@Q[0])<0]*=-1; q=Q.mean(0); d['r']=q/np.linalg.norm(q)
    if 't' in samp[0][node]: d['t']=np.array([s_[node]['t'] for s_ in samp]).mean(0)
    base[node]=d
for n_ in LEG: base[n_]['r']=np.array(g.nodes[n_].rotation or [0,0,0,1],float)   # legs from the straight rest
def W(ov,name,c): return m.world(nid[name],ov,c)
base[HIP]['t']=np.array(g.nodes[HIP].translation or [0,0,0],float)   # rest-pose hips (standing on the ground)
c={}; Hrest=base[HIP]['t'].copy()
rest_ov={k:dict(v) for k,v in base.items()}
U0={s:W(rest_ov,s+'UpLeg',c)[:3,3] for s in S}; A0={s:W(rest_ov,s+'Foot',c)[:3,3] for s in S}; RF0={s:W(rest_ov,s+'Foot',c)[:3,:3] for s in S}
K0={s:W(rest_ov,s+'Leg',c)[:3,3] for s in S}
a={s:float(np.linalg.norm(K0[s]-U0[s])) for s in S}; b={s:float(np.linalg.norm(A0[s]-K0[s])) for s in S}
def dist_for(s,k): return np.sqrt(a[s]**2+b[s]**2+2*a[s]*b[s]*np.cos(np.radians(k)))
# planted ankle targets: under the hips, rest stance width, on the ground (min authored ankle height in the walk)
Amin={s:A0[s][1] for s in S}   # per side rest ankle height (the rig's ankles sit ~1 cm apart in height; soles are on the ground at rest)
G={s:np.array([A0[s][0],Amin[s],U0[s][2]+0.01]) for s in S}
Hpar_R=m.world(m.parent[HIP],None,{})[:3,:3] if HIP in m.parent else np.eye(3)
# hips height for the target knee: solve drop so |U-G| = dist_for(KNEE) (mean of both legs)
drops=[]
for s in S:
    dh=np.linalg.norm((U0[s]-G[s])[[0,2]]); drops.append((U0[s][1]-G[s][1])-np.sqrt(dist_for(s,KNEE)**2-dh**2))
drop0=float(np.mean(drops))
def rot_between(x,y):
    x=x/np.linalg.norm(x); y=y/np.linalg.norm(y); ax=np.cross(x,y); sn=np.linalg.norm(ax); cs=x@y
    return np.eye(3) if sn<1e-9 else R.from_rotvec(ax/sn*np.arctan2(sn,cs)).as_matrix()
def nrm(Mx): return Mx/np.linalg.norm(Mx,axis=0,keepdims=True)
NF=int(round(PER*FPS)); T=np.arange(NF)/FPS
chan={}   # node -> {'r':[], 't':[]}
mods={'Spine1':('x',1.0,0.0),'Spine2':('x',1.2,0.0),'LeftShoulder':('z',1.5,0.0),'RightShoulder':('z',-1.5,0.0),'Neck':('x',-0.8,0.0),'Head':('y',2.0,0.25),
      'LeftArm':('x',1.5,0.5),'RightArm':('x',1.5,0.0)}
knees={s:[] for s in S}
for k,t in enumerate(T):
    ph=2*np.pi*t/PER; br=np.sin(2*ph)   # two breaths per weight-shift cycle
    ov={n_:dict(v) for n_,v in base.items()}
    for bn,(ax,amp,off) in mods.items():
        if bn in nid and nid[bn] in ov and 'r' in ov[nid[bn]]:
            amp_t=amp*(np.sin(ph+off*2*np.pi) if bn in ('Head',) else br)
            ov[nid[bn]]['r']=(R.from_quat(ov[nid[bn]]['r'])*R.from_euler(ax,amp_t,degrees=True)).as_quat()
    dw=np.array([SWAY*np.sin(ph),-drop0-0.002*(1+br)/2,0.0])
    ov[HIP]['t']=Hrest+np.linalg.solve(Hpar_R,dw)
    c={}; HR=nrm(W(ov,'Hips',c)[:3,:3])
    for s in S:
        U=W(ov,s+'UpLeg',c)[:3,3]; K=W(ov,s+'Leg',c)[:3,3]; Ao=W(ov,s+'Foot',c)[:3,3]
        RU=nrm(W(ov,s+'UpLeg',c)[:3,:3]); RL=nrm(W(ov,s+'Leg',c)[:3,:3])
        d=np.linalg.norm(G[s]-U); d=min(d,dist_for(s,1.0)); e=(G[s]-U)/np.linalg.norm(G[s]-U); Gs=U+e*d
        al=np.arccos(np.clip((a[s]**2+d**2-b[s]**2)/(2*a[s]*d),-1,1)); pole=np.array([0,0,1.0]); pv=pole-e*(pole@e); pv/=np.linalg.norm(pv)
        Kn=U+a[s]*(np.cos(al)*e+np.sin(al)*pv)
        Q1=rot_between(K-U,Kn-U); Q2=rot_between(Q1@(Ao-K),Gs-Kn); RUn=Q1@RU; RLn=Q2@Q1@RL
        ov[nid[s+'UpLeg']]['r']=R.from_matrix(HR.T@RUn).as_quat(); ov[nid[s+'Leg']]['r']=R.from_matrix(RUn.T@RLn).as_quat()
        ov[nid[s+'Foot']]['r']=R.from_matrix(RLn.T@nrm(RF0[s])).as_quat()
        x=(U-Kn)/a[s]; y=(Gs-Kn)/b[s]; knees[s].append(180-np.degrees(np.arccos(np.clip(x@y,-1,1))))
    for n_,v in ov.items():
        for key in ('r','t'):
            if key in v: chan.setdefault(n_,{}).setdefault(key,[]).append(np.array(v[key],float))
blob=bytearray(m.blob)
def add(arr,typ,mn=None,mx=None):
    while len(blob)%4: blob.append(0)
    data=np.ascontiguousarray(arr,dtype=np.float32).tobytes(); off=len(blob); blob.extend(data)
    g.bufferViews.append(BufferView(buffer=0,byteOffset=off,byteLength=len(data)))
    g.accessors.append(Accessor(bufferView=len(g.bufferViews)-1,componentType=5126,count=len(arr),type=typ,min=mn,max=mx)); return len(g.accessors)-1
times=np.r_[T,PER].astype(np.float32); tin=add(times,'SCALAR',[0.0],[float(PER)])
samplers=[]; channels=[]
for n_,d in chan.items():
    for key,path in (('r','rotation'),('t','translation')):
        if key not in d: continue
        v=np.array(d[key]); v=np.r_[v,v[:1]]
        if key=='r':
            for i in range(1,len(v)):
                if v[i]@v[i-1]<0: v[i]=-v[i]
        samplers.append(AnimationSampler(input=tin,output=add(v,'VEC4' if key=='r' else 'VEC3'),interpolation='LINEAR'))
        channels.append(AnimationChannel(sampler=len(samplers)-1,target=AnimationChannelTarget(node=n_,path=path)))
g.animations=[Animation(name='idle',samplers=samplers,channels=channels)]
while len(blob)%4: blob.append(0)
g.buffers[0].byteLength=len(blob); g.set_binary_blob(bytes(blob)); g.save_binary(dst)
info={'period_s':PER,'fps':FPS,'knee_centre_deg':KNEE,'hip_sway_m':SWAY,'hip_drop_mm':round(drop0*1000,1),
      'knee_flex_deg':{s:[round(float(min(knees[s])),1),round(float(max(knees[s])),1)] for s in S},'feet':'planted on fixed world targets (0 mm slip by construction)'}
json.dump(info,open(rep,'w'),indent=1); print(json.dumps(info))
