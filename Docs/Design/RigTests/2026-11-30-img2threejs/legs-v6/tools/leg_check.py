"""Leg / knee check for a rigged+animated GLB (Loom, 2026-11-30).
Per clip, sampled at N frames: knee flex angle (180 - angle between thigh UpLeg->Leg and shin Leg->Foot, joint world
positions), hip/ankle angles, foot (ToeBase/Foot) world positions, contact phases and foot slide.
Slide: clip is in place (root has no net forward travel), so the game moves the root at speed v. A planted foot must move
backward at exactly v in clip space. v is fitted as the median stance-foot backward speed; slide per contact phase =
max deviation (mm) of world-foot position (clip pos + v*t) from its position at phase start, ground plane only.
Contact = foot joint (ToeBase for push-off, Foot for heel) height within CONTACT_MM of its clip minimum.
usage: leg_check.py out.json glb [glb...]  env N (frames, 120), CONTACT_MM (20)"""
import sys,os,json,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); sys.path.insert(1,'/workspace/c1-rig-test')
from skin import M
N=int(os.environ.get('N',120)); CT=float(os.environ.get('CONTACT_MM',20))/1000
def jpos(m,ov):
    c={}; return {n.replace('mixamorig:',''):m.world(m.J[k],ov,c)[:3,3] for k,n in enumerate(m.names)}
def ang(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); return float(np.degrees(np.arccos(np.clip(a@b,-1,1))))
out={}
for p in sys.argv[2:]:
    m=M(p); res={}
    for ai,an in enumerate(m.g.animations):
        dur=m.duration(ai); T=np.arange(N)*dur/N; fr=[jpos(m,m.anim_ov(ai,t)) for t in T]
        r={'duration_s':round(dur,3),'frames':N}
        hips=np.array([f['Hips'] for f in fr]); r['hips_travel_m']=np.round(hips[-1]-hips[0],3).tolist(); r['hips_bob_mm']=round(float(np.ptp(hips[:,1]))*1000,1)
        # forward axis: character faces +Z in these clips (checked by toe-heel direction at rest)
        for s in ['Left','Right']:
            U=np.array([f[s+'UpLeg'] for f in fr]); K=np.array([f[s+'Leg'] for f in fr]); A=np.array([f[s+'Foot'] for f in fr]); Tz=np.array([f[s+'ToeBase'] for f in fr])
            knee=np.array([180-ang(U[i]-K[i],A[i]-K[i]) for i in range(N)])
            hip=np.array([ang(K[i]-U[i],np.array([0,-1,0.])) * np.sign((K[i]-U[i])[2]) for i in range(N)])
            # contact phases using toe height
            y=np.minimum(A[:,1],Tz[:,1]); c=y<y.min()+CT
            r[s]={'knee_flex_deg':{'min':round(float(knee.min()),1),'max':round(float(knee.max()),1),'curve':np.round(knee,1).tolist()},
                  'hip_flex_deg_range':[round(float(hip.min()),1),round(float(hip.max()),1)],
                  'contact_frac':round(float(c.mean()),3),'_c':c,'_A':A,'_T':Tz,'_knee':knee}
        # native stride speed: median backward speed of the planted contact point (ankle while the heel is down, else toe)
        sp=[]; CP={}
        for s in ['Left','Right']:
            A=r[s]['_A']; Tz=r[s]['_T']; hA=A[:,1]-A[:,1].min(); hT=Tz[:,1]-Tz[:,1].min(); c=np.minimum(hA,hT)<CT; cA=~((hT<0.008)&(hA>hT+0.003))
            ref=np.where(cA[:,None],A,Tz); vz=-np.gradient(np.r_[ref[-1:,2],ref[:,2],ref[:1,2]],dur/N)[1:-1]
            same=np.r_[True,cA[1:]==cA[:-1]]; sp+=list(vz[c&same]); CP[s]=(A,Tz,cA,c)
        vfit=float(np.median(sp)) if sp else 0.0; r['fitted_stride_speed_mps']=round(vfit,4)
        if os.environ.get('V'): vfit=float(os.environ['V'])
        r['native_stride_speed_mps']=round(vfit,4)
        for s in ['Left','Right']:
            A,Tz,cA,c=CP[s]; knee=r[s].pop('_knee')
            for kk in ('_A','_T','_c'): r[s].pop(kk)
            phases=[]
            starts=[k for k in range(N) if c[k] and not c[k-1]]
            for st in starts:
                idx=[st]
                while c[(idx[-1]+1)%N] and len(idx)<N: idx.append((idx[-1]+1)%N)
                tt=np.array([T[k]+(dur if k<st else 0) for k in idx])
                # slip = horizontal travel of the point that is on the ground, per sub-phase (heel-down, then toe)
                slips=[]; cur=[]; prev=None
                for k,t in zip(idx,tt):
                    isA=bool(cA[k]); pp=(A if isA else Tz)[k]+np.array([0,0,vfit*t])
                    if prev is not None and isA!=prev: slips.append(cur); cur=[]
                    cur.append(pp[[0,2]]); prev=isA
                slips.append(cur)
                sl=max(float(np.linalg.norm(np.array(q)-q[0],axis=1).max()) for q in slips)
                phases.append({'start_t':round(float(T[st]),3),'frames':len(idx),'contact_point_slip_mm':round(sl*1000,1),'knee_at_strike_deg':round(float(knee[st]),1),
                               'knee_in_stance_deg':[round(float(knee[idx].min()),1),round(float(knee[idx].max()),1)]})
            r[s]['contact_phases']=phases
            r[s]['max_slip_mm']=max([q['contact_point_slip_mm'] for q in phases],default=None)
            sw=~c; r[s]['swing_min_toe_clearance_mm']=round(float((np.minimum(A[sw,1],Tz[sw,1])-Tz[:,1].min()).min())*1000,1) if sw.any() else None
        res[an.name or f'anim{ai}']=r
        print(os.path.basename(p),'dur',r['duration_s'],'v',r['native_stride_speed_mps'],'hip bob mm',r['hips_bob_mm'],
              {s:{'knee min/max':(r[s]['knee_flex_deg']['min'],r[s]['knee_flex_deg']['max']),'slip mm':r[s]['max_slip_mm'],'strike':[q['knee_at_strike_deg'] for q in r[s]['contact_phases']],'stance':[q['knee_in_stance_deg'] for q in r[s]['contact_phases']],'clear':r[s]['swing_min_toe_clearance_mm']} for s in ['Left','Right']},flush=True)
    out[os.path.basename(p)]=res
json.dump(out,open(sys.argv[1],'w'),indent=1)
