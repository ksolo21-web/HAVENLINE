#!/usr/bin/env python3
"""Phase-shaped pelvis trials: retain foot paths and the rig's full bend tests."""
from pathlib import Path
import sys,json,shutil,hashlib
import numpy as np
from scipy.spatial.transform import Rotation as R
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'local_rig'));sys.path.insert(0,str(ROOT/'pipeline_tools'));sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from build_motion import Motion
from render_glb import GLB,render,sheet
import triangle_collision as C

class TrialMotion(Motion):
 def __init__(self,out,amplitude,midcoat=False):super().__init__(out);self.amplitude=amplitude;self.midcoat=midcoat
 def gait(self,p,period,run,forward=False):
  contacts=super().gait(p,period,run,False)
  if run:
   phase=p%.5;u=(phase-.20)/.13;delta=self.amplitude*np.cos(np.pi*u/2)**2 if abs(u)<1 else 0.
   self.t[self.ids['Hips'],1]+=delta;self.clear()
   for side,offset in [('L',0),('R',.5)]:contacts[side]=self.leg(side,(p+offset)%1,period,run)
   self.correctives()
  for side in ['L','R']:
   uq=self.calc(self.ids['UpperLeg.'+side])[1];lq=self.calc(self.ids['LowerLeg.'+side])[1];mid=uq*R.from_rotvec(.5*(uq.inv()*lq).as_rotvec());self.t[self.ids['KneeSupport.'+side]]=self.local[self.ids['KneeSupport.'+side]];self.global_q('KneeSupport.'+side,mid)
   if self.midcoat:
    hq=self.calc(self.ids['Hips'])[1];mid=hq*R.from_rotvec(.5*(hq.inv()*uq).as_rotvec());self.t[self.ids['FrontHem.'+side]]=self.local[self.ids['FrontHem.'+side]];self.global_q('FrontHem.'+side,mid)
  if forward:self.t[self.ids['Root'],2]+=contacts['L']['virtual_forward_speed']*period*p;self.clear()
  return contacts

def dense(model,joints,weights):
 out=np.zeros((len(model.pos),len(model.skin['joints'])));np.add.at(out,(np.arange(len(model.pos))[:,None],joints),weights);return out

