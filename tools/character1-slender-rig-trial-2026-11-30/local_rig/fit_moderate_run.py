#!/usr/bin/env python3
"""Isolated source-fitted moderate-jog trial. No core/source/GLB mutation.

The pelvis is fitted under both measured two-link reach envelopes. Revised
foot contact paths explicitly define Forward travel. Original Run is retained
as a separate deep-bend diagnostic. No collision or final quality approval.
"""
from pathlib import Path
from types import SimpleNamespace
import argparse
import hashlib
import json
import os
import subprocess
import sys
import time
import numpy as np
from scipy.optimize import LinearConstraint, minimize
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation as R

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'local_rig'))
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from build_motion import Motion,align,smooth,unit
import render_glb as renderer

OUT=ROOT/'evidence/rig_v05/moderate_run_fit'
RIG=ROOT/'local_rig/character1-slender-rig-v05.glb'
PAYLOAD=ROOT/'local_rig/repaired_rig_v03_correctives'
WEIGHTS=ROOT/'evidence/rig_v05/run_posture_fit/combined-virtual-weights.npz'
EXPECTED_RIG='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
EXPECTED_WEIGHTS='a136de05702c48414db3670f0602d8cc383acbb7cb43ca12383904de457721d6'
PREVIEW_SKINS={
    'original_combined':(WEIGHTS,EXPECTED_WEIGHTS),
    'continuous_hip':(ROOT/'evidence/rig_v05/continuous_hip_field/weights.npz',
                      'ff0bb995b6da7f0c57cf249c29f905edf315a77cdb962efe1e85ac48fcc621a2'),
}

def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def write(path,value):Path(path).write_text(json.dumps(value,indent=2,allow_nan=False)+'\n')

DEFAULT={
    'period_s':.8,'duty_factor':.42,'stance_sweep_m':.50,
    'contact_center_offset_m':-.035,'swing_clearance_m':.095,
    'heel_pitch_rad':-.045,'toeoff_pitch_rad':.52,
    'pelvis_pitch_rad':.16,'chest_pitch_rad':-.025,
    'lateral_sway_m':.006,'pelvis_yaw_rad':.030,'pelvis_roll_rad':.012,
    'knee_target_landing_deg':24.,'knee_target_toeoff_deg':20.,
    'knee_target_midstance_extra_deg':12.,'flight_arch_m':.005,
    'reach_reserve_m':.003,'pelvis_harmonics':6,'pelvis_fit_penalty':.00001,
    'floor_clearance_m':.0005,
}


