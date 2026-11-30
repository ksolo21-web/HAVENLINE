"""Independent GLB sampler, hierarchy and per-influence skin evaluation.

Reads frozen exported bytes, not the author's motion function or preview pose
implementation. Sole contact handoff is allowed; numerical residuals are not an
invented exact-zero contact requirement.
"""
from pathlib import Path
import hashlib,json,math,sys
import numpy as np
from scipy.spatial.transform import Rotation
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
SRC=ROOT/'local_rig/character1-slender-body-trial-v06.glb'
SHA='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'

class ExportEvaluator:
    def __init__(self):
        assert hashlib.sha256(SRC.read_bytes()).hexdigest()==SHA
        self.m=GLB(SRC);m=self.m;nodes=m.j['nodes'];self.nodes=nodes
        self.names={n.get('name'):i for i,n in enumerate(nodes)}
        self.parents={c:i for i,n in enumerate(nodes)for c in n.get('children',[])}
        self.t=np.array([n.get('translation',[0,0,0])for n in nodes],float)
        self.q=np.array([n.get('rotation',[0,0,0,1])for n in nodes],float)
        self.s=np.array([n.get('scale',[1,1,1])for n in nodes],float)
        self.anim={}
        for a in m.j['animations']:
            channels=[]
            for c in a['channels']:
                sp=a['samplers'][c['sampler']]
                channels.append((c['target']['node'],c['target']['path'],m.acc(sp['input']).ravel().astype(float),m.acc(sp['output']).astype(float),sp.get('interpolation','LINEAR')))
            self.anim[a['name']]=channels
        self.duration={name:max(x[2][-1]for x in ch)for name,ch in self.anim.items()}
        self.used=np.unique(m.faces)

    def world(self,name,t,wrap=False):
        dur=self.duration[name];cycle=math.floor(t/dur)if wrap else 0
        if wrap:t-=cycle*dur
        tr,q,s=self.t.copy(),self.q.copy(),self.s.copy()
        for node,path,ts,vs,mode in self.anim[name]:
            if len(ts)==1:v=vs[0]
            else:
                tm=np.clip(t,ts[0],ts[-1]);i=min(max(0,np.searchsorted(ts,tm,side='right')-1),len(ts)-2)
                f=(tm-ts[i])/(ts[i+1]-ts[i]);a,b=vs[i].copy(),vs[i+1].copy()
                if mode=='STEP':v=a
                elif path=='rotation':
                    dot=float(a@b)
                    if dot<0:b=-b;dot=-dot
                    if dot>.9995:v=(1-f)*a+f*b
                    else:
                        theta=np.arccos(np.clip(dot,-1,1));v=(np.sin((1-f)*theta)*a+np.sin(f*theta)*b)/np.sin(theta)
                    v/=np.linalg.norm(v)
                else:v=(1-f)*a+f*b
            {'translation':tr,'rotation':q,'scale':s}[path][node]=v
        local=np.broadcast_to(np.eye(4),(len(self.nodes),4,4)).copy()
        local[:,:3,:3]=Rotation.from_quat(q).as_matrix()*s[:,None,:];local[:,:3,3]=tr
        for i,n in enumerate(self.nodes):
            if 'matrix'in n:local[i]=np.array(n['matrix'],float).reshape(4,4).T
        world=np.empty_like(local);done=set()
        def build(i):
            if i in done:return
            if i in self.parents:build(self.parents[i]);world[i]=world[self.parents[i]]@local[i]
            else:world[i]=local[i]
            done.add(i)
        for i in range(len(self.nodes)):build(i)
        if wrap and name.endswith('Forward'):
            root=self.names['Root'];travel=self.world(name,dur)[root,:3,3]-self.world(name,0)[root,:3,3]
            world[:,:3,3]+=cycle*travel
        return world

    def posed(self,name,t,rows=None,wrap=False):
        m=self.m;rows=self.used if rows is None else np.asarray(rows);world=self.world(name,t,wrap)
        matrices=world[m.skin['joints']]@m.ibm.astype(float);p=np.zeros((len(rows),3));source=m.pos[rows].astype(float)
        for j in range(4):
            a=matrices[m.joints[rows,j]]
            p+=m.weights[rows,j,None]*(np.einsum('nij,nj->ni',a[:,:3,:3],source)+a[:,:3,3])
        return p

def stat(x):
    x=np.asarray(x);return {'min':float(x.min()),'max':float(x.max()),'median':float(np.median(x))}

