#!/usr/bin/env python3
"""Offline procedural humanoid test motions with explicit foot contact intent.

No animation-quality claim is made here. The exported bytes require numerical,
full-cycle rendered, and independent review. In-place locomotion is paired with
forward-travel reference clips for testing world-space planted-foot slip.
"""
import argparse, json, sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R

def unit(v):
    v=np.asarray(v,float);return v/max(np.linalg.norm(v),1e-12)

def align(a,b):
    a,b=unit(a),unit(b);v=np.cross(a,b);d=float(a@b)
    if d < -.999999:
        axis=unit(np.cross(a,[0,1,0] if abs(a[1])<.9 else [1,0,0]));return R.from_rotvec(axis*np.pi)
    q=np.r_[v,1+d];return R.from_quat(q/np.linalg.norm(q))

def smooth(x):
    x=np.clip(x,0,1);return x*x*(3-2*x)

class Motion:
    def __init__(self,out):
        self.out=Path(out);self.rig=json.loads((self.out/'rig.json').read_text());self.js=self.rig['joints'];self.ids={j['name']:i for i,j in enumerate(self.js)}
        self.rest=np.array([j['rest_translation'] for j in self.js]);self.parents=[j['parent'] for j in self.js];self.local=self.rest.copy()
        for i,p in enumerate(self.parents):
            if p is not None:self.local[i]-=self.rest[p]
        self.data=np.load(self.out/'bind_mesh.npz');self.pos=self.data['original_positions'];self.floor=float(self.pos[:,1].min())
        self.sem=json.loads((self.out/'semantics.json').read_text());self.frames=self.sem['finger_rest_frames'];self.arr={};self.clips=[];self.contact={};self.reach=[]
        self.refine_feet()

    def refine_feet(self):
        """Keep each sole on its own ankle/forefoot. Preserve all seam identities."""
        p=self.pos;old=np.load(self.out/'weights.npz');js=old['joints'].copy();w=old['weights'].copy()
        dense=np.zeros((len(p),len(self.js)))
        np.add.at(dense,(np.arange(len(p))[:,None],js),w)
        changed=np.zeros(len(p),bool)
        for s,sg in [('L',1),('R',-1)]:
            mask=(p[:,0]*sg>0)&(p[:,1]<-.69)
            calf=self.ids['LowerLeg.'+s];foot=self.ids['Foot.'+s];toe=self.ids['Toe.'+s]
            footamount=1-smooth((p[:,1]+.825)/.11)
            toeamount=smooth((p[:,2]-.085)/.080)*(1-smooth((p[:,1]+.84)/.04))
            dense[mask]=0;dense[mask,calf]=1-footamount[mask];dense[mask,foot]=footamount[mask]*(1-toeamount[mask]);dense[mask,toe]=footamount[mask]*toeamount[mask];changed|=mask
        inds=np.argsort(dense,axis=1)[:,-4:][:,::-1];ww=np.take_along_axis(dense,inds,axis=1);ww/=ww.sum(1,keepdims=True)
        self.weight_dense=dense;np.savez_compressed(self.out/'weights.npz',joints=inds.astype(np.uint16),weights=ww.astype(np.float32))
        self.soles={}
        for s,sg in [('L',1),('R',-1)]:
            ix=np.flatnonzero((p[:,0]*sg>0)&(p[:,1]<-.90));self.soles[s]=(p[ix],dense[ix,self.ids['Toe.'+s]])
        (self.out/'foot-weight-refinement.json').write_text(json.dumps({'changed_rows':int(changed.sum()),'region':'Y < -0.69, separated by source X sign','purpose':'Sole ankle/weighted forefoot consistency with longitudinal shaft blending','source_unchanged':True},indent=2)+'\n')

    def reset(self):
        self.q=[R.identity() for _ in self.js];self.t=self.local.copy();self.wq=[None]*len(self.js);self.wp=[None]*len(self.js)

    def calc(self,i):
        p=self.parents[i]
        if self.wq[i] is None:
            if p is None:self.wq[i]=self.q[i];self.wp[i]=self.t[i]
            else:
                self.calc(p);self.wq[i]=self.wq[p]*self.q[i];self.wp[i]=self.wp[p]+self.wq[p].apply(self.t[i])
        return self.wp[i],self.wq[i]

    def clear(self): self.wq=[None]*len(self.js);self.wp=[None]*len(self.js)

    def global_q(self,name,q):
        i=self.ids[name];p=self.parents[i];parent=R.identity() if p is None else self.calc(p)[1];self.q[i]=parent.inv()*q;self.clear()

    def arm(self,side,phase,run):
        sg=1 if side=='L' else -1;a=self.ids['UpperArm.'+side];b=self.ids['Forearm.'+side];c=self.ids['Hand.'+side]
        swing=-(.50 if run else .31)*np.cos(2*np.pi*phase);abd=.45 if run else .43;flex=(1.12 if run else .36)+.06*np.sin(2*np.pi*phase)
        def direct(theta):return np.array([sg*np.sin(abd),-np.cos(abd)*np.cos(theta),np.cos(abd)*np.sin(theta)])
        qa=align(self.rest[b]-self.rest[a],direct(swing));qb=align(self.rest[c]-self.rest[b],direct(swing+flex))
        self.global_q('UpperArm.'+side,qa);self.global_q('Forearm.'+side,qb);self.global_q('Hand.'+side,qb)

    def leg(self,side,p,period,run):
        sg=1 if side=='L' else -1;d=.40 if run else .62;length=.60 if run else .48
        hip=self.ids['UpperLeg.'+side];knee=self.ids['LowerLeg.'+side];foot=self.ids['Foot.'+side];toe=self.ids['Toe.'+side]
        if p<d:
            u=p/d;z=length*(.5-u);elev=0
            heel=-(.045 if run else .15)*(1-smooth(u/.22))
            pitch=heel+(.58 if run else .48)*smooth((u-.65)/.35)
            toe_pitch=min(pitch,0)
        else:
            u=(p-d)/(1-d);m=-length*(1-d)/d
            z=(2*u**3-3*u**2+1)*(-length/2)+(u**3-2*u**2+u)*m+(-2*u**3+3*u**2)*(length/2)+(u**3-u**2)*m
            elev=(.21 if run else .115)*np.sin(np.pi*u)**2
            pitch=(.58 if run else .48)*(1-smooth(u/.38))-(.045 if run else .15)*smooth((u-.65)/.35)
            toe_pitch=pitch*(smooth(u/.2))
        rf=R.from_rotvec([pitch,0,0]);rt=R.from_rotvec([toe_pitch,0,0]);fv=self.rest[foot];tv=self.rest[toe]
        sole,tw=self.soles[side]
        rel=(1-tw[:,None])*rf.apply(sole-fv)+tw[:,None]*(rf.apply(tv-fv)+rt.apply(sole-tv))
        # The virtual ground contact path is prescribed at the forefoot pivot.
        # Ground Y is determined from the actual weighted sole, not a bone point.
        ankle_z=tv[2]+z-rf.apply(tv-fv)[2]
        if pitch<0:
            # Heel-down roll is anchored at the actual rear sole, not the ball.
            # Keeping the ball fixed while lowering the toe drags the heel.
            heel_pool=sole[sole[:,2]<fv[2]-.04]
            heel_rot=R.from_rotvec([-.15,0,0]).apply(heel_pool-fv)
            heel=heel_pool[np.argmin(heel_rot[:,1])]
            ankle_z=fv[2]+z-(rf.apply(heel-fv)-(heel-fv))[2]
        ankle=np.array([fv[0]+sg*.006,self.floor-float(rel[:,1].min())+elev+.0005,ankle_z])
        h,_=self.calc(hip);l1=np.linalg.norm(self.rest[knee]-self.rest[hip]);l2=np.linalg.norm(self.rest[foot]-self.rest[knee]);vec=ankle-h;dist=np.linalg.norm(vec)
        reach=dist-(l1+l2)
        if reach>0:self.reach.append({'side':side,'phase':float(p),'run':bool(run),'overreach':float(reach)})
        dist=np.clip(dist,abs(l1-l2)+1e-5,l1+l2-1e-5);u=unit(vec);pole=np.array([0,0,1.]);v=unit(pole-u*(pole@u));a=(l1*l1-l2*l2+dist*dist)/(2*dist);height=np.sqrt(max(l1*l1-a*a,0));k=h+u*a+v*height;actual=h+u*dist
        self.global_q('UpperLeg.'+side,align(self.rest[knee]-self.rest[hip],k-h));self.global_q('LowerLeg.'+side,align(self.rest[foot]-self.rest[knee],actual-k));self.global_q('Foot.'+side,rf);self.global_q('Toe.'+side,rt)
        return {'stance':p<d,'phase':float(p),'ankle_target':ankle.tolist(),'forefoot_z':float(tv[2]+z),'pitch':float(pitch),'toe_pitch':float(toe_pitch),'swing_clearance_intent':float(elev),'virtual_forward_speed':length/(d*period)}

    def curl(self,chain,amount,thumb=False):
        for k,name in enumerate(chain):
            axis=np.asarray(self.frames[name]['positive_flexion_axis_world'])
            angles=[.45,.48,.30] if not thumb else [.22,.40,.36]
            self.q[self.ids[name]]=R.from_rotvec(axis*angles[k]*amount)
        self.clear()

    def correctives(self):
        if 'SleeveSupport.L' not in self.ids:return
        # Small, explicit support translations give bulky garment/crease
        # surfaces clearance while retaining the original Meshy rest geometry.
        hq=self.calc(self.ids['Hips'])[1];chestq=self.calc(self.ids['UpperChest'])[1]
        for side,sg in [('L',1),('R',-1)]:
            armq=self.calc(self.ids['UpperArm.'+side])[1];clavq=self.calc(self.ids['Clavicle.'+side])[1]
            angle=(clavq.inv()*armq).magnitude();world=chestq.apply([sg*.028*np.sin(angle),0,0])
            i=self.ids['SleeveSupport.'+side];self.t[i]=self.local[i]+armq.inv().apply(world)
            upper=self.ids['UpperLeg.'+side];lower=self.ids['LowerLeg.'+side];uq=self.calc(upper)[1];lq=self.calc(lower)[1]
            direction=hq.inv().apply(uq.apply(self.rest[lower]-self.rest[upper]));flex=np.arctan2(direction[2],-direction[1])
            for name,amount,forward in [('FrontHem',smooth((flex-.06)/.90),.09),('BackHem',smooth((-flex-.06)/.60),-.05)]:
                i=self.ids[name+'.'+side];self.t[i]=self.local[i]+np.array([sg*.018*amount,.012*amount,forward*amount])
            bend=(uq.inv()*lq).magnitude();world=uq.apply([0,0,-.006*np.sin(bend)])
            i=self.ids['KneeSupport.'+side];self.t[i]=self.local[i]+lq.inv().apply(world)
            handq=self.calc(self.ids['Hand.'+side])[1];thumbq=self.calc(self.ids['Thumb1.'+side])[1];angle=(handq.inv()*thumbq).magnitude()
            world=handq.apply([0,-.0045*smooth(angle/.90),0]);i=self.ids['ThumbSupport.'+side];self.t[i]=self.local[i]+thumbq.inv().apply(world)
        self.clear()

    def gait(self,p,period,run,forward=False):
        self.reset();hip=self.ids['Hips'];root=self.ids['Root']
        bob=(.038*np.cos(4*np.pi*(p-.45))-.100) if run else (-.023-.019*np.cos(4*np.pi*p))
        self.t[hip]+=np.array([(.008 if run else .006)*np.sin(2*np.pi*p),bob,0])
        yaw=(.035 if run else .025)*np.sin(2*np.pi*p);self.q[hip]=R.from_euler('xyz',[.10 if run else .025,yaw, .015*np.sin(2*np.pi*p)])
        self.q[self.ids['Chest']]=R.from_euler('xyz',[-.025 if run else -.012,-yaw*1.4,-.012*np.sin(2*np.pi*p)])
        self.clear();contacts={}
        for s,offset in [('L',0),('R',.5)]:
            pp=(p+offset)%1.;contacts[s]=self.leg(s,pp,period,run);self.arm(s,pp,run)
        for name,chain in self.sem['fingers'].items():self.curl(chain,.32,thumb=name.endswith('thumb'))
        self.correctives()
        if forward:self.t[root][2]+=contacts['L']['virtual_forward_speed']*period*p;self.clear()
        return contacts

    def saveclip(self,name,times,poses,translations):
        prefix=name.lower();self.arr[prefix+'_times']=np.asarray(times,np.float32);channels=[]
        qs=np.asarray(poses);ts=np.asarray(translations)
        # Match the actual LINEAR/slerp endpoint tangents. Equal endpoint poses
        # alone leave a visible velocity kink at a cyclic clip's join. With
        # 120-Hz keys this is a bounded correction to the two adjacent samples.
        if len(qs)>3:
            for j in range(len(self.js)):
                q0=R.from_quat(qs[0,j]);qn=R.from_quat(qs[-1,j])
                if np.linalg.norm((q0.inv()*qn).as_rotvec())<1e-6:
                    d0=(q0.inv()*R.from_quat(qs[1,j])).as_rotvec()
                    dn=(R.from_quat(qs[-2,j]).inv()*qn).as_rotvec()
                    delta=.5*(d0+dn);qs[1,j]=(q0*R.from_rotvec(delta)).as_quat();qs[-2,j]=(qn*R.from_rotvec(-delta)).as_quat()
            step=.5*((ts[1]-ts[0])+(ts[-1]-ts[-2]));ts[1]=ts[0]+step;ts[-2]=ts[-1]-step
        # Adjacent quaternion signs must stay continuous for robust consumers.
        for j in range(len(self.js)):
            for t in range(1,len(qs)):
                if np.dot(qs[t-1,j],qs[t,j])<0:qs[t,j]*=-1
            if np.max(np.abs(qs[:,j]-np.array([0,0,0,1])))>1e-7:
                key=f'{prefix}_q{j}';self.arr[key]=qs[:,j].astype(np.float32);channels.append({'joint':j,'path':'rotation','values_file':key})
            if np.max(np.abs(ts[:,j]-self.local[j]))>1e-7:
                key=f'{prefix}_t{j}';self.arr[key]=ts[:,j].astype(np.float32);channels.append({'joint':j,'path':'translation','values_file':key})
        self.clips.append({'name':name,'times_file':prefix+'_times','channels':channels})

    def build(self,include_fingers=True):
        for name,period,run in [('Walk',1.2,False),('Run',.8,True)]:
            for forward in [False,True]:
                actual=name+'Forward' if forward else name;times=np.linspace(0,period,round(period*120)+1);qs=[];ts=[];contacts=[]
                for t in times:
                    c=self.gait(float(t/period),period,run,forward);qs.append([q.as_quat() for q in self.q]);ts.append(self.t.copy());contacts.append(c)
                self.saveclip(actual,times,qs,ts);self.contact[actual]={'period':period,'in_place':not forward,'samples':contacts,'convention':'In-place treadmill clip; paired Forward clip adds explicit +Z virtual travel for world-contact checks.'}
        if include_fingers:
            times=np.linspace(0,8.0,961);chains=list(self.sem['fingers'].items());qs=[];ts=[]
            for t in times:
                self.reset()
                for i,(name,chain) in enumerate(chains):
                    u=(t-(.2+i*.6))/.6;amount=np.sin(np.pi*u)**2 if 0<=u<=1 else 0
                    if 6.4<=t<=7.8:amount=np.sin(np.pi*(t-6.4)/1.4)**2
                    self.curl(chain,float(amount),name.endswith('thumb'))
                self.correctives()
                qs.append([q.as_quat() for q in self.q]);ts.append(self.t.copy())
            self.saveclip('FingerProbe',times,qs,ts)
            # Separate diagnostic ranges expose cross-digit weights, repaired
            # webs, thumb opposition, and cuff continuity. They are deliberately
            # exported for review, not asserted to be accepted movement limits.
            times=np.linspace(0,9.4,1129);qs=[];ts=[]
            def pulse(t,start,end):
                u=(t-start)/(end-start);return np.sin(np.pi*u)**2 if 0<=u<=1 else 0.
            for t in times:
                self.reset();partial=pulse(t,.2,1.6);closure=pulse(t,1.8,3.6);spread=pulse(t,3.8,5.0);opp_index=pulse(t,5.2,6.3);opp_little=pulse(t,6.3,7.4);wrist=pulse(t,7.6,9.2)
                for name,chain in chains:
                    thumb=name.endswith('thumb');self.curl(chain,partial+2.15*closure+.35*wrist,thumb)
                    side=chain[0][-1];sg=1 if side=='L' else -1;i=self.ids[chain[0]];digit=name.split('.')[-1]
                    if thumb:
                        yaw=sg*(.90*closure+.64*opp_index+1.20*opp_little-.25*spread)
                        # Give the padded thumb room below the palm before
                        # opposition. Yaw alone drove its side through the palm.
                        palmar=.40*opp_index+.50*opp_little
                        flex_axis=np.asarray(self.frames[chain[0]]['positive_flexion_axis_world'])
                        self.q[i]=R.from_rotvec([0,yaw,0])*R.from_rotvec(flex_axis*palmar)*self.q[i]
                        for k,amount in [(1,.16*opp_index+.22*opp_little),(2,.10*opp_index+.14*opp_little)]:
                            axis=np.asarray(self.frames[chain[k]]['positive_flexion_axis_world']);self.q[self.ids[chain[k]]]=R.from_rotvec(axis*amount)*self.q[self.ids[chain[k]]]
                    else:
                        splay={'index':-.16,'middle':-.025,'ring':.085,'little':.20}[digit]
                        self.q[i]=R.from_rotvec([0,sg*splay*spread,0])*self.q[i]
                for side,sg in [('L',1),('R',-1)]:
                    self.q[self.ids['Forearm.'+side]]=R.from_euler('yx',[-sg*.60*wrist,sg*.45*wrist])
                    self.q[self.ids['Hand.'+side]]=R.from_rotvec([0,0,-sg*.35*wrist])
                self.clear();self.correctives()
                qs.append([q.as_quat() for q in self.q]);ts.append(self.t.copy())
            self.saveclip('HandRanges',times,qs,ts)
        self.rig['clips']=self.clips;self.rig['motion_authoring']='Analytic two-bone IK and measured-sole contact fit, locally authored; requires independent motion review'
        (self.out/'rig.json').write_text(json.dumps(self.rig,indent=2)+'\n');np.savez_compressed(self.out/'animations.npz',**self.arr)
        (self.out/'contact-intent.json').write_text(json.dumps(self.contact,indent=2)+'\n')
        (self.out/'motion-build-report.json').write_text(json.dumps({'clips':[c['name'] for c in self.clips],'rate':120,'sole_clearance_target':.0005,'loop_tangent_correction':'Two seam-adjacent samples use the mean of incoming/outgoing local TRS tangent increments','overreach_samples':self.reach,'max_overreach':max([r['overreach'] for r in self.reach],default=0),'quality_status':'UNTESTED'},indent=2)+'\n')
        print(json.dumps({'clips':[c['name'] for c in self.clips],'overreach_count':len(self.reach),'max_overreach':max([r['overreach'] for r in self.reach],default=0)}))

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('out');p.add_argument('--no-fingers',action='store_true');a=p.parse_args();Motion(a.out).build(not a.no_fingers)