class JogMotion(Motion):
    """Read-only Motion subclass; actual preview sole weights, no refine writes."""
    def __init__(self,spec=None):
        self.spec=dict(DEFAULT if spec is None else spec)
        self.spec.setdefault('preview_skin','original_combined')
        self.preview_path,self.preview_sha=PREVIEW_SKINS[self.spec['preview_skin']]
        assert sha(RIG)==EXPECTED_RIG and sha(self.preview_path)==self.preview_sha
        self.model=renderer.GLB(RIG)
        values=np.load(self.preview_path)
        self.preview_joints=values['joints'];self.preview_weights=values['weights']
        super().__init__(PAYLOAD)
        assert [j['name'] for j in self.js]==[self.model.j['nodes'][j]['name'] for j in self.model.skin['joints']]
        assert np.array_equal(self.pos,self.model.pos)
        self.coefficients=None
        self.fit_report=None
        self.roll_data={};self.roll_functions={}
        if self.spec.get('actual_sole_roll_correction',False):self.prepare_roll_correction()

    def refine_feet(self):
        dense=np.zeros((len(self.pos),len(self.js)))
        np.add.at(dense,(np.arange(len(self.pos))[:,None],self.preview_joints),self.preview_weights)
        self.weight_dense=dense
        referenced=np.zeros(len(self.pos),bool);referenced[np.unique(self.model.faces)]=True
        self.soles={};self.sole_ids={};self.heel_anchors={}
        for side,sign in [('L',1),('R',-1)]:
            ix=np.flatnonzero((self.pos[:,0]*sign>0)&(self.pos[:,1]<-.90)&referenced)
            foot=self.ids['Foot.'+side];toe=self.ids['Toe.'+side]
            other=np.setdiff1d(np.arange(len(self.js)),[foot,toe])
            assert np.abs(dense[ix][:,other]).max()<1e-10
            assert np.abs(dense[ix,foot]+dense[ix,toe]-1).max()<1e-7
            self.soles[side]=(self.pos[ix],dense[ix,toe]);self.sole_ids[side]=ix
            fv=self.rest[foot];pool=self.pos[ix][self.pos[ix,2]<fv[2]-.04]
            rotated=R.from_rotvec([self.spec['heel_pitch_rad'],0,0]).apply(pool-fv)
            self.heel_anchors[side]=pool[np.argmin(rotated[:,1])]

    def foot_goal(self,side,phase):
        s=self.spec;p=phase%1;d=s['duty_factor'];length=s['stance_sweep_m']
        if p<d:
            u=p/d;z=length*(.5-u);elev=0.
            pitch=s['heel_pitch_rad']*(1-smooth(u/.22))+s['toeoff_pitch_rad']*smooth((u-.60)/.40)
            toe_pitch=min(pitch,0.)
        else:
            u=(p-d)/(1-d);m=-length*(1-d)/d
            z=(2*u**3-3*u**2+1)*(-length/2)+(u**3-2*u**2+u)*m+(-2*u**3+3*u**2)*(length/2)+(u**3-u**2)*m
            elev=s['swing_clearance_m']*np.sin(np.pi*u)**2
            pitch=s['toeoff_pitch_rad']*(1-smooth(u/.38))+s['heel_pitch_rad']*smooth((u-.65)/.35)
            toe_pitch=pitch*smooth(u/.20)
        z+=s['contact_center_offset_m']
        rf=R.from_rotvec([pitch,0,0]);rt=R.from_rotvec([toe_pitch,0,0])
        fv=self.rest[self.ids['Foot.'+side]];tv=self.rest[self.ids['Toe.'+side]]
        sole,tw=self.soles[side]
        rel=(1-tw[:,None])*rf.apply(sole-fv)+tw[:,None]*(rf.apply(tv-fv)+rt.apply(sole-tv))
        ankle_z=tv[2]+z-rf.apply(tv-fv)[2]
        if pitch<0:
            heel=self.heel_anchors[side]
            ankle_z=fv[2]+z-(rf.apply(heel-fv)-(heel-fv))[2]
        rolling=0.
        if self.spec.get('actual_sole_roll_correction',False):
            if p<d and pitch>=0:rolling=float(self.roll_functions[side](pitch))
            elif p>=d:
                v=np.clip(((p-d)/(1-d))/.65,0,1)
                quintic=v*v*v*(10-15*v+6*v*v)
                rolling=float(self.roll_data[side]['offset_m'][-1])*(1-quintic)
            ankle_z+=rolling
        sign=1 if side=='L' else -1
        ankle=np.array([fv[0]+sign*.006,self.floor-float(rel[:,1].min())+elev+s['floor_clearance_m'],ankle_z])
        return {'stance':bool(p<d),'phase':float(p),'ankle_target':ankle.tolist(),
                'forefoot_z':float(tv[2]+z),'pitch':float(pitch),'toe_pitch':float(toe_pitch),
                'swing_clearance_intent':float(elev),'actual_sole_roll_ankle_z_correction_m':rolling,
                'virtual_forward_speed':length/(d*s['period_s'])}

    def prepare_roll_correction(self):
        """Integrate supporting-sole horizontal velocity during toe roll.

        A geometric soft minimum avoids choosing a convenient pure-Toe point
        above the real floor. It is not a pressure or dynamics simulation.
        The scalar translation cancels the supporting field's mean horizontal
        motion while preserving actual sole Y fitting and the Forward speed.
        """
        theta=np.linspace(0,self.spec['toeoff_pitch_rad'],2049)
        softness=self.spec.get('roll_support_softness_m',.00005)
        for side in ['L','R']:
            sole,tw=self.soles[side];unique,ix=np.unique(sole,axis=0,return_index=True);tw=tw[ix]
            toe=self.rest[self.ids['Toe.'+side]];relative=unique-toe
            slopes=[];minimums=[]
            for angle in theta:
                c=np.cos(angle);s=np.sin(angle)
                # Common ankle and ball terms do not affect the minimum row.
                ry=(1-tw)*(relative[:,1]*c-relative[:,2]*s)+tw*relative[:,1]
                support=np.exp(-(ry-ry.min())/softness);support/=support.sum()
                dz=(1-tw)*(relative[:,1]*c-relative[:,2]*s)
                slopes.append(-float(support@dz));minimums.append(float(ry.min()))
            slopes=np.array(slopes);offset=np.r_[0.,np.cumsum(.5*(slopes[1:]+slopes[:-1])*np.diff(theta))]
            self.roll_data[side]={'theta_rad':theta,'offset_m':offset,'derivative_m_per_rad':slopes,
                                  'source_sole_rows':self.sole_ids[side][ix],'sole_minimum_relative_y_m':np.array(minimums)}
            self.roll_functions[side]=PchipInterpolator(theta,offset)

    def hip_rotation(self,p):
        s=self.spec
        return R.from_euler('xyz',[s['pelvis_pitch_rad'],s['pelvis_yaw_rad']*np.sin(2*np.pi*p),s['pelvis_roll_rad']*np.sin(2*np.pi*p)])

    def hip_xy_offset(self,p,side):
        hips=self.rest[self.ids['Hips']].copy()
        hips[0]+=self.spec['lateral_sway_m']*np.sin(2*np.pi*p)
        offset=self.hip_rotation(p).apply(self.rest[self.ids['UpperLeg.'+side]]-self.rest[self.ids['Hips']])
        return hips+offset,offset

    def basis(self,p):
        p=np.asarray(p,float)
        columns=[np.ones_like(p)]
        for k in range(1,self.spec['pelvis_harmonics']+1):
            columns.extend([np.cos(4*np.pi*k*p),np.sin(4*np.pi*k*p)])
        return np.stack(columns,axis=-1)

    def stance_height_target(self,p,side,phase):
        s=self.spec;goal=self.foot_goal(side,phase);ankle=np.array(goal['ankle_target'])
        current,offset=self.hip_xy_offset(p,side)
        u=np.clip(phase/s['duty_factor'],0,1)
        knee=s['knee_target_landing_deg']+(s['knee_target_toeoff_deg']-s['knee_target_landing_deg'])*smooth(u)+s['knee_target_midstance_extra_deg']*np.sin(np.pi*u)**2
        l1=np.linalg.norm(self.rest[self.ids['LowerLeg.'+side]]-self.rest[self.ids['UpperLeg.'+side]])
        l2=np.linalg.norm(self.rest[self.ids['Foot.'+side]]-self.rest[self.ids['LowerLeg.'+side]])
        dist2=l1*l1+l2*l2+2*l1*l2*np.cos(np.radians(knee))
        horiz2=np.sum((ankle[[0,2]]-current[[0,2]])**2)
        assert dist2>horiz2
        return ankle[1]+np.sqrt(dist2-horiz2)-offset[1]

    def fit_pelvis(self):
        phases=np.linspace(0,1,481,endpoint=False);desired=[];upper=[];perleg=[]
        for p in phases:
            bounds=[];targets=[]
            for side,off in [('L',0),('R',.5)]:
                phase=(p+off)%1;goal=self.foot_goal(side,phase);ankle=np.array(goal['ankle_target'])
                current,offset=self.hip_xy_offset(p,side)
                l1=np.linalg.norm(self.rest[self.ids['LowerLeg.'+side]]-self.rest[self.ids['UpperLeg.'+side]])
                l2=np.linalg.norm(self.rest[self.ids['Foot.'+side]]-self.rest[self.ids['LowerLeg.'+side]])
                horiz2=np.sum((ankle[[0,2]]-current[[0,2]])**2)
                radius=l1+l2-self.spec['reach_reserve_m']
                assert horiz2<radius*radius
                bounds.append(ankle[1]+np.sqrt(radius*radius-horiz2)-offset[1])
                if goal['stance']:targets.append(self.stance_height_target(p,side,phase))
            if targets:target=float(np.mean(targets))
            else:
                half=p%.5;u=(half-self.spec['duty_factor'])/(.5-self.spec['duty_factor'])
                active='L' if p<.5 else 'R';nextside='R' if active=='L' else 'L'
                begin=p-half+self.spec['duty_factor'];end=p-half+.5
                ya=self.stance_height_target(begin,active,self.spec['duty_factor']-1e-9)
                yb=self.stance_height_target(end,nextside,0.)
                target=ya+(yb-ya)*smooth(u)+self.spec['flight_arch_m']*np.sin(np.pi*u)**2
            desired.append(target);upper.append(min(bounds));perleg.append(bounds)
        desired=np.array(desired);upper=np.array(upper);matrix=self.basis(phases)
        penalty=np.array([0.]+[k**4 for k in range(1,self.spec['pelvis_harmonics']+1) for _ in [0,1]])
        weight=self.spec['pelvis_fit_penalty']
        def fun(c):return float(np.mean((matrix@c-desired)**2)+weight*np.sum(penalty*c*c))
        def jac(c):return 2*matrix.T@(matrix@c-desired)/len(phases)+2*weight*penalty*c
        initial=np.zeros(matrix.shape[1]);initial[0]=upper.min()-.003
        fit=minimize(fun,initial,jac=jac,constraints=[LinearConstraint(matrix,-np.inf,upper)],method='SLSQP',
                     options={'ftol':1e-14,'maxiter':1000})
        assert fit.success,fit.message
        self.coefficients=fit.x
        actual=matrix@fit.x
        assert np.max(actual-upper)<1e-9
        self.fit_report={'method':'Periodic Fourier pelvis fit to source-specific stance-knee intent, subject to both exact ankle two-link reach envelopes with reserve. No uniform pelvis raise.',
                         'coefficient_order':'constant, then cos(4pi*k*phase),sin(4pi*k*phase)',
                         'coefficients':fit.x.tolist(),'sample_count':len(phases),'solver':fit.message,
                         'rms_target_error_m':float(np.sqrt(np.mean((actual-desired)**2))),
                         'maximum_reach_bound_violation_m':float(np.max(actual-upper)),
                         'minimum_constraint_slack_m':float(np.min(upper-actual)),
                         'hips_world_y_range_m':[float(actual.min()),float(actual.max())]}
        return {'phase':phases,'desired_hips_y':desired,'maximum_hips_y':upper,'per_leg_maximum_hips_y':np.array(perleg),'fitted_hips_y':actual}

    def leg(self,side,p,period,run):
        if not run:return super().leg(side,p,period,run)
        goal=self.foot_goal(side,p)
        hip=self.ids['UpperLeg.'+side];knee=self.ids['LowerLeg.'+side];foot=self.ids['Foot.'+side]
        ankle=np.array(goal['ankle_target']);h,_=self.calc(hip)
        l1=np.linalg.norm(self.rest[knee]-self.rest[hip]);l2=np.linalg.norm(self.rest[foot]-self.rest[knee]);vec=ankle-h;actual_dist=np.linalg.norm(vec)
        reach=actual_dist-l1-l2
        if reach>0:self.reach.append({'side':side,'phase':float(p),'run':True,'overreach':float(reach)})
        assert actual_dist>abs(l1-l2)+1e-5
        dist=np.clip(actual_dist,abs(l1-l2)+1e-5,l1+l2-1e-5);axis=unit(vec)
        pole=np.array([0,0,1.]);bend=unit(pole-axis*(pole@axis))
        a=(l1*l1-l2*l2+dist*dist)/(2*dist);height=np.sqrt(max(l1*l1-a*a,0));k=h+axis*a+bend*height;f=h+axis*dist
        self.global_q('UpperLeg.'+side,align(self.rest[knee]-self.rest[hip],k-h))
        self.global_q('LowerLeg.'+side,align(self.rest[foot]-self.rest[knee],f-k))
        self.global_q('Foot.'+side,R.from_rotvec([goal['pitch'],0,0]))
        self.global_q('Toe.'+side,R.from_rotvec([goal['toe_pitch'],0,0]))
        goal['two_link_reach_margin_m']=float(l1+l2-actual_dist)
        goal['actual_ankle_target_error_m']=float(np.linalg.norm(self.calc(foot)[0]-ankle))
        return goal

    def gait(self,p,period,run,forward=False):
        if not run:return super().gait(p,period,run,forward)
        assert self.coefficients is not None
        self.reset();s=self.spec;hip=self.ids['Hips'];yaw=s['pelvis_yaw_rad']*np.sin(2*np.pi*p)
        self.t[hip]+=np.array([s['lateral_sway_m']*np.sin(2*np.pi*p),float(self.basis(p)@self.coefficients)-self.rest[hip,1],0])
        self.q[hip]=self.hip_rotation(p)
        self.q[self.ids['Chest']]=R.from_euler('xyz',[s['chest_pitch_rad'],-yaw*1.4,-.012*np.sin(2*np.pi*p)])
        self.clear();contacts={}
        for side,off in [('L',0),('R',.5)]:
            phase=(p+off)%1;contacts[side]=self.leg(side,phase,period,True);self.arm(side,phase,True)
        for name,chain in self.sem['fingers'].items():self.curl(chain,.32,thumb=name.endswith('thumb'))
        self.correctives()
        # Retain the existing proposed half-angle knee mechanism. The coating
        # supports/skin here are an explicitly unapproved preview field.
        for side in ['L','R']:
            uq=self.calc(self.ids['UpperLeg.'+side])[1];lq=self.calc(self.ids['LowerLeg.'+side])[1]
            mid=uq*R.from_rotvec(.5*(uq.inv()*lq).as_rotvec())
            self.t[self.ids['KneeSupport.'+side]]=self.local[self.ids['KneeSupport.'+side]]
            self.global_q('KneeSupport.'+side,mid)
        if forward:self.t[self.ids['Root'],2]+=contacts['L']['virtual_forward_speed']*period*p;self.clear()
        return contacts

    def deep_probe(self,time_s):
        """Standing alternating knee flexion, 115deg at a low thigh angle.

        This is a range diagnostic, not a locomotion style or balance approval.
        The support foot is solved from its actual sole; the tested foot rises
        behind the knee and keeps its ankle orientation near the lower leg.
        """
        self.reset();hip=self.ids['Hips'];amount=0.;active=None
        for side,start,end in [('L',.5,2.5),('R',3.5,5.5)]:
            u=(time_s-start)/(end-start)
            if 0<=u<=1:active=side;amount=float(np.sin(np.pi*u)**2)
        sign=1 if active=='L' else -1
        self.t[hip,1]+=self.floor+.89-self.rest[hip,1]
        self.t[hip,0]+=-sign*.09*amount if active else 0.
        self.q[hip]=R.from_rotvec([.08,0,0]);self.clear()
        contacts={}
        for side in ['L','R']:
            contacts[side]=self.leg(side,self.spec['duty_factor']*.5,self.spec['period_s'],True)
            self.arm(side,.25,False)
        if active and amount>0:
            side=active;hip_id=self.ids['UpperLeg.'+side];knee=self.ids['LowerLeg.'+side];foot=self.ids['Foot.'+side]
            uq=self.calc(hip_id)[1];lq=self.calc(knee)[1]
            target_upper=unit([sign*.05,-np.cos(np.radians(15)),np.sin(np.radians(15))])
            axis=unit(np.cross(target_upper,[0,0,-1]))
            target_lower=R.from_rotvec(axis*np.radians(115)).apply(target_upper)
            target_uq=align(self.rest[knee]-self.rest[hip_id],target_upper)
            target_lq=align(self.rest[foot]-self.rest[knee],target_lower)
            uq=uq*R.from_rotvec(amount*(uq.inv()*target_uq).as_rotvec())
            lq=lq*R.from_rotvec(amount*(lq.inv()*target_lq).as_rotvec())
            self.global_q('UpperLeg.'+side,uq);self.global_q('LowerLeg.'+side,lq)
            # Blended from the planted flat sole to an air foot aligned with
            # the tested lower leg, avoiding an artificial ankle hyperflexion.
            fq=R.from_rotvec(amount*lq.as_rotvec())
            self.global_q('Foot.'+side,fq);self.global_q('Toe.'+side,fq)
            contacts[side]['stance']=False
        for name,chain in self.sem['fingers'].items():self.curl(chain,.32,thumb=name.endswith('thumb'))
        self.correctives()
        for side in ['L','R']:
            uq=self.calc(self.ids['UpperLeg.'+side])[1];lq=self.calc(self.ids['LowerLeg.'+side])[1]
            mid=uq*R.from_rotvec(.5*(uq.inv()*lq).as_rotvec())
            self.t[self.ids['KneeSupport.'+side]]=self.local[self.ids['KneeSupport.'+side]]
            self.global_q('KneeSupport.'+side,mid)
        return {'active_side':active,'amount':amount,'contacts':contacts}


