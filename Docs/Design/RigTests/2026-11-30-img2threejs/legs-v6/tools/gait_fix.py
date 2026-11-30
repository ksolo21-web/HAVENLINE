"""Gait fix for Coat A walk/run clips (Loom, 2026-11-30). Rewrites only the Hips translation and <S>UpLeg/<S>Leg/<S>Foot
rotation channels; every other channel is the source clip unchanged.
1. Foot plant: in each contact phase the ground-contact point (ankle while the heel is down, then the toe) is held fixed
   in world space for a root moving at the clip's native stride speed v (median backward speed of the planted foot).
   Horizontal correction only; the authored heel-toe roll (vertical) is kept. Feathered over FEATHER frames.
2. Stance knee floor: the hips are lowered (smoothly) wherever the planted leg would be straighter than KMIN.
3. Swing knee remap (optional): flex above K0 is compressed so the recovery peak is KPEAK.
4. Two-bone IK (thigh, shin) to the target with the knee kept in its authored plane (pole = authored knee);
   the foot keeps its authored world orientation.
usage: gait_fix.py in.glb out.glb report.json   env KMIN KPEAK(0=off) K0 FPS FEATHER CONTACT_MM"""
import sys,os,json,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); sys.path.insert(1,'/workspace/c1-rig-test'); from skin import M
from scipy.spatial.transform import Rotation as R
from scipy.ndimage import maximum_filter1d,gaussian_filter1d
from pygltflib import BufferView,Accessor,AnimationSampler
src,dst,rep=sys.argv[1:4]
KMIN=float(os.environ.get('KMIN',8)); KPEAK=float(os.environ.get('KPEAK',0)); K0=float(os.environ.get('K0',80))
FPS=float(os.environ.get('FPS',60)); FE=int(os.environ.get('FEATHER',4)); CT=float(os.environ.get('CONTACT_MM',20))/1000
m=M(src); g=m.g; an=g.animations[0]; dur=m.duration(0); NF=int(round(dur*FPS)); T=np.arange(NF)*dur/NF
nid={n.name.replace('mixamorig:',''):i for i,n in enumerate(g.nodes) if n.name}
S=['Left','Right']; HIP=nid['Hips']
F=[]
for t in T:
    ov=m.anim_ov(0,t); c={}; f={'ov':ov,'H':m.world(HIP,ov,c)}
    for s in S:
        for bn in ('UpLeg','Leg','Foot','ToeBase'): f[s+bn]=m.world(nid[s+bn],ov,c)
    F.append(f)
pos=lambda k,n: F[k][n][:3,3]
a={s:float(np.linalg.norm(pos(0,s+'Leg')-pos(0,s+'UpLeg'))) for s in S}; b={s:float(np.linalg.norm(pos(0,s+'Foot')-pos(0,s+'Leg'))) for s in S}
def flex(U,K,A): x=(U-K)/np.linalg.norm(U-K); y=(A-K)/np.linalg.norm(A-K); return 180-np.degrees(np.arccos(np.clip(x@y,-1,1)))
def dist_for(s,k): return np.sqrt(a[s]**2+b[s]**2+2*a[s]*b[s]*np.cos(np.radians(k)))
info={'src':os.path.basename(src),'duration_s':round(dur,4),'fps':FPS,'KMIN':KMIN,'KPEAK':KPEAK,'K0':K0,'feather_frames':FE,'contact_mm':CT*1000}
A={s:np.array([pos(k,s+'Foot') for k in range(NF)]) for s in S}; TT={s:np.array([pos(k,s+'ToeBase') for k in range(NF)]) for s in S}
hA={s:A[s][:,1]-A[s][:,1].min() for s in S}; hT={s:TT[s][:,1]-TT[s][:,1].min() for s in S}
con0={s:np.minimum(hA[s],hT[s])<CT for s in S}
EXT=int(os.environ.get('EXT',1))   # hold the plant EXT keys beyond the threshold window so in-between samples stay planted
con={s:np.convolve(np.r_[con0[s][-EXT:],con0[s],con0[s][:EXT]].astype(int),np.ones(2*EXT+1,int),'valid')>0 if EXT else con0[s] for s in S}
cA={s:~((hT[s]<0.008)&(hA[s]>hT[s]+0.003)) for s in S}   # contact point = ankle (heel) until the toe is down (<8 mm) and the heel has lifted above it (+3 mm)
sp=[]
for s in S:
    ref=np.where(cA[s][:,None],A[s],TT[s]); vz=-np.gradient(np.r_[ref[-1:,2],ref[:,2],ref[:1,2]],dur/NF)[1:-1]
    same=np.r_[True,cA[s][1:]==cA[s][:-1]]; sp+=list(vz[con[s]&same])
