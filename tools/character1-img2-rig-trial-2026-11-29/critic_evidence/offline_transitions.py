import sys,pathlib,json,hashlib,math,subprocess
import numpy as np
from scipy.spatial.transform import Rotation
sys.path.insert(0,str(pathlib.Path(__file__).parent))
from full_cycle import GLB,render,sheet
candidate=pathlib.Path(sys.argv[1]);reference=pathlib.Path(sys.argv[2]);out=pathlib.Path(sys.argv[3]);out.mkdir(parents=True,exist_ok=True)
models={'candidate':GLB(candidate),'source':GLB(reference)}
T=.20
def mix_pose(m,afrom,ato,t,initial):
 u=np.clip(t/T,0,1);w=3*u*u-2*u*u*u;dfrom=m.duration(afrom);dto=m.duration(ato)
 phase=initial+t/dfrom+(1/dto-1/dfrom)*T*(u**3-.5*u**4)
 ga=m.globals(afrom,float((phase%1)*dfrom));gb=m.globals(ato,float((phase%1)*dto));parents={c:i for i,n in enumerate(m.j['nodes']) for c in n.get('children',[])}
 if w==0:g=ga
 elif w==1:g=gb
 else:
  la=np.array([np.linalg.inv(ga[parents[i]])@ga[i] if i in parents else ga[i] for i in range(len(ga))]);lb=np.array([np.linalg.inv(gb[parents[i]])@gb[i] if i in parents else gb[i] for i in range(len(gb))]);sa=np.linalg.norm(la[:,:3,:3],axis=1);sb=np.linalg.norm(lb[:,:3,:3],axis=1)
  qa=Rotation.from_matrix(la[:,:3,:3]/sa[:,None,:]).as_quat();qb=Rotation.from_matrix(lb[:,:3,:3]/sb[:,None,:]).as_quat();dot=np.sum(qa*qb,axis=1);qb[dot<0]*=-1;dot=np.abs(dot);theta=np.arccos(np.clip(dot,-1,1));sn=np.sin(theta)
  f1=np.full(len(qa),1-w);f2=np.full(len(qa),w);mask=sn>1e-5;f1[mask]=np.sin((1-w)*theta[mask])/sn[mask];f2[mask]=np.sin(w*theta[mask])/sn[mask];q=qa*f1[:,None]+qb*f2[:,None];q/=np.linalg.norm(q,axis=1)[:,None]
  local=np.repeat(np.eye(4)[None],len(ga),axis=0);local[:,:3,:3]=Rotation.from_quat(q).as_matrix()*((1-w)*sa+w*sb)[:,None,:];local[:,:3,3]=(1-w)*la[:,:3,3]+w*lb[:,:3,3];gl=[None]*len(ga)
  def calc(i):
   if gl[i] is None:gl[i]=calc(parents[i])@local[i] if i in parents else local[i]
   return gl[i]
  for i in range(len(gl)):calc(i)
  g=np.array(gl)
 mats=g[m.skin['joints']]@m.ibm;b=np.einsum('vk,vkij->vij',m.weights,mats[m.joints]);p=np.einsum('vij,vj->vi',b[:,:3,:3],m.pos)+b[:,:3,3];normal_matrix=np.linalg.inv(b[:,:3,:3]).transpose(0,2,1);n=np.einsum('vij,vj->vi',normal_matrix,m.norm);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
 return p,n,{'phase':float(phase),'weight':float(w)}
manifest={'candidate':{'path':str(candidate.resolve()),'sha256':hashlib.sha256(candidate.read_bytes()).hexdigest()},'source':{'path':str(reference.resolve()),'sha256':hashlib.sha256(reference.read_bytes()).hexdigest()},'mixer':'Offline local TRS linear translation/scale + shortest-arc quaternion rotation blend; 0.20s smoothstep weight, common locomotion phase advances at smoothly blended cadence. Same mixer/timing on source.','scope':'Only tested offline crossfades; no Godot/runtime integration, arbitrary phases or world-speed contact guarantee.','transitions':[]}
cache={};rest=models['candidate'].pose()[0];lower=rest[:,1]<.55
for fr,to in [('Walk','Run'),('Run','Walk')]:
 for initial in [0.,.5]:
  name=f'{fr}_to_{to}_phase{initial:.1f}';folder=out/name;folder.mkdir(exist_ok=True);ev=[];surfaces=[]
  for ti,t in enumerate(np.linspace(0,T,25)):
   result={}
   for version,m in models.items():
    af=next(i for i,a in enumerate(m.j['animations']) if a['name']==fr);at=next(i for i,a in enumerate(m.j['animations']) if a['name']==to);p,n,meta=mix_pose(m,af,at,float(t),initial);result[version]=(p,n);cache[(version,name,ti)]=(p,n)
   pc,nc=result['candidate'];ps,ns=result['source'];surfaces.append(pc.astype(np.float32));ev.append({'t':float(t),**meta,'floor_min_candidate_m':float(pc[:,1].min()),'floor_min_source_m':float(ps[:,1].min()),'max_lower_surface_delta_m':float(np.linalg.norm(pc[lower]-ps[lower],axis=1).max()),'max_all_surface_delta_m':float(np.linalg.norm(pc-ps,axis=1).max())})
  np.savez_compressed(folder/'candidate_surface_120hz.npz',positions=np.array(surfaces),times=np.linspace(0,T,25))
  views=[('front',0,np.array([0,.86,0]),2.02),('side',90,np.array([0,.86,0]),2.02),('legs_front',0,np.array([0,.5,0]),1.29),('legs_side',90,np.array([0,.5,0]),1.29)]
  files={v:[] for v,_,_,_ in views}
  for frame,ti in enumerate(range(0,25,2)):
   t=ti/120;p,n=cache[('candidate',name,ti)]
   for v,az,center,span in views:
    d=folder/v;d.mkdir(exist_ok=True);f=d/f'{frame:04d}.png';render(models['candidate'],p,n,az,center,span,size=(540,640),label=f'{name} {t:.4f}s {v}').save(f);files[v].append(f)
  for v,fs in files.items():
   sheet(fs,folder/f'{v}_frames.jpg',columns=7,thumb=(270,320));subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate','60','-i',str(folder/v/'%04d.png'),'-c:v','libx264','-crf','20','-pix_fmt','yuv420p',str(folder/f'{v}.mp4')],check=True)
  for ti in [0,12,24]:
   p,n=cache[('source',name,ti)];render(models['source'],p,n,90,np.array([0,.5,0]),1.29,size=(640,640),label=f'SOURCE same mixer {name} {ti/120:.4f}s').save(folder/f'source_side_{ti}.png')
  manifest['transitions'].append({'name':name,'from':fr,'to':to,'initial_phase':initial,'duration':T,'sample_hz':120,'samples':25,'metrics':ev,'frame_sheets':[str(folder/f'{v}_frames.jpg') for v in files],'surface_positions':str(folder/'candidate_surface_120hz.npz')})
(out/'manifest.json').write_text(json.dumps(manifest,indent=2));print(out/'manifest.json')