def globals_from_keys(motion,q,t):
    n=len(motion.js);g=np.tile(np.eye(4),(n,1,1));local=R.from_quat(q).as_matrix()
    for i,parent in enumerate(motion.parents):
        if parent is None:g[i,:3,:3]=local[i];g[i,:3,3]=t[i]
        else:
            g[i,:3,:3]=g[parent,:3,:3]@local[i]
            g[i,:3,3]=g[parent,:3,3]+g[parent,:3,:3]@t[i]
    return g


def interpolate_keys(times,qs,ts,time_s):
    i=min(max(np.searchsorted(times,time_s,side='right')-1,0),len(times)-2)
    u=np.clip((time_s-times[i])/(times[i+1]-times[i]),0,1)
    a=qs[i].astype(float);b=qs[i+1].astype(float)
    dot=np.einsum('ij,ij->i',a,b);b=np.where((dot<0)[:,None],-b,b);dot=np.abs(dot)
    angle=np.arccos(np.clip(dot,-1,1));den=np.sin(angle)
    linear=dot>.9995
    q=(1-u)*a+u*b
    mask=~linear
    q[mask]=(np.sin((1-u)*angle[mask])[:,None]*a[mask]+np.sin(u*angle[mask])[:,None]*b[mask])/den[mask,None]
    q/=np.linalg.norm(q,axis=1,keepdims=True)
    return q,ts[i].astype(float)*(1-u)+ts[i+1].astype(float)*u