def main():
 midcoat='--midcoat' in sys.argv
 out=ROOT/('evidence/rig_v05/run_posture_midcoat_fit' if midcoat else 'evidence/rig_v05/run_posture_fit');out.mkdir(parents=True,exist_ok=True);payload=ROOT/'local_rig/run_posture_trial_payload';payload.mkdir(exist_ok=True)
 for name in ['rig.json','bind_mesh.npz','weights.npz','semantics.json']:shutil.copyfile(ROOT/'local_rig/repaired_rig_v03_correctives'/name,payload/name)
 model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb');base=dense(model,model.joints,model.weights);comb=base.copy()
 for file in ['evidence/rig_v05/limb_weight_fit/proposal-0.18-0.npz','evidence/rig_v05/knee_midbend_fit/weights-0.14.npz','evidence/rig_v05/boot_blend_fit-0.715/weights-0.17.npz']:
  a=np.load(ROOT/file);proposal=dense(model,a['joints'],a['weights']);changed=np.max(np.abs(proposal-base),axis=1)>1e-7;comb[changed]=proposal[changed]
 coat=np.load(ROOT/'evidence/rig_v05/garment_builder_review/virtual_support/C_virtual_weight_field.npz');inv=coat['original_to_unique'];safe=np.maximum(inv,0);free=(inv>=0)&coat['free_mask'][safe];cdense=dense(model,coat['joints'][safe],coat['weights'][safe]);comb[free]=cdense[free]
 if midcoat:
  ids={model.j['nodes'][j]['name']:i for i,j in enumerate(model.skin['joints'])};h=cdense[:,ids['Hips']]+cdense[:,ids['Spine']];l=cdense[:,ids['UpperLeg.L']];r=cdense[:,ids['UpperLeg.R']];total=l+r;take=np.minimum(h,total);left=np.divide(l,total,out=np.zeros(len(l)),where=total>0);cdense[:,ids['Spine']]=0;cdense[:,ids['Hips']]=h-take;cdense[:,ids['UpperLeg.L']]=l-take*left;cdense[:,ids['UpperLeg.R']]=r-take*(1-left);cdense[:,ids['FrontHem.L']]=2*take*left;cdense[:,ids['FrontHem.R']]=2*take*(1-left);comb[free]=cdense[free]
 ji=np.argsort(comb,axis=1)[:,-4:][:,::-1];ww=np.take_along_axis(comb,ji,axis=1);ww/=ww.sum(1,keepdims=True);np.savez_compressed(out/'combined-virtual-weights.npz',joints=ji.astype(np.uint16),weights=ww.astype(np.float32));allreports=[]
 for amplitude in ([0.,.04,.08,.10] if midcoat else [.04,.06,.08,.10]):
  motion=TrialMotion(payload,amplitude,midcoat);measure=[]
  for phase in np.linspace(0,1,121):
   contacts=motion.gait(float(phase),.8,True);row={'phase':float(phase),'hips_y':float(motion.calc(motion.ids['Hips'])[0][1])}
   for side in ['L','R']:
    h=motion.calc(motion.ids['UpperLeg.'+side])[0];k=motion.calc(motion.ids['LowerLeg.'+side])[0];f=motion.calc(motion.ids['Foot.'+side])[0];u=k-h;v=f-k;angle=float(np.degrees(np.arccos(np.clip(u@v/np.linalg.norm(u)/np.linalg.norm(v),-1,1))));row[side]={'stance':contacts[side]['stance'],'knee_flexion_deg':angle}
   measure.append(row)
  stance=[r[s]['knee_flexion_deg'] for r in measure for s in ['L','R'] if r[s]['stance']];swing=[r[s]['knee_flexion_deg'] for r in measure for s in ['L','R'] if not r[s]['stance']];report={'amplitude':amplitude,'overreach_samples':len(motion.reach),'max_overreach':max([r['overreach'] for r in motion.reach],default=0),'stance_knee_deg':{'minimum':min(stance),'median':float(np.median(stance)),'maximum':max(stance)},'swing_knee_max_deg':max(swing),'measurements':measure,'poses':[]};print(json.dumps({k:v for k,v in report.items() if k not in ['measurements','poses']}),flush=True)
  if not motion.reach:
   for t in [.16,.20,.24,.56,.60,.64]:
    motion.gait(t/.8,.8,True);g=np.tile(np.eye(4),(len(motion.js),1,1))
    for j in range(len(motion.js)):pos,q=motion.calc(j);g[j,:3,:3]=q.as_matrix();g[j,:3,3]=pos
    mats=g@model.ibm;b=np.einsum('vk,vkij->vij',ww,mats[ji]);p=np.einsum('vij,vj->vi',b[:,:3,:3],model.pos)+b[:,:3,3];events,stats=C.scan(p,model.faces,np.ones(len(model.faces),bool));coat_events=[e for e in events.values() if free[model.faces[[e['face_a'],e['face_b']]]].any()];row={'time':t,'all_surface_events':len(events),'coat_events':len(coat_events),'top_coat':sorted(coat_events,key=lambda e:e['intersection_length_m'],reverse=True)[:12]};report['poses'].append(row);print(json.dumps({'amplitude':amplitude,**{k:v for k,v in row.items() if k!='top_coat'}}),flush=True)
  allreports.append(report);(out/'report.json').write_text(json.dumps({'candidate_sha256':hashlib.sha256((ROOT/'local_rig/character1-slender-rig-v05.glb').read_bytes()).hexdigest(),'scope':'Virtual builder trials. Same foot targets, duty factor, stride, periods and arm motion. Phase-shaped pelvis lift only where old stance dip had measured reach headroom; full deep-knee skin test remains separate. No final approval.','results':allreports},indent=2)+'\n')
if __name__=='__main__':main()
