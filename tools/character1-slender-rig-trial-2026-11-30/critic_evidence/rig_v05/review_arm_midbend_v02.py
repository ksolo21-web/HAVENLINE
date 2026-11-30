"""Independent read-only arm proposal evaluation and source/preview comparisons."""
from pathlib import Path
from types import SimpleNamespace
import hashlib,json,sys,os,gzip
import numpy as np
from scipy.spatial.transform import Rotation
from verify_moderate_run import Evaluator,ROOT,HERE
from render_glb import GLB,render,sheet
sys.path.insert(0,str(ROOT/'pipeline_tools'))
import triangle_collision as C

DIR=ROOT/'evidence/rig_v05/arm_midbend_fit_v02'
OUT=HERE/'arm_midbend_v02_review';OUT.mkdir(exist_ok=True)
EXPECTED={'weights.npz':'9c0e43ff2a07c4276e92f92a590064e71728a60dd7b71f4e0f83d708ecf3de8c','added-joints.json':'40b376db57483f1802d17344f981aca277676bc3f50716587c0569ab71ae0078'}
for name,digest in EXPECTED.items():assert hashlib.sha256((DIR/name).read_bytes()).hexdigest()==digest
e=Evaluator(skin_path=ROOT/'evidence/rig_v05/continuous_hip_field_v02/weights.npz')
m=e.model;w=np.load(DIR/'weights.npz');unpacked=np.load(DIR/'unpacked-field.npz');names=list(w['joint_names']);ids={name:i for i,name in enumerate(names)}
assert names[:78]==[m.j['nodes'][n]['name'] for n in m.skin['joints']]
defs=json.loads((DIR/'added-joints.json').read_text());ibm=np.concatenate([m.ibm.astype(float),np.tile(np.eye(4),(2,1,1))])
for k,d in enumerate(defs):ibm[78+k,:3,3]=-np.asarray(d['rest_translation'])
source=GLB(ROOT/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb')
assert hashlib.sha256(source.path.read_bytes()).hexdigest()=='a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634'
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')


def global_arrays(clip,t):
    full=e.world('Run',t) if clip=='Run' else m.globals(next(i for i,a in enumerate(m.j['animations']) if a['name']==clip),t)
    original=full[e.jointnodes].copy()
    # The previous preview already uses knee half-angle support.
    for side in ['L','R']:
        a=original[ids['UpperLeg.'+side]];b=original[ids['LowerLeg.'+side]]
        mid=original[ids['KneeSupport.'+side]]
        mid[:3,:3]=a[:3,:3]@Rotation.from_rotvec(.5*Rotation.from_matrix(a[:3,:3].T@b[:3,:3]).as_rotvec()).as_matrix();mid[:3,3]=b[:3,3]
    new=np.concatenate([original,np.tile(np.eye(4),(2,1,1))])
    for side in ['L','R']:
        for first,last,target in [('Clavicle','UpperArm','SleeveSupport'),('UpperArm','Forearm','ElbowMid')]:
            a=new[ids[first+'.'+side]];b=new[ids[last+'.'+side]];mid=new[ids[target+'.'+side]]
            delta=Rotation.from_matrix(a[:3,:3].T@b[:3,:3])
            mid[:3,:3]=a[:3,:3]@Rotation.from_rotvec(.5*delta.as_rotvec()).as_matrix();mid[:3,3]=b[:3,3]
    return original,new


def skin(g,new=True,dense=False):
    mats=g@(ibm if len(g)==80 else m.ibm.astype(float));p=np.zeros((len(m.pos),3));n=np.zeros_like(p)
    if dense:
        for j in range(80):
            selected=unpacked['weights'][:,j]>0
            if selected.any():
                mass=unpacked['weights'][selected,j,None]
                p[selected]+=mass*(m.pos[selected].astype(float)@mats[j,:3,:3].T+mats[j,:3,3])
                n[selected]+=mass*(m.norm[selected].astype(float)@mats[j,:3,:3].T)
    else:
        joints,weights=(w['joints'],w['weights'].astype(float)) if new else (e.joints,e.weights)
        for k in range(4):
            mm=mats[joints[:,k]]
            p+=weights[:,k,None]*(np.einsum('nij,nj->ni',mm[:,:3,:3],m.pos.astype(float))+mm[:,:3,3])
            n+=weights[:,k,None]*np.einsum('nij,nj->ni',mm[:,:3,:3],m.norm.astype(float))
    n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-30)
    return p,n