def skin(motion,g,vertex_ids=None,normals=False):
    m=motion.model;ix=np.arange(len(m.pos)) if vertex_ids is None else vertex_ids
    mats=g@m.ibm
    blend=np.einsum('vk,vkij->vij',motion.preview_weights[ix],mats[motion.preview_joints[ix]])
    p=np.einsum('vij,vj->vi',blend[:,:3,:3],m.pos[ix])+blend[:,:3,3]
    if normals:
        n=np.einsum('vij,vj->vi',blend[:,:3,:3],m.norm[ix]);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-20)
        return p,n
    return p


def build(label,spec=None):
    out=OUT/label;out.mkdir(parents=True,exist_ok=True)
    motion=JogMotion(spec);before={str(x.relative_to(ROOT)):sha(x) for x in [RIG,motion.preview_path,PAYLOAD/'rig.json',PAYLOAD/'weights.npz',ROOT/'local_rig/build_motion.py']}
    fit=motion.fit_pelvis();np.savez_compressed(out/'pelvis-fit.npz',**fit)
    if motion.roll_data:
        np.savez_compressed(out/'actual-sole-roll-fit.npz',**{side+'_'+key:value for side,record in motion.roll_data.items() for key,value in record.items()})
        write(out/'actual-sole-roll-fit.json',{'method':'Integrate negative horizontal velocity of the source-specific soft-minimum supporting sole field as toe pitch increases; no selected pure-Toe shortcut. C1 PCHIP curve. Quintic return to zero during airborne recovery.',
              'softness_m':motion.spec.get('roll_support_softness_m',.00005),
              'maximum_offset_m':{side:float(values['offset_m'].max()) for side,values in motion.roll_data.items()},
              'forward_speed_and_stance_sweep_unchanged':True,'geometry_and_skin_unchanged':True})
    write(out/'spec.json',motion.spec);write(out/'pelvis-fit.json',motion.fit_report)
    arrays={};contacts={};period=motion.spec['period_s']
    for name,forward in [('Run',False),('RunForward',True)]:
        times=np.linspace(0,period,round(period*120)+1);q=[];t=[];c=[]
        for x in times:
            contact=motion.gait(float(x/period),period,True,forward);q.append([r.as_quat() for r in motion.q]);t.append(motion.t.copy());c.append(contact)
        # Use the same exact endpoint tangent treatment as the core exporter,
        # without calling its file-writing build/refine path.
        motion.saveclip(name,times,q,t)
        qs=np.array(q);ts=np.array(t)
        # Reassemble saved float32 tracks so the evaluator sees the proposed
        # exported representation, not only the analytic solver.
        stored_q=np.tile(np.array([0.,0,0,1.]),(len(times),len(motion.js),1)).astype(np.float32)
        stored_t=np.tile(motion.local,(len(times),1,1)).astype(np.float32)
        for channel in motion.clips[-1]['channels']:
            target=stored_q if channel['path']=='rotation' else stored_t
            target[:,channel['joint']]=motion.arr[channel['values_file']]
        arrays[name+'_times']=times.astype(np.float32);arrays[name+'_rotations']=stored_q;arrays[name+'_translations']=stored_t
        contacts[name]=c
    np.savez_compressed(out/'motion-keys.npz',**arrays)
    write(out/'contact-intent.json',{'spec':motion.spec,'forward_speed_m_s':motion.spec['stance_sweep_m']/(motion.spec['duty_factor']*period),
          'travel_per_cycle_m':motion.spec['stance_sweep_m']/motion.spec['duty_factor'],'clips':contacts})
    write(out/'input-and-fit-report.json',{'status':'VIRTUAL_TRIAL_NOT_APPROVED','frozen_input_sha256':before,
          'motion_keys_sha256':sha(out/'motion-keys.npz'),'preview_skin_sha256':motion.preview_sha,
          'analytic_key_overreach_count':len(motion.reach),'max_analytic_key_overreach_m':max([r['overreach'] for r in motion.reach],default=0),
          'pelvis_fit':motion.fit_report,
          'deep_bend_diagnostic':'Original v05 Run retained at its frozen hash as DeepKneeProbe reference; its approximately115deg recovery range is not removed by this moderate-jog trial.'})
    assert all(sha(ROOT/k)==v for k,v in before.items())
    print(json.dumps({'label':label,'fit':motion.fit_report,'keys_sha256':sha(out/'motion-keys.npz'),'overreach':len(motion.reach)},indent=2),flush=True)


