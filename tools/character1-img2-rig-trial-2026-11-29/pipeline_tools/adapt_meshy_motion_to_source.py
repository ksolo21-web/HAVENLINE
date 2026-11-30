"""Use bounded Meshy upper-body motion while retaining the fitted source rig.

The fresh automatic rig and unconstrained retarget are rejected experiments.
This adapter preserves all original skinning and every original lower-body,
root, scale, and garment corrective channel. Selected upper-limb rotation
tracks are blended, and they still require independent clearance review.
"""
from pathlib import Path
import copy,json,struct,sys,math,hashlib,argparse
import numpy as np
from scipy.spatial.transform import Rotation
ROOT=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser()
parser.add_argument('--preserve-shoulders',action='store_true',help='Keep original clavicle and upper-arm rotations; adapt forearm/hand only')
parser.add_argument('--preserve-walk-right-forearm',action='store_true',help='Preserve the source Walk forearm track at the independently confirmed cuff/coat contact')
parser.add_argument('--preserve-right-forearm',action='store_true',help='Preserve the source right forearm in both clips at the confirmed cuff/coat and elbow folds')
args=parser.parse_args()
if (args.preserve_walk_right_forearm or args.preserve_right_forearm) and not args.preserve_shoulders:
    parser.error('Right-forearm preservation requires --preserve-shoulders')
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
BASE=ROOT/'meshy_output/havenline-character-copy'
source=ROOT/'source_assets/repo_Character1Fresh.glb'
donor=BASE/'retarget_trial/Havenline-Character1-Calibrated-Retarget-Trial.glb'
s=GLB(source);d=GLB(donor);doc=copy.deepcopy(s.j);binary=bytearray(s.bin);doc['animations']=[]
names={n.get('name'):i for i,n in enumerate(doc['nodes'])}
limbs=['Forearm','Hand'] if args.preserve_shoulders else ['Clavicle','UpperArm','Forearm','Hand']
affected={names[a+'.'+side] for side in ['L','R'] for a in limbs}
parents={c:i for i,n in enumerate(doc['nodes']) for c in n.get('children',[])}
blend=.25
def rotation(m):
    u,_,v=np.linalg.svd(m[:3,:3]);return u@v
def append(values,typ):
    values=np.asarray(values,dtype='<f4');raw=values.tobytes();binary.extend(b'\0'*((-len(binary))%4));off=len(binary);binary.extend(raw)
    vi=len(doc['bufferViews']);doc['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(raw)})
    ai=len(doc['accessors']);a={'bufferView':vi,'componentType':5126,'type':typ,'count':len(values)}
    if typ=='SCALAR':a['min']=[float(values.min())];a['max']=[float(values.max())]
    doc['accessors'].append(a);return ai
def slerp(a,b,f):
    dot=float(a@b)
    if dot<0:b=-b;dot=-dot
    if dot>.9995:q=a*(1-f)+b*f;return q/np.linalg.norm(q)
    angle=math.acos(np.clip(dot,-1,1));return (math.sin((1-f)*angle)*a+math.sin(f*angle)*b)/math.sin(angle)
report={'kind':'existing-fitted-rig-with-bounded-Meshy-upperbody-adaptation','not_a_successful_fresh_autorig':True,'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'donor_sha256':hashlib.sha256(donor.read_bytes()).hexdigest(),'blend_fraction':blend,'affected_rotations':[doc['nodes'][i]['name'] for i in sorted(affected)],'original_lower_body_root_scale_and_garment_tracks':'byte-identical accessors and original timing','original_geometry_normals_uv_indices_materials_images_weights':'byte-identical','clips':[],'approval':'PENDING_INDEPENDENT_REVIEW'}
for label,di in [('Walk',0),('Run',1)]:
    preserve_right=args.preserve_right_forearm or (args.preserve_walk_right_forearm and label=='Walk')
    clip_affected=affected-({names['Forearm.R']} if preserve_right else set())
    si=next(i for i,a in enumerate(s.j['animations']) if a['name']==label);orig=s.j['animations'][si];duration=s.duration(si);anim=copy.deepcopy(orig);anim['name']=label
    times=np.linspace(0,duration,math.ceil(duration*120)+1);tracks={i:[] for i in clip_affected}
    for t in times:
        sw=s.globals(si,float(t));dw=d.globals(di,float(t/duration*d.duration(di)))
        for i in clip_affected:
            parent=parents[i];a=Rotation.from_matrix(rotation(np.linalg.inv(sw[parent])@sw[i])).as_quat();b=Rotation.from_matrix(rotation(np.linalg.inv(dw[parent])@dw[i])).as_quat();q=slerp(a,b,blend)
            if tracks[i] and np.dot(q,tracks[i][-1])<0:q=-q
            tracks[i].append(q.tolist())
    ti=append(times.reshape(-1,1),'SCALAR');changed=[]
    for i,values in tracks.items():
        ai=append(values,'VEC4');sam=len(anim['samplers']);anim['samplers'].append({'input':ti,'output':ai,'interpolation':'LINEAR'})
        matches=[c for c in anim['channels'] if c['target']=={'node':i,'path':'rotation'}]
        assert len(matches)==1
        matches[0]['sampler']=sam;changed.append(i)
    # Protect every original channel not explicitly listed as an upper-limb rotation.
    for before,after in zip(orig['channels'],anim['channels']):
        if before['target']['node'] in clip_affected and before['target']['path']=='rotation':continue
        assert before==after
        assert orig['samplers'][before['sampler']]==anim['samplers'][after['sampler']]
    doc['animations'].append(anim);report['clips'].append({'name':label,'duration':duration,'changed_rotation_tracks':len(changed),'changed_rotation_names':[doc['nodes'][i]['name'] for i in sorted(changed)],'preserved_original_channels':len(orig['channels'])-len(changed),'new_sample_count':len(times)})
binary.extend(b'\0'*((-len(binary))%4));doc['buffers']=[{'byteLength':len(binary)}];j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
raw=struct.pack('<III',0x46546c67,2,28+len(j)+len(binary))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(binary),0x004e4942)+binary
relative_target='adapted_candidate/Havenline-Character1-Img2-Adapted-Copy.glb'
if args.preserve_shoulders:relative_target='adapted_candidate_v2/Havenline-Character1-Img2-Adapted-Copy-v2.glb'
if args.preserve_walk_right_forearm:relative_target='adapted_candidate_v3/Havenline-Character1-Img2-Adapted-Copy-v3.glb'
if args.preserve_right_forearm:relative_target='adapted_candidate_v4/Havenline-Character1-Img2-Adapted-Copy-v4.glb'
target=BASE/relative_target;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(raw)
report['candidate']=str(target);report['sha256']=hashlib.sha256(raw).hexdigest();new=GLB(target)
lower=s.pos[:,1]<.55
for ai,row in enumerate(report['clips']):
    si=next(i for i,a in enumerate(s.j['animations']) if a['name']==row['name']);times=np.linspace(0,new.duration(ai),math.ceil(new.duration(ai)*120)+1);mins=[];lower_diff=0
    for t in times:
        pp=new.pose(ai,float(t))[0];op=s.pose(si,float(t))[0];mins.append(float(pp[:,1].min()));lower_diff=max(lower_diff,float(np.linalg.norm(pp[lower]-op[lower],axis=1).max()))
    row['floor_min']=min(mins);row['maximum_floor_minimum']=max(mins);row['maximum_lower_surface_difference_m']=lower_diff
target.with_suffix('.adaptation.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