v=float(np.median(sp)); info['native_stride_speed_mps']=round(v,4)
delta={}; W={}
for s in S:
    c=con[s]; d=np.zeros((NF,3)); starts=[k for k in range(NF) if c[k] and not c[k-1]]
    for st in starts:
        idx=[st]
        while c[(idx[-1]+1)%NF] and len(idx)<NF: idx.append((idx[-1]+1)%NF)
        tt=np.array([T[k]+(dur if k<st else 0) for k in idx])
        anchor=None; prev=None; seg=[]
        for k,t in zip(idx,tt):
            isA=bool(cA[s][k]); p=(A[s] if isA else TT[s])[k]+np.array([0,0,v*t])
            if anchor is None: anchor=p.copy()
            elif isA!=prev: anchor=p+seg[-1]
            dd=anchor-p; dd[1]=0; seg.append(dd); prev=isA
        seg=np.array(seg); seg-=(seg.max(0)+seg.min(0))/2
        for k,dd in zip(idx,seg): d[k]=dd
    w=c.astype(float)
    ends=[k for k in range(NF) if c[k] and not c[(k+1)%NF]]
    for st in starts:
        for j in range(1,FE+1):
            k=(st-j)%NF; ww=1-j/(FE+1)
            if not c[k] and ww>w[k]: w[k]=ww; d[k]=d[st]
    for en in ends:
        for j in range(1,FE+1):
            k=(en+j)%NF; ww=1-j/(FE+1)
            if not c[k] and ww>w[k]: w[k]=ww; d[k]=d[en]
    delta[s]=d; W[s]=w
drop=np.zeros(NF)
for s in S:
    dmax=dist_for(s,KMIN)
    for k in range(NF):
        if W[s][k]<=0: continue
        U=pos(k,s+'UpLeg'); G=A[s][k]+delta[s][k]; dh=np.linalg.norm((U-G)[[0,2]]); dy=U[1]-G[1]
        if dmax>dh: drop[k]=max(drop[k],(dy-np.sqrt(dmax**2-dh**2))*W[s][k])
drop=np.clip(drop,0,None); drop=gaussian_filter1d(maximum_filter1d(drop,size=7,mode='wrap'),sigma=3,mode='wrap')
info['hip_drop_mm']={'max':round(float(drop.max())*1000,1),'mean':round(float(drop.mean())*1000,1)}
def rot_between(x,y):
    x=x/np.linalg.norm(x); y=y/np.linalg.norm(y); ax=np.cross(x,y); sn=np.linalg.norm(ax); cs=x@y
    if sn<1e-9: return np.eye(3)
    return R.from_rotvec(ax/sn*np.arctan2(sn,cs)).as_matrix()
peak={s:max(flex(pos(k,s+'UpLeg'),pos(k,s+'Leg'),A[s][k]) for k in range(NF)) for s in S}
def remap(s,kf):
    if KPEAK<=0 or kf<=K0 or peak[s]<=KPEAK: return kf
    return K0+(kf-K0)*(KPEAK-K0)/(peak[s]-K0)