def measure(label):
    out=OUT/label;motion=JogMotion(json.loads((out/'spec.json').read_text()))
    motion.coefficients=np.array(json.loads((out/'pelvis-fit.json').read_text())['coefficients'])
    data=np.load(out/'motion-keys.npz');period=motion.spec['period_s'];times=np.linspace(0,period,193)
    referenced=np.zeros(len(motion.pos),bool);referenced[np.unique(motion.model.faces)]=True
    boots={side:np.flatnonzero((motion.pos[:,0]*sign>0)&(motion.pos[:,1]<-.60)&referenced) for side,sign in [('L',1),('R',-1)]}
    rows=[]
    for time_s in times:
        q,t=interpolate_keys(data['Run_times'],data['Run_rotations'],data['Run_translations'],time_s)
        g=globals_from_keys(motion,q,t);hips=g[motion.ids['Hips'],:3,3];chest=g[motion.ids['UpperChest'],:3,3]
        row={'time_s':float(time_s),'phase':float(time_s/period),'hips_height_m':float(hips[1]-motion.floor),
             'trunk_forward_lean_deg':float(np.degrees(np.arctan2((chest-hips)[2],(chest-hips)[1]))),'sides':{}}
        for side,off in [('L',0),('R',.5)]:
            goal=motion.foot_goal(side,(time_s/period+off)%1)
            h,k,a=[g[motion.ids[j+'.'+side],:3,3] for j in ['UpperLeg','LowerLeg','Foot']]
            u=k-h;v=a-k;angle=np.degrees(np.arccos(np.clip(u@v/np.linalg.norm(u)/np.linalg.norm(v),-1,1)))
            vertices=skin(motion,g,boots[side]);ground=vertices[:,1]-motion.floor;low=int(np.argmin(ground))
            foot=g[motion.ids['Foot.'+side],:3,:3];toe=g[motion.ids['Toe.'+side],:3,:3]
            row['sides'][side]={'stance':goal['stance'],'local_phase':goal['phase'],'knee_flexion_deg':float(angle),
                'thigh_forward_from_vertical_down_deg':float(np.degrees(np.arctan2(u[2],-u[1]))),
                'boot_minimum_clearance_m':float(ground[low]),'lowest_boot_accessor_row':int(boots[side][low]),
                'actual_ankle_m':a.tolist(),'analytic_ankle_goal_m':goal['ankle_target'],
                'interpolated_ankle_goal_error_m':float(np.linalg.norm(a-np.array(goal['ankle_target']))),
                'ankle_reach_margin_m':float(np.linalg.norm(u)+np.linalg.norm(v)-np.linalg.norm(a-h)),
                'foot_forward_pitch_deg':float(np.degrees(np.arctan2(-foot[1,2],foot[2,2]))),
                'toe_forward_pitch_deg':float(np.degrees(np.arctan2(-toe[1,2],toe[2,2]))),
                'lowest_boot_world_point_m':vertices[low].tolist()}
        rows.append(row)
    # Independent dense analytic reach check, separate from interpolated skin.
    analytic=[]
    for p in np.linspace(0,1,961):
        c=motion.gait(float(p),period,True)
        for side in ['L','R']:analytic.append({'phase':float(p),'side':side,**{k:c[side][k] for k in ['two_link_reach_margin_m','actual_ankle_target_error_m']}})
    def span(values):return {'minimum':float(min(values)),'median':float(np.median(values)),'maximum':float(max(values))}
    report={'status':'MEASURED_VIRTUAL_TRIAL_NOT_APPROVED','motion_keys_sha256':sha(out/'motion-keys.npz'),
            'spec':motion.spec,'sample_count':len(rows),'sample_rate_hz':240,'source_floor_y_m':motion.floor,
            'preview_skin_sha256':motion.preview_sha,'scope':'Actual proposed float32 LINEAR/slerp TRS keys and actual skinned boot surfaces. No per-frame vertical correction; no whole-body collision claim.',
            'analytic_reach_samples':len(analytic),'analytic_overreach_count':len(motion.reach),
            'minimum_analytic_reach_margin_m':min(x['two_link_reach_margin_m'] for x in analytic),
            'maximum_analytic_ankle_goal_error_m':max(x['actual_ankle_target_error_m'] for x in analytic),
            'hips_height_m':span([x['hips_height_m'] for x in rows]),
            'trunk_forward_lean_deg':span([x['trunk_forward_lean_deg'] for x in rows]),'sides':{},'rows':rows}
    for side in ['L','R']:
        values=[r['sides'][side] for r in rows]
        report['sides'][side]={'stance_knee_deg':span([x['knee_flexion_deg'] for x in values if x['stance']]),
            'swing_knee_deg':span([x['knee_flexion_deg'] for x in values if not x['stance']]),
            'thigh_forward_from_vertical_down_deg':span([x['thigh_forward_from_vertical_down_deg'] for x in values]),
            'boot_minimum_clearance_m':span([x['boot_minimum_clearance_m'] for x in values]),
            'stance_boot_minimum_clearance_m':span([x['boot_minimum_clearance_m'] for x in values if x['stance']]),
            'maximum_interpolated_ankle_goal_error_m':max(x['interpolated_ankle_goal_error_m'] for x in values)}
    write(out/'measurements.json',report)
    print(json.dumps({k:v for k,v in report.items() if k!='rows'},indent=2),flush=True)


def tracking(label):
    """Measure actual Forward sole anchors, toe roll and loop key tangents."""
    out=OUT/label;motion=JogMotion(json.loads((out/'spec.json').read_text()))
    data=np.load(out/'motion-keys.npz');s=motion.spec;period=s['period_s'];times=np.linspace(0,period,193)
    pools={};samples={};roll=[]
    for side in ['L','R']:
        ix=motion.sole_ids[side];p=motion.pos[ix]
        heel=motion.heel_anchors[side]
        heel_ix=ix[np.argmin(np.linalg.norm(p-heel,axis=1))]
        toe_weight=motion.weight_dense[ix,motion.ids['Toe.'+side]]
        pure=ix[toe_weight>1-1e-7]
        toe_pool=pure[motion.pos[pure,1]<=motion.pos[pure,1].min()+.0001]
        flat_pool=ix[p[:,1]<=p[:,1].min()+.0001]
        pools[side]={'heel':np.array([heel_ix]),'flat':flat_pool,'toe':toe_pool}
    for time_s in times[:-1]:
        p=time_s/period
        q,t=interpolate_keys(data['RunForward_times'],data['RunForward_rotations'],data['RunForward_translations'],time_s)
        g=globals_from_keys(motion,q,t)
        for side,off in [('L',0),('R',.5)]:
            phase=(p+off)%1;goal=motion.foot_goal(side,phase)
            foot=g[motion.ids['Foot.'+side],:3,:3];toe=g[motion.ids['Toe.'+side],:3,:3]
            actual_pitch=np.arctan2(-foot[1,2],foot[2,2]);actual_toe=np.arctan2(-toe[1,2],toe[2,2])
            roll.append({'time_s':float(time_s),'side':side,'stance':goal['stance'],
                         'actual_foot_pitch_rad':float(actual_pitch),'goal_foot_pitch_rad':goal['pitch'],
                         'actual_toe_pitch_rad':float(actual_toe),'goal_toe_pitch_rad':goal['toe_pitch']})
            if not goal['stance']:continue
            u=phase/s['duty_factor'];role='heel' if u<.22 else 'flat' if u<=.60 else 'toe'
            key=(side,int(np.floor(p+off)),role)
            points=skin(motion,g,pools[side][role])
            samples.setdefault(key,[]).append((float(time_s),points))
    report={'status':'ACTUAL_FORWARD_CONTACT_DIAGNOSTIC_NOT_APPROVED',
            'motion_keys_sha256':sha(out/'motion-keys.npz'),'preview_skin_sha256':motion.preview_sha,
            'contact_definition':'Prescribed actual heel vertex during heel roll, actual lowest sole rows during flat contact, and actual lowest pure-Toe sole rows during toe roll. Role changes are separate fixed contact points; no per-frame selection of a more convenient vertex.',
            'important_limit':'Pure-Toe reference rows may be above the actual contact band. Their displacement is not a sole-contact pass/fail metric; actual-material-contact.json is the contact-band diagnostic.',
            'forward_speed_m_s':s['stance_sweep_m']/(s['duty_factor']*period),
            'forward_travel_per_cycle_m':s['stance_sweep_m']/s['duty_factor'],
            'source_floor_y_m':motion.floor,'groups':[],'roll_samples':roll,'loop':{}}
    arrays={}
    for key,entries in samples.items():
        side,episode,role=key;tag=f'{side}_{episode}_{role}'
        tt=np.array([x[0] for x in entries]);pp=np.stack([x[1] for x in entries])
        horizontal=np.linalg.norm((pp-pp[0])[:,:,[0,2]],axis=2)
        arrays[tag+'_times']=tt;arrays[tag+'_positions']=pp;arrays[tag+'_source_accessor_rows']=pools[side][role]
        ranges=np.ptp(pp[:,:,[0,2]],axis=0)
        report['groups'].append({'side':side,'stance_episode':episode,'role':role,'samples':len(tt),
            'source_rows':pools[side][role].tolist(),'time_range_s':[float(tt[0]),float(tt[-1])],
            'maximum_horizontal_displacement_from_first_m':float(horizontal.max()),
            'maximum_horizontal_bounding_range_m':float(np.linalg.norm(ranges,axis=1).max()),
            'maximum_contact_height_m':float((pp[:,:,1]-motion.floor).max()),
            'minimum_contact_height_m':float((pp[:,:,1]-motion.floor).min())})
    for clip in ['Run','RunForward']:
        q=data[clip+'_rotations'].astype(float);t=data[clip+'_translations'].astype(float);tt=data[clip+'_times'].astype(float)
        delta=(R.from_quat(q[0]).inv()*R.from_quat(q[-1])).magnitude()
        first=(R.from_quat(q[0]).inv()*R.from_quat(q[1])).as_rotvec()/(tt[1]-tt[0])
        last=(R.from_quat(q[-2]).inv()*R.from_quat(q[-1])).as_rotvec()/(tt[-1]-tt[-2])
        dt=t[-1]-t[0];expected=np.zeros_like(dt)
        if clip=='RunForward':expected[motion.ids['Root'],2]=report['forward_travel_per_cycle_m']
        report['loop'][clip]={'maximum_rotation_endpoint_difference_rad':float(delta.max()),
            'maximum_translation_endpoint_residual_m':float(np.abs(dt-expected).max()),
            'maximum_local_rotation_rate_join_difference_rad_s':float(np.linalg.norm(first-last,axis=1).max()),
            'maximum_local_translation_rate_join_difference_m_s':float(np.linalg.norm((t[1]-t[0])/(tt[1]-tt[0])-(t[-1]-t[-2])/(tt[-1]-tt[-2]),axis=1).max())}
    report['maximum_horizontal_contact_displacement_m']=max(x['maximum_horizontal_displacement_from_first_m'] for x in report['groups'])
    report['maximum_horizontal_contact_bounding_range_m']=max(x['maximum_horizontal_bounding_range_m'] for x in report['groups'])
    report['maximum_foot_pitch_tracking_error_deg']=float(np.degrees(max(abs(x['actual_foot_pitch_rad']-x['goal_foot_pitch_rad']) for x in roll)))
    report['maximum_toe_pitch_tracking_error_deg']=float(np.degrees(max(abs(x['actual_toe_pitch_rad']-x['goal_toe_pitch_rad']) for x in roll)))
    np.savez_compressed(out/'forward-contact-tracks.npz',**arrays)
    write(out/'forward-contact-tracking.json',report)
    print(json.dumps({k:v for k,v in report.items() if k not in ['roll_samples']},indent=2),flush=True)


