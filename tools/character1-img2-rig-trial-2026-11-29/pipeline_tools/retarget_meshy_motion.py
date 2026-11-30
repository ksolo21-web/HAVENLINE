"""Bounded repair trial: donor motion on the source's fitted anatomy and garment drivers.

This is not a quality gate. Source geometry and weights stay unchanged; the new
motion must pass fresh independent visual, contact and clearance review.
"""
import copy,json,struct,sys,hashlib,math
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
source=ROOT/'source_assets/repo_Character1Fresh.glb'
s=GLB(source);sj=s.j
doc=copy.deepcopy(sj);binary=bytearray(s.bin);doc['animations']=[]
source_world=s.globals()
source_idx={n.get('name'):i for i,n in enumerate(sj['nodes'])}
parents={c:i for i,n in enumerate(sj['nodes']) for c in n.get('children',[])}
order=[]
def visit(i):
    if i in order:return
    if i in parents:visit(parents[i])
    order.append(i)
for i in range(len(sj['nodes'])):visit(i)
mapping={'Pelvis':'Hips','Spine':'Spine','Chest':'Spine2','Neck':'Neck','Head':'Head'}
for side,full in [('L','Left'),('R','Right')]:
    for dest,orig in [('Clavicle','Shoulder'),('UpperArm','Arm'),('Forearm','ForeArm'),('Hand','Hand'),('Thigh','UpLeg'),('Shin','Leg'),('Foot','Foot'),('Toe','ToeBase')]:
        mapping[dest+'.'+side]=full+orig
drivers={}
for side in ['L','R']:
    for prefix,driver in [('BootFitPelvis','Pelvis'),('BootFitThigh','Thigh.'+side),('BootFitShin','Shin.'+side),('BootUpperFastener','Shin.'+side),('BootLowerFastener','Foot.'+side),('BootFleece','Shin.'+side),('BootTrouserHem','Shin.'+side)]:
        drivers[prefix+'.'+side]=driver
def rot(m):
    u,_,v=np.linalg.svd(m[:3,:3]);return u@v
def append(values,typ):
    values=np.asarray(values,dtype='<f4');raw=values.tobytes();binary.extend(b'\0'*((-len(binary))%4));offset=len(binary);binary.extend(raw)
    vi=len(doc['bufferViews']);doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(raw)})
    ai=len(doc['accessors']);a={'bufferView':vi,'componentType':5126,'type':typ,'count':len(values)}
    if typ=='SCALAR':a.update(min=[float(values.min())],max=[float(values.max())])
    doc['accessors'].append(a);return ai
report={'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'kind':'bounded-retarget-trial-not-approved','mapping':mapping,'garment_drivers':drivers,'geometry_weights_materials':'unchanged original source accessors and binary payload','clips':[],'limitations':['New world rotation retargeting is not automatic visual approval','Garment driver assumptions require independent inspection','No runtime integration','No ground correction applied']}
for fname,label in [('walking_glb.glb','Meshy_Walk_Calibrated_Trial'),('running_glb.glb','Meshy_Run_Calibrated_Trial')]:
    p=ROOT/'meshy_output/havenline-character-copy/raw_meshy'/fname;d=GLB(p);di={n.get('name'):i for i,n in enumerate(d.j['nodes'])};dw0=d.globals();duration=d.duration(0);times=np.linspace(0,duration,math.ceil(duration*120)+1)
    tracks={i:{'rotation':[],'translation':[]} for i in s.skin['joints']}
    for t in times:
        dw=d.globals(0,float(t));worlds={}
        for i in order:
            n=sj['nodes'][i];name=n.get('name');parent=parents.get(i);pg=worlds[parent] if parent is not None else np.eye(4)
            if 'matrix' in n:local=np.array(n['matrix']).reshape(4,4).T
            else:
                local=np.eye(4);local[:3,:3]=Rotation.from_quat(n.get('rotation',[0,0,0,1])).as_matrix()@np.diag(n.get('scale',[1,1,1]));local[:3,3]=n.get('translation',[0,0,0])
            if name in mapping:
                don=di['mixamorig:'+mapping[name]]
                desired=rot(dw[don])@rot(dw0[don]).T@rot(source_world[i])
                local[:3,:3]=rot(pg).T@desired
                if name=='Pelvis':
                    target=source_world[i][:3,3]+dw[don][:3,3]-dw0[don][:3,3]
                    local[:3,3]=(np.linalg.inv(pg)@np.r_[target,1])[:3]
            elif name in drivers:
                driver=source_idx[drivers[name]]
                target=worlds[driver]@np.linalg.inv(source_world[driver])@source_world[i]
                local=np.linalg.inv(pg)@target
            worlds[i]=pg@local
            if i in tracks:
                q=Rotation.from_matrix(rot(local)).as_quat()
                if tracks[i]['rotation'] and np.dot(q,tracks[i]['rotation'][-1])<0:q=-q
                tracks[i]['rotation'].append(q.tolist());tracks[i]['translation'].append(local[:3,3].tolist())
    ti=append(times.reshape(-1,1),'SCALAR');anim={'name':label,'samplers':[],'channels':[]}
    for i,tr in tracks.items():
        for kind,typ in [('rotation','VEC4'),('translation','VEC3')]:
            vals=np.array(tr[kind]);ai=append(vals,typ);sample=len(anim['samplers']);anim['samplers'].append({'input':ti,'output':ai,'interpolation':'LINEAR'});anim['channels'].append({'sampler':sample,'target':{'node':i,'path':kind}})
    doc['animations'].append(anim);report['clips'].append({'name':label,'duration':duration,'sample_count':len(times),'donor_sha256':hashlib.sha256(p.read_bytes()).hexdigest()})
binary.extend(b'\0'*((-len(binary))%4));doc['buffers']=[{'byteLength':len(binary)}]
rawjson=json.dumps(doc,separators=(',',':')).encode();rawjson+=b' '*((-len(rawjson))%4)
data=struct.pack('<III',0x46546c67,2,28+len(rawjson)+len(binary))+struct.pack('<II',len(rawjson),0x4e4f534a)+rawjson+struct.pack('<II',len(binary),0x004e4942)+binary
target=ROOT/'meshy_output/havenline-character-copy/retarget_trial/Havenline-Character1-Calibrated-Retarget-Trial.glb';target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
report['candidate']=str(target);report['sha256']=hashlib.sha256(data).hexdigest();new=GLB(target)
for i,c in enumerate(report['clips']):
    tt=np.linspace(0,new.duration(i),math.ceil(new.duration(i)*120)+1);mins=[float(new.pose(i,float(t))[0][:,1].min()) for t in tt];c['floor_min']=min(mins);c['max_of_floor_minima']=max(mins)
target.with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
