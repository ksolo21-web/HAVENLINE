import sys,pathlib,json,math,hashlib
import numpy as np
from scipy.spatial.transform import Rotation
sys.path.insert(0,str(pathlib.Path(__file__).parent))
from full_cycle import GLB,render,sheet
p=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True);m=GLB(p)
names=[n.get('name',str(i)) for i,n in enumerate(m.j['nodes'])];parents={c:i for i,n in enumerate(m.j['nodes']) for c in n.get('children',[])}
result={'candidate':{'path':str(p.resolve()),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()},'joints':[names[n] for n in m.skin['joints']],'clips':[],'limitations':['Numerical extrema are diagnostics; accompanying actual rendered subframes require visual judgment.']}
for ai,a in enumerate(m.j['animations']):
 end=m.duration(ai);tt=np.linspace(0,end,math.ceil(end*240)+1);dt=tt[1];gg=np.array([m.globals(ai,float(t)) for t in tt]);valid=bool(np.isfinite(gg).all());joints=m.skin['joints'];pos=gg[:,joints][:,:,:3,3];v=np.diff(pos,axis=0)/dt;dv=np.diff(v,axis=0)/dt
 rotations=Rotation.from_matrix(gg[:,joints,:3,:3].reshape(-1,3,3)).as_quat().reshape(len(tt),len(joints),4)
 omega=[]
 for q1,q2 in zip(rotations[:-1],rotations[1:]):omega.append((Rotation.from_quat(q2)*Rotation.from_quat(q1).inv()).as_rotvec()/dt)
 omega=np.array(omega);domega=np.diff(omega,axis=0)/dt
 channel_checks=[]
 for ch in a['channels']:
  sm=a['samplers'][ch['sampler']];times=m.acc(sm['input']).ravel();values=m.acc(sm['output']);kind=ch['target']['path'];entry={'joint':names[ch['target']['node']],'path':kind,'keys':len(times),'strict_time_increase':bool((np.diff(times)>0).all()),'finite_values':bool(np.isfinite(values).all()),'interpolation':sm.get('interpolation','LINEAR'),'min':values.min(0).tolist(),'max':values.max(0).tolist()}
  if kind=='rotation':entry['max_quaternion_norm_error']=float(np.max(np.abs(np.linalg.norm(values,axis=1)-1)))
  channel_checks.append(entry)
 clip={'name':a['name'],'finite_global_matrices':valid,'sample_hz':240,'samples':len(tt),'channels':channel_checks,'joint_extrema':[],'limb_extrema_views':[]}
 for ji,node in enumerate(joints):
  name=names[node];ka=int(np.argmax(np.linalg.norm(dv[:,ji],axis=1)));kr=int(np.argmax(np.linalg.norm(domega[:,ji],axis=1)));parent=parents.get(node);length=np.linalg.norm(gg[:,node,:3,3]-gg[:,parent,:3,3],axis=1) if parent is not None else np.zeros(len(tt))
  clip['joint_extrema'].append({'name':name,'max_linear_velocity_m_s':float(np.linalg.norm(v[:,ji],axis=1).max()),'max_linear_acceleration_m_s2':float(np.linalg.norm(dv[ka,ji])),'linear_extreme_t':float(tt[ka+1]),'max_angular_acceleration_rad_s2':float(np.linalg.norm(domega[kr,ji])),'angular_extreme_t':float(tt[kr+1]),'parent_distance_range_m':[float(length.min()),float(length.max())],'loop_velocity_difference_m_s':float(np.linalg.norm(v[-1,ji]-v[0,ji]))})
 for side in ['L','R']:
  for chain,bones in [('arm',['UpperArm.','Forearm.','Hand.']),('leg',['Thigh.','Shin.','Foot.','Toe.'])]:
   subset=[(j,n) for j,n in enumerate(joints) if names[n] in [b+side for b in bones]];ji,node=max(subset,key=lambda jn:np.linalg.norm(domega[:,jn[0]],axis=1).max());k=int(np.argmax(np.linalg.norm(domega[:,ji],axis=1)))+1;paths=[]
   for step in [-2,-1,0,1,2]:
    kk=max(0,min(len(tt)-1,k+step));t=float(tt[kk]);pp,nn=m.pose(ai,t);center=np.mean(gg[kk,[n for j,n in subset],:3,3],axis=0);center[1]+=.08
    if chain=='arm':span=.72
    else:span=.92
    f=out/f'{a["name"]}_{chain}_{side}_{step+2}.png';render(m,pp,nn,90 if side=='L' else -90,center,span,size=(600,700),label=f'{a["name"]} {chain}.{side} {t:.6f}s').save(f);paths.append(f)
   f=out/f'{a["name"]}_{chain}_{side}_extrema.jpg';sheet(paths,f,columns=5,thumb=(300,350));clip['limb_extrema_views'].append({'chain':chain+'.'+side,'joint':names[node],'time':float(tt[k]),'sheet':str(f)})
 result['clips'].append(clip)
(out/'temporal-structure.json').write_text(json.dumps(result,indent=2));print(out/'temporal-structure.json')