def actual_contact(label):
    """Track the same material row through actual lowest-band contact."""
    out=OUT/label;motion=JogMotion(json.loads((out/'spec.json').read_text()))
    data=np.load(out/'motion-keys.npz');period=float(data['RunForward_times'][-1]);times=np.linspace(0,period,193)
    band=.0002;source_ids=np.concatenate([motion.sole_ids['L'],motion.sole_ids['R']]);positions=[]
    def world(time_s,ids):
        q,t=interpolate_keys(data['RunForward_times'],data['RunForward_rotations'],data['RunForward_translations'],time_s)
        return skin(motion,globals_from_keys(motion,q,t),ids)
    for t in times:positions.append(world(float(t),source_ids))
    positions=np.array(positions);report={'status':'BUILDER_ACTUAL_MATERIAL_CONTACT_DIAGNOSTIC','motion_keys_sha256':sha(out/'motion-keys.npz'),
        'preview_skin_sha256':motion.preview_sha,'sample_count':len(times),'contact_band_m':band,
        'definition':'Track each fixed material vertex while it remains in a contiguous interval within0.2mm of the actual lowest sole point during toe-off. Contact handoff is allowed. Pure-Toe hover anchors are not substituted.',
        'sides':{}}
    for side,offset,sign in [('L',0,1),('R',.5,-1)]:
        ids=np.flatnonzero(motion.pos[source_ids,0]*sign>0);points=positions[:,ids];phase=(times/period+offset)%1
        toeoff=(phase<motion.spec['duty_factor'])&(phase>=motion.spec['duty_factor']*.60);toeoff[-1]=False
        close=points[:,:,1]-points[:,:,1].min(1)[:,None]<=band
        intervals=[]
        for j,index in enumerate(ids):
            indices=np.flatnonzero(toeoff&close[:,j])
            if not len(indices):continue
            for group in np.split(indices,np.flatnonzero(np.diff(indices)>1)+1):
                if len(group)<2:continue
                p=positions[group,index];xy=p[:,[0,2]];speed=np.linalg.norm(np.diff(xy,axis=0),axis=1)/np.diff(times[group])
                intervals.append({'source_row':int(source_ids[index]),'start_s':float(times[group[0]]),'end_s':float(times[group[-1]]),
                    'samples':len(group),'horizontal_displacement_m':float(np.linalg.norm(xy-xy[0],axis=1).max()),
                    'horizontal_bbox_diagonal_m':float(np.linalg.norm(np.ptp(xy,axis=0))),
                    'maximum_material_speed_m_s':float(speed.max()),'minimum_floor_clearance_m':float(p[:,1].min()-motion.floor),
                    'maximum_floor_clearance_m':float(p[:,1].max()-motion.floor)})
        minima=[]
        for i in np.flatnonzero(toeoff):
            j=int(np.argmin(points[i,:,1]));row=int(source_ids[ids[j]]);t=float(times[i]);h=1/1920
            velocity=(world(t+h,np.array([row]))[0]-world(t-h,np.array([row]))[0])/(2*h)
            minima.append({'time_s':t,'source_row':row,'horizontal_speed_m_s':float(np.linalg.norm(velocity[[0,2]])),
                'world_velocity_m_s':velocity.tolist(),'floor_clearance_m':float(points[i,j,1]-motion.floor)})
        # A common ankle translation cannot remove relative deformation of two
        # simultaneously supporting material points. Retain the resulting
        # lower bound instead of reporting a smaller contact band as success.
        relevant=np.flatnonzero((close&toeoff[:,None]).any(0));bound={'lower_bound_on_maximum_material_z_range_m':0.}
        for ia,j in enumerate(relevant):
            for k in relevant[ia+1:]:
                common=np.flatnonzero(toeoff&close[:,j]&close[:,k])
                if len(common)<2:continue
                for group in np.split(common,np.flatnonzero(np.diff(common)>1)+1):
                    if len(group)<2:continue
                    relative=points[group,j,2]-points[group,k,2]
                    magnitude=float(np.ptp(relative))/2
                    if magnitude>bound['lower_bound_on_maximum_material_z_range_m']:
                        lo=int(np.argmin(relative));hi=int(np.argmax(relative))
                        bound={'lower_bound_on_maximum_material_z_range_m':magnitude,
                               'source_rows':[int(source_ids[ids[j]]),int(source_ids[ids[k]])],
                               'common_contact_time_range_s':[float(times[group[0]]),float(times[group[-1]])],
                               'witness_times_s':[float(times[group[lo]]),float(times[group[hi]])],
                               'relative_z_change_m':float(np.ptp(relative)),
                               'meaning':'At least one of these same two material rows must span this Z range under any common ankle translation while their measured rotation/deformation and this contact band are retained.'}
        report['sides'][side]={'maximum_persistent_band_displacement_m':max(x['horizontal_displacement_m'] for x in intervals),
            'maximum_persistent_band_bbox_diagonal_m':max(x['horizontal_bbox_diagonal_m'] for x in intervals),
            'maximum_actual_lowest_material_speed_m_s':max(x['horizontal_speed_m_s'] for x in minima),
            'uniform_translation_contact_lower_bound':bound,
            'persistent_intervals':intervals,'actual_minimum_samples':minima}
    np.savez_compressed(out/'actual-material-contact.npz',times=times,source_rows=source_ids,positions=positions)
    write(out/'actual-material-contact.json',report)
    print(json.dumps({s:{k:v for k,v in row.items() if k not in ['persistent_intervals','actual_minimum_samples']} for s,row in report['sides'].items()},indent=2),flush=True)


