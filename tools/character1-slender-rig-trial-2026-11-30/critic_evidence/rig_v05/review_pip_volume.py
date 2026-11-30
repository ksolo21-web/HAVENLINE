"""Independent read-only verification/capture of frozen PIP endpoint controls."""
from pathlib import Path
from types import SimpleNamespace
import hashlib, json, math, os, sys
import numpy as np
from scipy.spatial.transform import Rotation

HERE=Path(__file__).resolve().parent; ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools'));sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
import triangle_collision as C
from render_glb import GLB, render, sheet

PARENT=ROOT/'evidence/rig_v05/functional_thumb_opposition'
BASE=PARENT/'finger_pip_volume';OUT=HERE/'pip_volume_review';OUT.mkdir(exist_ok=True)
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
digest=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
original_count=len(model.skin['joints']); node_ids={n['name']:i for i,n in enumerate(model.j['nodes']) if 'name' in n}
rest_rig=json.loads((ROOT/'local_rig/repaired_rig_v03_correctives/rig.json').read_text())
rest={j['name']:np.array(j['rest_translation'],float) for j in rest_rig['joints']}
endpoint=np.load(PARENT/'relaxed_fist_exposed_surface/both_hands_virtual_endpoint.npz')
world=endpoint['global_matrices']

def dense(z):
    a=np.zeros((len(model.pos),len(z['joint_names'])),float)
    np.add.at(a,(np.arange(len(model.pos))[:,None],z['joints']),z['weights'])
    return a

def transforms(contract,names):
    mats=np.zeros((len(names),4,4),float)
    mats[:original_count]=world[model.skin['joints']]@model.ibm.astype(float)
    ids={n:i for i,n in enumerate(names)}
    for item in contract['transforms']:
        a,b=world[node_ids[item['first']]],world[node_ids[item['last']]]
        anchor=world[node_ids[item['anchor']],:3,3]
        delta=Rotation.from_matrix(a[:3,:3].T@b[:3,:3]).as_rotvec()
        r=a[:3,:3]@Rotation.from_rotvec(float(item['fraction'])*delta).as_matrix()
        p=rest[item['anchor']]
        m=np.eye(4);m[:3,:3]=r;m[:3,3]=anchor-r@p
        mats[ids[item['target']]]=m
    return mats

def skin(z, mats):
    p=np.zeros((len(model.pos),3),float);n=np.zeros_like(p)
    for k in range(4):
        t=mats[z['joints'][:,k]];w=z['weights'][:,k,None].astype(float)
        p+=w*(np.einsum('nij,nj->ni',t[:,:3,:3],model.pos.astype(float))+t[:,:3,3])
        n+=w*np.einsum('nij,nj->ni',t[:,:3,:3],model.norm.astype(float))
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-30)
    return p,n

def finite(a,b):
    normal=np.cross(b[1]-b[0],b[2]-b[0]);normal/=np.linalg.norm(normal)
    d=(a-b[0])@normal; projected=a-d[:,None]*normal
    uv=np.linalg.lstsq(np.stack([b[1]-b[0],b[2]-b[0]],axis=1),(projected-b[0]).T,rcond=None)[0].T
    bary=np.column_stack([1-uv.sum(axis=1),uv]);poly=[np.r_[np.eye(3)[i],bary[i],d[i]]for i in range(3)]
    for k in range(3,6):
        if not poly:break
        result=[];previous=poly[-1]
        for current in poly:
            u,v=previous[k],current[k]
            if (u>=0)!=(v>=0):result.append(previous+u/(u-v)*(current-previous))
            if v>=0:result.append(current)
            previous=current
        poly=result
    if not poly:return {'overlap':False}
    poly=np.array(poly);err=np.max(np.abs(poly[:,:3]@a-poly[:,3:6]@b-poly[:,6,None]*normal));assert err<2e-12
    lo,hi=float(poly[:,6].min()),float(poly[:,6].max())
    return {'overlap':True,'minimum_m':lo,'maximum_m':hi,'minority_side_m':min(abs(lo),abs(hi))if lo<0<hi else 0,'reconstruction_error_m':float(err)}

def group_chain(context, selected):
    masses={c:0. for c in selected}
    for face in ['faceA','faceB']:
        for row in context[face]['weightsPerVertex']:
            for name,weight in row.items():
                for chain in selected:
                    digit,side=chain.split('.')
                    if name.startswith(digit)and name.endswith('.'+side):masses[chain]+=weight
    return max(masses,key=masses.get)