def proxy(model,p,n):return SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *a,**kw:(p,n))


def main():
    base=np.zeros((len(m.pos),80));np.add.at(base,(np.arange(len(m.pos))[:,None],e.joints),e.weights)
    newdense=np.zeros_like(base);np.add.at(newdense,(np.arange(len(m.pos))[:,None],w['joints']),w['weights'])
    semantic_changed=np.any(base!=newdense,axis=1)
    changed_transform=(newdense[:,ids['SleeveSupport.L']]>0)|(newdense[:,ids['SleeveSupport.R']]>0)
    changed=semantic_changed|changed_transform;affected=changed[m.faces].any(1)
    assert np.array_equal(w['joints'][~w['changed']],e.joints[~w['changed']])
    assert np.array_equal(w['weights'][~w['changed']],e.skin['weights'][~w['changed']])
    triangles=np.unique(np.array([[13637,14289],[13637,14988],[13637,14989]]));lookup={tuple(sorted(map(int,f))):i for i,f in enumerate(source.faces)}
    source_map={int(f):int(lookup[tuple(sorted(map(int,m.faces[f])))]) for f in triangles}
    assert all(np.array_equal(m.pos[m.faces[f]],source.pos[source.faces[s]]) for f,s in source_map.items())
    pairs=np.array([[13637,14289],[13637,14988],[13637,14989]])
    rest_events,_=C.narrow(m.pos.astype(float),m.faces,pairs,np.ones(len(m.faces),bool))
    edges=np.array([[35913,36430],[11674,12114],[36948,37936]])
    restlen=np.linalg.norm(m.pos[edges[:,0]].astype(float)-m.pos[edges[:,1]].astype(float),axis=1)
    report={'status':'INDEPENDENT_TARGETED_DATA_PENDING_VISUAL_DISPOSITION','hashes':EXPECTED,'original_source_sha256':'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634','motion_keys_sha256':'a7efbe3a3fa09a6d5411253ae57ae95a9bedfc7db197f5a74283ecb36a3cf920','geometry_changed':False,'joint_count':80,'outside_declared_changed_rows_packed_exact':True,'actual_semantic_changed_rows':int(semantic_changed.sum()),'transformed_surface_affected_faces':int(affected.sum()),'maximum_discarded_unpacked_mass':float(unpacked['discarded_mass'].max()),'source_hood_fold_face_mapping':source_map,'rest_fold_events':list(rest_events.values()),'poses':[]}
    builder=json.loads((DIR/'report.json').read_text());states={}
    for item in builder['poses']:
        clip,t=item['clip'],item['time'];oldg,newg=global_arrays(clip,t);oldp,oldn=skin(oldg,new=False);newp,newn=skin(newg)
        stored=np.load(DIR/f'{clip}-{t:.6f}-posed.npz');error=float(np.linalg.norm(stored['positions']-newp,axis=1).max());assert error<1e-6,(clip,t,error)
        up,un=skin(newg,dense=True);packing=np.linalg.norm(up-newp,axis=1)
        fold,_=C.narrow(newp,m.faces,pairs,np.ones(len(m.faces),bool))
        row={'clip':clip,'time_s':t,'independent_pose_max_error_vs_saved_m':error,'maximum_four_slot_position_error_m':float(packing.max()),'four_slot_error_row':int(np.argmax(packing)),'fold_events':list(fold.values()),'edge_witnesses':[]}
        for i,edge in enumerate(edges):
            before=np.linalg.norm(oldp[edge[0]]-oldp[edge[1]]);after=np.linalg.norm(newp[edge[0]]-newp[edge[1]])
            row['edge_witnesses'].append({'rows':edge.tolist(),'rest_length_m':float(restlen[i]),'old_preview_length_m':float(before),'proposal_length_m':float(after),'proposal_ratio':float(after/restlen[i]),'maximum_old_new_vertex_distance_m':float(np.linalg.norm(oldp[edge]-newp[edge],axis=1).max()),'declared_changed':w['changed'][edge].tolist()})
        if (clip,t) in [('Run',0.),('Walk',.72)]:
            events,stats=C.scan(newp,m.faces,affected);row['independent_full_affected_scan']={'events':list(events.values()),'stats':stats}
            if clip=='Run':
                oldevents,oldstats=C.scan(oldp,m.faces,affected);row['same_scope_old_preview_scan']={'event_count':len(oldevents),'stats':oldstats}
        if (clip,t) in [('Run',0.),('Run',.4),('Run',.6),('Walk',.72)]:states[(clip,t)]=(oldp,oldn,newp,newn,up,un)
        report['poses'].append(row)
        print(json.dumps({'clip':clip,'time':t,'pose_error_m':error,'packing_error_m':float(packing.max()),'edge_lengths':[x['proposal_length_m'] for x in row['edge_witnesses']]}),flush=True)
    (OUT/'independent-pose-strain-packing.json').write_text(json.dumps(report,indent=2)+'\n')
    files=[];manifest=[]
    for side,t,edge,angles in [('R',0.,[35913,36430],[-45,-90,-135]),('L',.4,[11674,12114],[45,90,135])]:
        oldp,oldn,newp,newn,up,un=states[('Run',t)]
        for label,model,p,n in [('source',source,source.pos.astype(float),source.norm.astype(float)),('old-preview',m,oldp,oldn),('proposal',m,newp,newn)]:
            center=(source.pos[edge].mean(0) if label=='source' else (oldp[edge].mean(0)+newp[edge].mean(0))/2)
            for angle in angles:
                path=OUT/f'collar-{side}-{label}-{angle}.png';render(proxy(model,p,n),path,angle=angle,elevation=8,center=center,span=.48,size=(800,800),caption=f'{side} collar | {label} | Run{t:.2f} | {angle} deg')
                files.append(path);manifest.append({'path':str(path.relative_to(ROOT)),'side':side,'state':label,'time_s':t,'angle':angle,'edge':edge,'center':center.tolist(),'span_m':.48})
    sheet(files,OUT/'source-old-proposal-collar-eighteen-views.jpg',columns=3,thumb=(440,440))
    oldp,oldn,newp,newn,up,un=states[('Run',.4)];center=newp[17170];files=[]
    for label,p,n in [('old-preview',oldp,oldn),('packed-proposal',newp,newn),('uncompressed-field',up,un)]:
        for angle,elev in [(35,0),(90,0),(35,-30)]:
            path=OUT/f'packing-{label}-{angle}-{elev}.png';render(proxy(m,p,n),path,angle=angle,elevation=elev,center=center,span=.44,size=(800,800),caption=f'Run0.40 armpit | {label} | {angle}/{elev}')
            files.append(path);manifest.append({'path':str(path.relative_to(ROOT)),'state':label,'time_s':.4,'angle':angle,'elevation':elev,'witness_row':17170,'center':center.tolist(),'span_m':.44})
    sheet(files,OUT/'old-packed-uncompressed-armpit-nine-views.jpg',columns=3,thumb=(440,440))
    (OUT/'actual-focus-manifest.json').write_text(json.dumps({'input_hashes':EXPECTED,'views':manifest,'method':'Whole actual mesh render, camera crop only; source state renders original Meshy GLB. Old preview uses same Run keys and prior hip-v02 skin plus previous shoulder controls; proposal uses actual packed weights and new half-angle controls. Uncompressed field is a labelled mathematical comparison, not a candidate.'},indent=2)+'\n')
    print(json.dumps({'new_actual_focus_views':len(manifest),'output':str(OUT)}),flush=True)


if __name__=='__main__':main()