def main():
    e=ExportEvaluator();m=e.m;out=HERE/'independent_motion';out.mkdir(exist_ok=True)
    floor=-.9519140124320984;used=e.used;report={'candidate_sha256':SHA,'method':'Independent GLB channel interpolation, hierarchy matrices and per-influence skin accumulation; no author pose or key-building function.','floor_y_m':floor,'crosscheck':[],'clips':{},'loops':[],'limits':'Numerical observations accompany chronological actual renders. Fixed material samples may hand off as sole rolls. No friction simulation, runtime or arbitrary transition guarantee.'}
    for name in ['Walk','Run','DeepKneeProbe']:
        ai=next(i for i,a in enumerate(m.j['animations'])if a['name']==name)
        for t in [0,e.duration[name]*.13,e.duration[name]*.5,e.duration[name]*.91]:
            actual,_=m.pose(ai,t);ind=e.posed(name,t);report['crosscheck'].append({'clip':name,'time_s':t,'maximum_position_difference_m':float(np.linalg.norm(ind-actual[used],axis=1).max())})
    for name in ['Walk','WalkForward','Run','RunForward','DeepKneeProbe']:
        d=e.duration[name];p0=e.posed(name,0);p1=e.posed(name,d);root=e.names['Root'];travel=e.world(name,d)[root,:3,3]-e.world(name,0)[root,:3,3]
        derivatives=[]
        for h in [1/120,1/240,.001,.0001,.00001]:
            vin=(p1-e.posed(name,d-h))/h;vout=(e.posed(name,h)-p0)/h;delta=np.linalg.norm(vin-vout,axis=1);i=int(delta.argmax())
            derivatives.append({'interval_s':h,'maximum_secant_velocity_change_m_s':float(delta[i]),'source_row':int(used[i]),'source_position_m':m.pos[used[i]].tolist(),'incoming_velocity_m_s':vin[i].tolist(),'outgoing_velocity_m_s':vout[i].tolist()})
        report['loops'].append({'clip':name,'duration_s':d,'root_travel_m':travel.tolist(),'endpoint_max_after_root_translation_m':float(np.linalg.norm(p1-p0-travel,axis=1).max()),'velocity_observations':derivatives})
    for name,duty in [('WalkForward',.62),('RunForward',.42)]:
        d=e.duration[name];n=round(d*240);times=np.linspace(0,d,n+1);boot=used[m.pos[used,1]<-.60]
        positions=np.array([e.posed(name,t,boot)for t in times]);kin=[]
        for t in times:
            w=e.world(name,t);r={'time_s':float(t),'hips_height_m':float(w[e.names['Hips'],1,3]-floor),'sides':{}}
            for side,offset in [('L',0),('R',.5)]:
                hip,knee,ankle=[w[e.names[x+'.'+side],:3,3]for x in ['UpperLeg','LowerLeg','Foot']];a,b=hip-knee,ankle-knee
                r['sides'][side]={'knee_flexion_deg':float(180-np.degrees(np.arccos(np.clip(a@b/(np.linalg.norm(a)*np.linalg.norm(b)),-1,1)))),'phase':float((t/d+offset)%1)}
            kin.append(r)
        side_report={}
        for side,offset,sign in [('L',0,1),('R',.5,-1)]:
            rows=used[(m.pos[used,1]<-.90)&(m.pos[used,0]*sign>0)]
            # An entire stance interval including the right foot's cycle join.
            start=0 if side=='L'else d*.5;ts=np.linspace(start,start+d*duty,int(math.ceil(d*duty*240))+1)
            pp=np.array([e.posed(name,float(t),rows,wrap=True)for t in ts]);miny=pp[:,:,1].min(1);band=pp[:,:,1]-miny[:,None]<=.0002
            segments=[]
            for j,row in enumerate(rows):
                active=np.flatnonzero(band[:,j]);groups=np.split(active,np.flatnonzero(np.diff(active)>1)+1)
                for group in groups:
                    if len(group)<2:continue
                    q=pp[group,j];delta=q[:,[0,2]]-q[0,[0,2]];speed=np.linalg.norm(np.diff(q[:,[0,2]],axis=0),axis=1)/np.diff(ts[group])
                    segments.append({'row':int(row),'start_s':float(ts[group[0]]),'end_s':float(ts[group[-1]]),'samples':len(group),'max_horizontal_displacement_m':float(np.linalg.norm(delta,axis=1).max()),'max_horizontal_speed_m_s':float(speed.max()),'height_m':stat(q[:,1]-floor)})
            low_samples=[];h=1/1920
            for i,t in enumerate(ts):
                j=int(np.argmin(pp[i,:,1]));row=int(rows[j]);vel=(e.posed(name,t+h,[row],wrap=True)[0]-e.posed(name,t-h,[row],wrap=True)[0])/(2*h)
                low_samples.append({'time_s':float(t),'row':row,'position_m':pp[i,j].tolist(),'height_m':float(miny[i]-floor),'horizontal_speed_m_s':float(np.linalg.norm(vel[[0,2]]))})
            kval=np.array([r['sides'][side]['knee_flexion_deg']for r in kin]);phase=np.array([r['sides'][side]['phase']for r in kin]);st=phase<duty
            side_report[side]={'boot_clearance_m':stat(positions[:,m.pos[boot,0]*sign>0,1].min(1)-floor),'stance_knee_flexion_deg':stat(kval[st]),'swing_knee_flexion_deg':stat(kval[~st]),'stance_lowest_clearance_m':stat(miny-floor),'max_persistent_low_band_displacement_m':max(x['max_horizontal_displacement_m']for x in segments),'max_actual_lowest_material_speed_m_s':max(x['horizontal_speed_m_s']for x in low_samples),'persistent_band_segments':segments,'lowest_samples':low_samples}
        report['clips'][name]={'duration_s':d,'rate_hz':n/d,'samples':n+1,'duty_factor':duty,'hips_height_m':stat([x['hips_height_m']for x in kin]),'sides':side_report}
        np.savez_compressed(out/(name+'-sampled-boots.npz'),times=times,rows=boot,positions=positions)
        (out/(name+'-kinematics.json')).write_text(json.dumps(kin,indent=2)+'\n')
        print(json.dumps({'clip_complete':name,'samples':n+1,'sides':{s:{k:v for k,v in r.items()if k not in ['persistent_band_segments','lowest_samples']}for s,r in side_report.items()}}),flush=True)
    report['source_file_unchanged']=hashlib.sha256(SRC.read_bytes()).hexdigest()==SHA
    (out/'independent-motion-contact-and-loops.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({'crosscheck_max_m':max(x['maximum_position_difference_m']for x in report['crosscheck']),'loops':report['loops']},indent=2))

if __name__=='__main__':main()