oldz=np.load(PARENT/'integration_hand_base_v02/hand_weights_overlay.npz');oldnames=oldz['joint_names'].tolist();olddense=dense(oldz)
oldcontract=json.loads((PARENT/'integration_hand_base_v02/helper_contract.json').read_text())
oldmats=transforms(oldcontract,oldnames);oldpos,oldnorm=skin(oldz,oldmats)
hand_faces=oldz['accessor_row_mask'][model.faces].any(axis=1)
report={'status':'INDEPENDENT_ENDPOINT_DATA_PENDING_VISUAL_DISPOSITION','scope':'PIP v01 four chains plus v02 Left Index addition; one unchanged authored endpoint; no full motion/whole hand approval.','versions':{}}
states={};zs={};contracts={}
for version in ['v01','v02']:
    folder=BASE/version;supplied=json.loads((folder/'report.json').read_text());selected=supplied['selected_chains']
    for p,sha in supplied['input_sha256'].items():assert digest(ROOT/p)==sha,p
    z=np.load(folder/'half_angle/hand_weights_overlay.npz');contract=json.loads((folder/'half_angle/helper_contract.json').read_text());names=z['joint_names'].tolist();actual=dense(z)
    assert contract['weightsSha256']==digest(folder/'half_angle/hand_weights_overlay.npz')
    before=np.zeros_like(actual);before[:,:len(oldnames)]=olddense
    changed=np.any(actual!=before,axis=1);affected=changed[model.faces].any(axis=1)
    selected_cols=[oldnames.index(c.split('.')[0]+str(k)+'.'+c.split('.')[1])for c in selected for k in [1,2]]
    other=sorted(set(range(len(oldnames)))-set(selected_cols))
    assert np.array_equal(actual[:,other],before[:,other])
    assert np.array_equal(z['joints'][~oldz['accessor_row_mask']],oldz['joints'][~oldz['accessor_row_mask']])
    assert np.array_equal(z['weights'][~oldz['accessor_row_mask']],oldz['weights'][~oldz['accessor_row_mask']])
    mats=transforms(contract,names);half_p,half_n=skin(z,mats)
    # Independently construct the pure weighted-rotation causal control.
    pure_p=oldpos.copy(); raw_n=np.zeros_like(oldpos)
    for k in range(4):raw_n+=oldz['weights'][:,k,None]*np.einsum('nij,nj->ni',oldmats[oldz['joints'][:,k],:3,:3],model.norm.astype(float))
    pure_n=raw_n.copy()
    for c in selected:
        digit,side=c.split('.');first=oldnames.index(digit+'1.'+side);last=oldnames.index(digit+'2.'+side)
        u,v=olddense[:,first],olddense[:,last];rows=np.flatnonzero((u>0)&(v>0));mass=u[rows]+v[rows];f=v[rows]/mass
        a,b=oldmats[first],oldmats[last];pivot=rest[digit+'2.'+side]
        r=Rotation.from_matrix(a[:3,:3]);delta=Rotation.from_matrix(a[:3,:3].T@b[:3,:3]).as_rotvec()
        rotations=r*Rotation.from_rotvec(f[:,None]*delta)
        ca=a[:3,:3]@pivot+a[:3,3];cb=b[:3,:3]@pivot+b[:3,3]
        p=model.pos[rows].astype(float);n=model.norm[rows].astype(float)
        pure_p[rows]+=mass[:,None]*(rotations.apply(p-pivot)+(1-f[:,None])*ca+f[:,None]*cb)
        pure_n[rows]+=mass[:,None]*rotations.apply(n)
        for bone,weight in [(first,u),(last,v)]:
            t=oldmats[bone];pure_p[rows]-=weight[rows,None]*(p@t[:3,:3].T+t[:3,3]);pure_n[rows]-=weight[rows,None]*(n@t[:3,:3].T)
    pure_n/=np.maximum(np.linalg.norm(pure_n,axis=1,keepdims=True),1e-30)
    vreport={'weights_sha256':digest(folder/'half_angle/hand_weights_overlay.npz'),'contract_sha256':digest(folder/'half_angle/helper_contract.json'),'selected_chains':selected,'changed_rows':int(changed.sum()),'changed_faces':int(affected.sum()),'outside_hand_exact':True,'unaffected_dense_columns_exact':True,'maximum_positive_influences':int((actual>0).sum(1).max()),'cases':[]}
    for label,positions,normals in [('baseline_fist',oldpos,oldnorm),('pure_spherical_fist',pure_p,pure_n),('half_angle_fist',half_p,half_n)]:
        supplied_case=next(c for c in supplied['cases']if c['case']==label);path=folder/(label+'.npz');assert digest(path)==supplied_case['pose_sha256'];cache=np.load(path)
        error=float(np.linalg.norm(cache['positions']-positions,axis=1).max());assert error<1e-7
        assert np.array_equal(cache['positions'][~changed],np.load(folder/'baseline_fist.npz')['positions'][~changed])
        events,stats=C.scan(cache['positions'],model.faces,hand_faces)
        supplied_events={(min(e['face_a'],e['face_b']),max(e['face_a'],e['face_b'])):e for e in supplied_case['events']};assert set(events)==set(supplied_events)
        contexts={(min(x['detectedEvent']['face_a'],x['detectedEvent']['face_b']),max(x['detectedEvent']['face_a'],x['detectedEvent']['face_b'])):x for x in supplied_case['physical_context']}
        selected_events=[]
        for key,event in events.items():
            if not(affected[key[0]]or affected[key[1]]):continue
            context=contexts[key];a,b=cache['positions'][model.faces[list(key)]];both={}
            for direction,x,y in [('a_to_b',a,b),('b_to_a',b,a)]:
                f=finite(x,y);given=context['finite_projection_context'][direction]
                if f['overlap']:
                    assert abs(f['minimum_m']-given['minimum']['signed_normal_distance_m'])<1e-10
                    assert abs(f['maximum_m']-given['maximum']['signed_normal_distance_m'])<1e-10
                both[direction]=f
            selected_events.append({'pair':list(key),'chain':group_chain(context,selected),'segment_length_m':event['intersection_length_m'],'local_adjacency_steps':context['restEdgeAdjacencyStepsAtMost8'],'provenance':[context[x]['provenance']['type']for x in ['faceA','faceB']],'finite_context':both,'minority_side_max_m':max((x.get('minority_side_m',0)for x in both.values()),default=0)})
        row={'case':label,'pose_sha256':digest(path),'independent_reconstruction_max_error_m':error,'hand_event_count':len(events),'changed_pip_event_count':len(selected_events),'stats':stats,'changed_pip_events':selected_events}
        vreport['cases'].append(row);states[(version,label)]=(cache['positions'].copy(),cache['normals'].copy())
        print(json.dumps({'version':version,'case':label,'hand_events':len(events),'changed_pip_events':len(selected_events),'position_error_m':error}),flush=True)
    report['versions'][version]=vreport;zs[version]=z;contracts[version]=contract