def nrm(Mx): return Mx/np.linalg.norm(Mx,axis=0,keepdims=True)
out={'Hips_t':[],**{s+bn:[] for s in S for bn in ('UpLeg','Leg','Foot')}}
Hpar_R=m.world(m.parent[HIP],None,{})[:3,:3] if HIP in m.parent else np.eye(3)
for k in range(NF):
    f=F[k]; ov=f['ov']; ht=np.array(ov.get(HIP,{}).get('t',g.nodes[HIP].translation),float)
    out['Hips_t'].append(ht+np.linalg.solve(Hpar_R,np.array([0,-drop[k],0])))
    HR=f['H'][:3,:3]; dv=np.array([0,drop[k],0])
    for s in S:
        U=pos(k,s+'UpLeg')-dv; K=pos(k,s+'Leg')-dv; Ao=A[s][k]-dv
        kf=flex(U,K,Ao); e0=(Ao-U)/np.linalg.norm(Ao-U); Gsw=U+e0*dist_for(s,remap(s,kf)); Gst=A[s][k]+delta[s][k]
        G=W[s][k]*Gst+(1-W[s][k])*Gsw
        d=float(np.clip(np.linalg.norm(G-U),abs(a[s]-b[s])+1e-4,dist_for(s,0.5))); e=(G-U)/np.linalg.norm(G-U); G=U+e*d
        al=np.arccos(np.clip((a[s]**2+d**2-b[s]**2)/(2*a[s]*d),-1,1)); pv=(K-U)-e*((K-U)@e); pv/=np.linalg.norm(pv)
        Kn=U+a[s]*(np.cos(al)*e+np.sin(al)*pv)
        RU=nrm(f[s+'UpLeg'][:3,:3]); RL=nrm(f[s+'Leg'][:3,:3]); RF=nrm(f[s+'Foot'][:3,:3])
        Q1=rot_between(K-U,Kn-U); Q2=rot_between(Q1@(Ao-K),G-Kn); RUn=Q1@RU; RLn=Q2@Q1@RL
        out[s+'UpLeg'].append(R.from_matrix(nrm(HR).T@RUn).as_quat()); out[s+'Leg'].append(R.from_matrix(RUn.T@RLn).as_quat()); out[s+'Foot'].append(R.from_matrix(RLn.T@RF).as_quat())
times=np.r_[T,dur].astype(np.float32); blob=bytearray(m.blob)
def add(arr,typ,mn=None,mx=None):
    while len(blob)%4: blob.append(0)
    data=np.ascontiguousarray(arr,dtype=np.float32).tobytes(); off=len(blob); blob.extend(data)
    g.bufferViews.append(BufferView(buffer=0,byteOffset=off,byteLength=len(data)))
    g.accessors.append(Accessor(bufferView=len(g.bufferViews)-1,componentType=5126,count=len(arr),type=typ,min=mn,max=mx)); return len(g.accessors)-1
tin=add(times,'SCALAR',[float(times.min())],[float(times.max())])
for ch in an.channels:
    n=g.nodes[ch.target.node].name.replace('mixamorig:','')
    key='Hips_t' if (n=='Hips' and ch.target.path=='translation') else (n if (ch.target.path=='rotation' and n in out) else None)
    if key is None: continue
    vals=np.array(out[key]); vals=np.r_[vals,vals[:1]]
    if ch.target.path=='rotation':
        for i in range(1,len(vals)):
            if vals[i]@vals[i-1]<0: vals[i]=-vals[i]
    an.samplers.append(AnimationSampler(input=tin,output=add(vals,'VEC4' if ch.target.path=='rotation' else 'VEC3'),interpolation='LINEAR')); ch.sampler=len(an.samplers)-1
while len(blob)%4: blob.append(0)
g.buffers[0].byteLength=len(blob); g.set_binary_blob(bytes(blob)); g.save_binary(dst)
info['leg_lengths_m']={s:[round(a[s],4),round(b[s],4)] for s in S}; info['contact_frames']={s:int(con[s].sum()) for s in S}
info['max_plant_correction_mm']={s:round(float(np.linalg.norm(delta[s],axis=1).max())*1000,1) for s in S}
json.dump(info,open(rep,'w'),indent=1); print(json.dumps(info))
