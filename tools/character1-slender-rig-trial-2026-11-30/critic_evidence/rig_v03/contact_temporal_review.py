from pathlib import Path
import sys,math,json,hashlib
import numpy as np
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1];sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
SRC=ROOT/'local_rig/character1-slender-rig-v03.glb';EXPECTED='4d8ed29fd568c6689c33d8e18d5f6f3b7998fd2a5eb370a6102c482ba24d9c7a';assert hashlib.sha256(SRC.read_bytes()).hexdigest()==EXPECTED
m=GLB(SRC);rest,_=m.pose();floor=float(rest[:,1].min());node={v['name']:i for i,v in enumerate(m.j['nodes']) if 'name'in v};idx={v['name']:i for i,v in enumerate(m.j['animations'])};intent=json.loads((ROOT/'local_rig/repaired_rig_v01/contact-intent.json').read_text())
sole={s:np.flatnonzero((rest[:,1]<floor+.065)&(rest[:,0]*sgn>0)) for s,sgn in [('L',1),('R',-1)]};bottom={s:np.flatnonzero((rest[:,1]<floor+.018)&(rest[:,0]*sgn>0)) for s,sgn in [('L',1),('R',-1)]}
def summary(a):
 a=np.asarray(a);return {'min':float(a.min()),'median':float(np.median(a)),'p95':float(np.percentile(a,95)),'max':float(a.max())} if a.size else None

def groups(v):
 q=np.flatnonzero(v);return np.split(q,np.flatnonzero(np.diff(q)>1)+1) if len(q) else []