# Match by joint name; v02 inserts the extra helper before v01 helpers.
v1,v2=zs['v01'],zs['v02'];n1=v1['joint_names'].tolist();n2=v2['joint_names'].tolist();d1,d2=dense(v1),dense(v2)
diff=np.zeros(len(model.pos),bool)
for name in set(n1)|set(n2):
    a=d1[:,n1.index(name)]if name in n1 else np.zeros(len(model.pos));b=d2[:,n2.index(name)]if name in n2 else np.zeros(len(model.pos));diff|=(a!=b)
p1=states[('v01','half_angle_fist')][0];p2=states[('v02','half_angle_fist')][0]
assert np.array_equal(p1[~diff],p2[~diff]);report['v02_increment']={'changed_rows':int(diff.sum()),'outside_increment_poses_exact':True,'new_joint':'IndexPIPMid.L'}
(OUT/'independent-pip-context.json').write_text(json.dumps(report,indent=2)+'\n')

captures=[]
old_witnesses={'Middle.L':[95219,97005],'Ring.L':[97588,98197],'Index.R':[113640,115422],'Middle.R':[116717,118352],'Index.L':[90209,91505]}
for chain in ['Middle.L','Ring.L','Index.R','Middle.R','Index.L']:
    version='v02'if chain=='Index.L'else'v01';vreport=report['versions'][version]
    candidates=[x for x in vreport['cases'][-1]['changed_pip_events']if x['chain']==chain]
    worst=max(candidates,key=lambda x:x['minority_side_max_m'])if candidates else None
    pair=worst['pair']if worst else old_witnesses[chain]
    pp=states[(version,'half_angle_fist')][0];center=pp[np.unique(model.faces[pair])].mean(axis=0)
    a=pp[model.faces[pair[0]]];normal=np.cross(a[1]-a[0],a[2]-a[0]);normal/=np.linalg.norm(normal)
    normal_angle=float(np.degrees(np.arctan2(normal[0],normal[2])));normal_elev=float(np.degrees(np.arcsin(normal[1])))
    sign=1 if chain.endswith('.L')else-1
    views=[('palmar',0,-65),('web',sign*35,-20),('surface',normal_angle,normal_elev),('reverse',normal_angle+180,-normal_elev)]
    paths=[]
    for label in ['baseline_fist','pure_spherical_fist','half_angle_fist']:
        pos,norm=states[(version,label)];proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *args,p=pos,n=norm,**kwargs:(p,n))
        for view,angle,elevation in views:
            path=OUT/f'{version}-{chain}-{label}-{view}.png'
            render(proxy,path,angle=angle,elevation=elevation,center=center,span=.060,size=(800,800),caption=f'{chain} PIP | {label} | {view} | exact {version}')
            paths.append(path);captures.append({'path':str(path.relative_to(ROOT)),'sha256':digest(path),'chain':chain,'version':version,'case':label,'view':view,'center_m':center.tolist(),'span_m':.060,'angle':angle,'elevation':elevation,'focus_pair':pair,'historical_pair':old_witnesses[chain]})
    sheet(paths,OUT/f'{version}-{chain}-three-controls-twelve-views.jpg',columns=4,thumb=(400,400))
(OUT/'actual-focus-manifest.json').write_text(json.dumps({'captures':captures,'scope':'Actual full-mesh camera crops; same camera across controls; surface and reverse cameras oriented from the half-angle local witness triangle normal. No full-cycle claim.'},indent=2)+'\n')
print(json.dumps({'new_views':len(captures),'output':str(OUT)}),flush=True)