def deep_probe(label):
    """Write and measure a concrete separate source-preserving knee probe."""
    out=OUT/label/'deep_knee_probe';out.mkdir(parents=True,exist_ok=True)
    parent=out.parent;motion=JogMotion(json.loads((parent/'spec.json').read_text()))
    times=np.linspace(0,6,721);qs=[];ts=[]
    for time_s in times:
        motion.deep_probe(float(time_s));qs.append([q.as_quat() for q in motion.q]);ts.append(motion.t.copy())
    motion.saveclip('DeepKneeProbe',times,qs,ts)
    qkeys=np.tile(np.array([0,0,0,1.]),(len(times),len(motion.js),1)).astype(np.float32)
    tkeys=np.tile(motion.local,(len(times),1,1)).astype(np.float32)
    for ch in motion.clips[-1]['channels']:
        (qkeys if ch['path']=='rotation' else tkeys)[:,ch['joint']]=motion.arr[ch['values_file']]
    np.savez_compressed(out/'motion-keys.npz',DeepKneeProbe_times=times.astype(np.float32),
                        DeepKneeProbe_rotations=qkeys,DeepKneeProbe_translations=tkeys)
    referenced=np.zeros(len(motion.pos),bool);referenced[np.unique(motion.model.faces)]=True
    boots={side:np.flatnonzero((motion.pos[:,0]*sign>0)&(motion.pos[:,1]<-.60)&referenced) for side,sign in [('L',1),('R',-1)]}
    rows=[];support_samples={'L':[],'R':[]}
    for time_s in np.linspace(0,6,1441):
        q,t=interpolate_keys(times.astype(np.float32),qkeys,tkeys,time_s);g=globals_from_keys(motion,q,t)
        active='L' if .5<time_s<2.5 else 'R' if 3.5<time_s<5.5 else None
        row={'time_s':float(time_s),'active_side':active,'sides':{}}
        for side in ['L','R']:
            h,k,a=[g[motion.ids[n+'.'+side],:3,3] for n in ['UpperLeg','LowerLeg','Foot']]
            u=k-h;v=a-k;vertices=skin(motion,g,boots[side]);low=int(np.argmin(vertices[:,1]))
            row['sides'][side]={'knee_flexion_deg':float(np.degrees(np.arccos(np.clip(u@v/np.linalg.norm(u)/np.linalg.norm(v),-1,1)))),
                'thigh_forward_from_vertical_down_deg':float(np.degrees(np.arctan2(u[2],-u[1]))),
                'boot_minimum_clearance_m':float(vertices[low,1]-motion.floor),
                'lowest_boot_accessor_row':int(boots[side][low]),'ankle_position':a.tolist()}
            if side!=active:
                contact=skin(motion,g,motion.sole_ids[side]);support_samples[side].append(contact)
        rows.append(row)
    report={'status':'SEPARATE_DEEP_KNEE_DIAGNOSTIC_NOT_APPROVED','motion_keys_sha256':sha(out/'motion-keys.npz'),
            'preview_skin_sha256':motion.preview_sha,'duration_s':6,'sample_count':1441,'sample_rate_hz':240,
            'target':'Each knee reaches115deg with the tested thigh15deg forward; opposite actual sole planted. Source geometry unchanged. This is not a gameplay or balance-certified motion.',
            'source_floor_y_m':motion.floor,'all_leg_IK_overreach_count':len(motion.reach),'sides':{},'rows':rows}
    for side in ['L','R']:
        maximum=max(rows,key=lambda x:x['sides'][side]['knee_flexion_deg'])
        samples=np.stack(support_samples[side]);delta=samples[:,:,[0,2]]-samples[0][:,[0,2]]
        report['sides'][side]={'maximum_knee_flexion_deg':maximum['sides'][side]['knee_flexion_deg'],
            'peak_time_s':maximum['time_s'],'peak_thigh_angle_deg':maximum['sides'][side]['thigh_forward_from_vertical_down_deg'],
            'peak_boot_clearance_m':maximum['sides'][side]['boot_minimum_clearance_m'],
            'minimum_boot_clearance_m':min(x['sides'][side]['boot_minimum_clearance_m'] for x in rows),
            'maximum_support_sole_horizontal_displacement_m':float(np.linalg.norm(delta,axis=2).max())}
    write(out/'measurements.json',report)
    # Actual multi-angle peak views retain every source triangle.
    from PIL import Image,ImageDraw
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    center=(motion.pos.min(0)+motion.pos.max(0)).astype(float)/2;images=[]
    for side,time_s in [('L',1.5),('R',4.5)]:
        q,t=interpolate_keys(times.astype(np.float32),qkeys,tkeys,time_s);g=globals_from_keys(motion,q,t);p,n=skin(motion,g,normals=True)
        proxy=SimpleNamespace(path=motion.model.path,faces=motion.model.faces,uv=motion.model.uv,tex=motion.model.tex,pose=lambda *args:(p,n))
        for view,angle in [('front',0),('left',90),('right',-90),('back',180)]:
            path=out/f'{side}-{view}.png';im=renderer.render(proxy,path,angle=angle,elevation=0,size=(640,720),center=center,span=2.5,
                caption=f'DeepKneeProbe {side}115deg | {time_s:.2f}s | {view} | VIRTUAL')
            draw=ImageDraw.Draw(im);y=-(motion.floor-center[1])*(720-65)/2.5+360;draw.line([(0,y),(640,y)],fill='#668397',width=1);im.save(path);images.append(path)
    composite=Image.new('RGB',(4*480,2*540),'#17212c')
    for i,path in enumerate(images):composite.paste(Image.open(path).resize((480,540)),((i%4)*480,(i//4)*540))
    composite.save(out/'both-knees-four-views.jpg')
    print(json.dumps({k:v for k,v in report.items() if k!='rows'},indent=2),flush=True)


def render(label):
    from PIL import Image,ImageDraw
    out=OUT/label;motion=JogMotion(json.loads((out/'spec.json').read_text()))
    data=np.load(out/'motion-keys.npz');period=motion.spec['period_s']
    dest=out/'renders';dest.mkdir(exist_ok=True)
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    views=[('front',0),('left_side',90),('right_side',-90)]
    manifest={'motion_keys_sha256':sha(out/'motion-keys.npz'),'preview_skin_sha256':motion.preview_sha,
              'actual_frames':48,'period_s':period,'sample_rate_hz':60,'fixed_source_floor_y':motion.floor,
              'no_per_frame_vertical_correction':True,'all_source_triangles_retained':True,'sequences':[]}
    for clip in ['Run','RunForward']:
        for view,angle in (views if clip=='Run' else views[1:]):
            folder=dest/clip/view;folder.mkdir(parents=True,exist_ok=True);files=[]
            center=(motion.model.pos.min(0)+motion.model.pos.max(0)).astype(float)/2;span=2.50
            if clip=='RunForward':
                travel=motion.spec['stance_sweep_m']/motion.spec['duty_factor'];center[2]+=travel/2;span=2.90
            for i,time_s in enumerate(np.arange(48)*period/48):
                q,t=interpolate_keys(data[clip+'_times'],data[clip+'_rotations'],data[clip+'_translations'],time_s)
                g=globals_from_keys(motion,q,t);p,n=skin(motion,g,normals=True)
                proxy=SimpleNamespace(path=motion.model.path,faces=motion.model.faces,uv=motion.model.uv,tex=motion.model.tex,pose=lambda *args:(p,n))
                path=folder/f'{i:04}.png'
                im=renderer.render(proxy,path,angle=angle,elevation=0,size=(640,720),center=center,span=span,
                    caption=f'{label} | {clip} {time_s:.3f}s | {view} | VIRTUAL')
                # Fixed orthographic ground reference; no posed-height fit.
                draw=ImageDraw.Draw(im);ground_y=-(motion.floor-center[1])*(720-65)/span+720/2
                draw.line([(0,ground_y),(640,ground_y)],fill='#668397',width=1)
                im.save(path)
                files.append(path)
            sheet=Image.new('RGB',(8*320,6*360),'#17212c')
            for i,path in enumerate(files):sheet.paste(Image.open(path).resize((320,360)),((i%8)*320,(i//8)*360))
            montage=dest/clip/(view+'-all-frames.jpg');sheet.save(montage)
            video=dest/clip/(view+'.mp4')
            subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-framerate','60','-i',str(folder/'%04d.png'),'-c:v','libx264','-pix_fmt','yuv420p',str(video)],check=True)
            manifest['sequences'].append({'clip':clip,'view':view,'frames':len(files),'montage':str(montage.relative_to(out)),
                'video':str(video.relative_to(out)),'video_sha256':sha(video),'frame_sha256':[sha(x) for x in files]})
            write(dest/'manifest.json',manifest);print(json.dumps(manifest['sequences'][-1])[:300],flush=True)


def foot_views(label):
    from PIL import Image,ImageDraw
    out=OUT/label;motion=JogMotion(json.loads((out/'spec.json').read_text()));data=np.load(out/'motion-keys.npz')
    folder=out/'foot_contact_views';folder.mkdir(exist_ok=True)
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    manifest={'motion_keys_sha256':sha(out/'motion-keys.npz'),'preview_skin_sha256':motion.preview_sha,
              'fixed_world_camera_per_side':True,'fixed_floor_y':motion.floor,'all_source_triangles_retained':True,'frames':[]}
    images=[]
    for side,sign,offset in [('L',1,0),('R',-1,.4)]:
        times=np.array([.2041666667,.2375,.2708333333,.3333333333])+offset
        q,t=interpolate_keys(data['RunForward_times'],data['RunForward_rotations'],data['RunForward_translations'],times[0]);g=globals_from_keys(motion,q,t)
        roi=np.flatnonzero((motion.pos[:,0]*sign>0)&(motion.pos[:,1]<-.66));v=skin(motion,g,roi)
        center=(v.min(0)+v.max(0))/2;span=.52
        for time_s in times:
            q,t=interpolate_keys(data['RunForward_times'],data['RunForward_rotations'],data['RunForward_translations'],time_s);g=globals_from_keys(motion,q,t);p,n=skin(motion,g,normals=True)
            proxy=SimpleNamespace(path=motion.model.path,faces=motion.model.faces,uv=motion.model.uv,tex=motion.model.tex,pose=lambda *args:(p,n))
            for view,angle in [('side',sign*90),('quarter',sign*45)]:
                path=folder/f'{side}-{time_s:.6f}-{view}.png'
                im=renderer.render(proxy,path,angle=angle,elevation=0,size=(640,720),center=center,span=span,
                    caption=f'{label} | {side} toe-off {time_s:.4f}s | {view}')
                draw=ImageDraw.Draw(im);y=-(motion.floor-center[1])*(720-65)/span+360
                draw.line([(0,y),(640,y)],fill='#9db5c5',width=1)
                # Actual fixed-world tick marks make motion visible without
                # introducing a moving tracking-camera reference.
                az=np.radians(angle);right=np.array([np.cos(az),0,-np.sin(az)])
                for z in np.arange(-1.5,2,.01):
                    point=np.array([center[0],motion.floor,z]);x=(point-center)@right*(720-65)/span+320
                    if 0<=x<640:draw.line([(x,y),(x,y+5)],fill='#7991a4',width=1)
                im.save(path);images.append(path)
                manifest['frames'].append({'side':side,'time_s':float(time_s),'view':view,'path':str(path.relative_to(out)),'sha256':sha(path)})
    sheet=Image.new('RGB',(4*480,4*540),'#17212c')
    for i,path in enumerate(images):sheet.paste(Image.open(path).resize((480,540)),((i%4)*480,(i//4)*540))
    sheet.save(folder/'fixed-world-contact-sixteen-views.jpg');write(folder/'manifest.json',manifest)
    print(json.dumps({'frames':len(images),'path':str(folder/'fixed-world-contact-sixteen-views.jpg')}),flush=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('stage',choices=['build','measure','render','foot-views','tracking','actual-contact','deep-probe'])
    parser.add_argument('--label',default='trial_01');parser.add_argument('--spec')
    parser.add_argument('--preview-skin',choices=list(PREVIEW_SKINS))
    args=parser.parse_args();OUT.mkdir(parents=True,exist_ok=True)
    if args.stage=='build':
        spec=json.loads(Path(args.spec).read_text()) if args.spec else DEFAULT.copy()
        if args.preview_skin:spec['preview_skin']=args.preview_skin
        build(args.label,spec)
    elif args.stage=='measure':measure(args.label)
    elif args.stage=='tracking':tracking(args.label)
    elif args.stage=='actual-contact':actual_contact(args.label)
    elif args.stage=='foot-views':foot_views(args.label)
    elif args.stage=='deep-probe':deep_probe(args.label)
    else:render(args.label)

if __name__=='__main__':main()