result={'candidate_sha256':EXPECTED,'ground_y':floor,'rate_minimum_hz':120,'physical_sole_mask':'Original source position Y < floor+0.065, separated by X sign; whole-character floor separately scanned. All sole-mask vertices are evaluated, not selected weight colors.','sole_vertices':{s:len(v) for s,v in sole.items()},'mode':'Paired Forward is ground/world-contact reference. In-place is not penalized for intended treadmill travel.','clips':{},'not_approved':['Full-surface self-collision','Visual quality','Transitions','Finger function']}
for base,duty,speed in [('Walk',.62,.48/(.62*1.2)),('Run',.40,.60/(.40*.8))]:
 ai=idx[base]; fi=idx[base+'Forward'];duration=m.duration(ai);times=np.unique(np.r_[np.linspace(0,duration,math.ceil(duration*120)+1), *[m.acc(s['input'])[:,0] for s in m.j['animations'][ai]['samplers']]])
 # Dense union includes every exported key as well as >=120Hz samples.
 feet={s:[] for s in sole}; knees={s:[] for s in sole};hips=[];roots=[]; parity=[];angles={s:[] for s in sole};rows=[]
 for t in times:
  p,n=m.pose(fi,float(t));q,_=m.pose(ai,float(t));g=m.globals(fi,float(t));shift=g[node['Root'],:3,3]-m.globals(ai,float(t))[node['Root'],:3,3];delta=p-q-shift;parity.append(float(np.max(np.abs(delta))));hips.append(g[node['Hips'],:3,3]);roots.append(g[node['Root'],:3,3]);row={'time':float(t),'floor_min':float(p[:,1].min()-floor)}
  for s in sole:
   feet[s].append(p[sole[s]]);hip=g[node['UpperLeg.'+s],:3,3];knee=g[node['LowerLeg.'+s],:3,3];ankle=g[node['Foot.'+s],:3,3];a=knee-hip;b=ankle-knee;flex=math.degrees(math.acos(np.clip(np.dot(a,b)/(np.linalg.norm(a)*np.linalg.norm(b)),-1,1)));knees[s].append(flex)
   bot=bottom[s];centers=[]
   for mask in [rest[bot,2]<.03,(rest[bot,2]>.06)&(rest[bot,2]<.15),rest[bot,2]>.17]:centers.append(p[bot[mask]].mean(0))
   h,b,tpos=centers;v1=b-h;v2=tpos-b;cross=np.cross(v1,v2);ang=math.degrees(math.atan2(float(cross[0])*(1 if s=='L' else 1),float(np.dot(v1,v2))));angles[s].append(ang)
   row[s]={'sole_min_height':float(p[sole[s],1].min()-floor),'knee_flexion_deg':flex,'foot':ankle.tolist(),'knee':knee.tolist(),'physical_sole_longitudinal_bend_deg':ang}
  rows.append(row)
 hips=np.array(hips); roots=np.array(roots);clip={'duration':duration,'times':times.tolist(),'samples_including_all_keys':len(times),'declared_speed':speed,'declared_stance_duty':duty,'max_forward_inplace_pose_equivalence_error':max(parity),'root_net_travel':(roots[-1]-roots[0]).tolist(),'hip_height_above_floor':summary(hips[:,1]-floor),'hip_vertical_excursion':float(np.ptp(hips[:,1])),'frames':rows,'feet':{}}
 arrays={'times':times,'hips':hips,'roots':roots}
 for s,offset in [('L',0),('R',.5)]:
  f=np.array(feet[s]);arrays[s+'_sole_positions_forward']=f; arrays[s+'_source_sole_vertices']=sole[s]
  phase=(times/duration+offset)%1;stance=phase<duty;heights=f[:,:,1]-floor;minh=heights.min(1);vel=np.diff(f,axis=0)/np.diff(times)[:,None,None];hv=np.linalg.norm(vel[:,:,[0,2]],axis=2);pair_stance=stance[:-1]&stance[1:];near=(heights[:-1]<=.003)&(heights[1:]<=.003)&(heights[:-1]>=-.001)&(heights[1:]>=-.001)&pair_stance[:,None]
  records=intent[base]['samples'];kt=np.linspace(0,duration,len(records));pitch=np.interp(times,kt,[v[s]['pitch'] for v in records]);toe=np.interp(times,kt,[v[s]['toe_pitch'] for v in records]);flat=(np.abs(pitch)<.02)&(np.abs(toe)<.02)&stance;flatnear=near & flat[:-1,None]&flat[1:,None]
  allv=hv[near]; flatv=hv[flatnear];slipw=None
  if near.any():
   q=np.where(near,hv,-1);k,j=np.unravel_index(np.argmax(q),q.shape);slipw={'interval':[float(times[k]),float(times[k+1])],'original_vertex':int(sole[s][j]),'speed':float(hv[k,j]),'height_endpoints':[float(heights[k,j]),float(heights[k+1,j])],'positions':[f[k,j].tolist(),f[k+1,j].tolist()]}
  dw={'displacement':0}
  for j in range(len(sole[s])):
   for seg in groups(near[:,j]):
    if len(seg)<2:continue
    a,b=seg[0],seg[-1]+1;dist=float(np.linalg.norm((f[b,j]-f[a,j])[[0,2]]))
    if dist>dw['displacement']:dw={'displacement':dist,'original_vertex':int(sole[s][j]),'time_interval':[float(times[a]),float(times[b])],'positions':[f[a,j].tolist(),f[b,j].tolist()]}
  miss=np.flatnonzero(stance&(minh>.003));neg=np.flatnonzero(minh<0);k=int(np.argmin(minh));stanceknees=np.array(knees[s])[stance]
  clip['feet'][s]={'minimum_sole_height':float(minh.min()),'minimum_sole_witness':{'time':float(times[k]),'original_vertex':int(sole[s][np.argmin(heights[k])])},'maximum_stance_sole_height':float(minh[stance].max()),'stance_samples_above_3mm':len(miss),'stance_unsupported_times':times[miss].tolist(),'penetrating_samples':len(neg),'knee_flexion_all_deg':summary(knees[s]),'knee_flexion_stance_deg':summary(stanceknees),'physical_sole_bend_deg':summary(angles[s]),'near_ground_stance_horizontal_speed_m_s':summary(allv),'flat_stance_horizontal_speed_m_s':summary(flatv),'maximum_near_contact_speed_witness':slipw,'maximum_contiguous_near_contact_drift':dw}
 # Endpoint and one-sided velocity at decreasing eps; translations compensated for Forward.
 endpoint={}
 for nm in [base,base+'Forward']:
  a=idx[nm];p0,_=m.pose(a,0);pe,_=m.pose(a,duration);travel=m.globals(a,duration)[node['Root'],:3,3]-m.globals(a,0)[node['Root'],:3,3];res=pe-p0-travel;errs=[]
  for eps in [.002,.001,.0001]:
   pn,_=m.pose(a,eps);pp,_=m.pose(a,duration-eps);jump=(pn-p0)/eps-(pe-pp)/eps;mag=np.linalg.norm(jump,axis=1);j=int(mag.argmax());errs.append({'epsilon':eps,'maximum_velocity_jump_m_s':float(mag[j]),'vertex':j,'rest_position':rest[j].tolist(),'velocity_start':((pn[j]-p0[j])/eps).tolist(),'velocity_end':((pe[j]-pp[j])/eps).tolist()})
  endpoint[nm]={'pose_error_modulo_declared_root_translation_max':float(np.linalg.norm(res,axis=1).max()),'root_translation':travel.tolist(),'endpoint_velocity':errs}
 clip['loop']=endpoint
 result['clips'][base]=clip
 np.savez_compressed(HERE/(base.lower()+'-contact-traces.npz'),**arrays)
 (HERE/'contact-temporal-review.partial.json').write_text(json.dumps(result,indent=2)+'\n')
 print(json.dumps({'clip':base,'samples':len(times),'hip_height':clip['hip_height_above_floor'],'feet':clip['feet'],'loop':endpoint}),flush=True)
result['candidate_hash_unchanged']=hashlib.sha256(SRC.read_bytes()).hexdigest()==EXPECTED
(HERE/'contact-temporal-review.json').write_text(json.dumps(result,indent=2)+'\n')
