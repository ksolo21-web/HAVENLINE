"""Independent root-web isolated-curl contact diagnosis; no candidate edits."""
from pathlib import Path
from types import SimpleNamespace
import ast,gzip,hashlib,json,os,sys
import numpy as np
from scipy.spatial.transform import Rotation
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools'));sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,render,sheet
import triangle_collision as C
PARENT=ROOT/'evidence/rig_v05/functional_thumb_opposition'
PIP=PARENT/'finger_pip_volume/v02';MCP=PARENT/'finger_mcp_volume/v01'
OUT=HERE/'root_web_review';OUT.mkdir(exist_ok=True)
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
digest=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
z=np.load(PIP/'half_angle/hand_weights_overlay.npz');names=z['joint_names'].tolist();contract=json.loads((PIP/'half_angle/helper_contract.json').read_text())
assert digest(PIP/'half_angle/hand_weights_overlay.npz')=='e4299dcc9b0924400498583ea544096508e5f7e860fe0e921fe014ef95906eb3'
assert digest(PIP/'half_angle/helper_contract.json')=='b648dae5bd868e8bbdc31646fd725bdf43ac1b8a4248075c20092840856bac0e'
node_ids={node['name']:i for i,node in enumerate(model.j['nodes'])if'name'in node};original_count=len(model.skin['joints'])
rest={x['name']:np.array(x['rest_translation'],float)for x in json.loads((ROOT/'local_rig/repaired_rig_v03_correctives/rig.json').read_text())['joints']}
# Reuse only independently authored pure functions, without executing their source module.
tree=ast.parse((HERE/'review_pip_volume.py').read_text());functions=[n for n in tree.body if isinstance(n,ast.FunctionDef)and n.name in ['transforms','skin','finite']]
exec(compile(ast.Module(body=functions,type_ignores=[]),'independent_skin_functions','exec'),globals())
hand_faces=z['accessor_row_mask'][model.faces].any(axis=1)
cases=[('Index.L',.5,[180177,184302]),('Middle.L',1.1,[179881,184516]),('Middle.R',4.1,[182028,184940]),('Ring.R',4.7,[182204,185159])]
result={'status':'INDEPENDENT_ROOT_WEB_DATA_PENDING_VISUAL_REVIEW','skin_sha256':digest(PIP/'half_angle/hand_weights_overlay.npz'),'contract_sha256':digest(PIP/'half_angle/helper_contract.json'),'cases':[],'captures':[]}
for chain,time,pair in cases:
    label=f'FingerProbe-{time:.6f}';world_path=PIP/'range_screen_v02'/(label+'-world.npz');world=np.load(world_path)['global_matrices']
    pos,norm=skin(z,transforms(contract,names));mcpbase=np.load(MCP/label/'baseline.npz');error=float(np.linalg.norm(pos-mcpbase['positions'],axis=1).max());assert error<1e-7
    pure=np.load(MCP/label/'pure_spherical.npz')
    supplied=json.loads(gzip.decompress((PIP/'range_context'/(label+'-physical-context.json.gz')).read_bytes()))
    target=next(x for x in supplied['events']if [x['detectedEvent']['face_a'],x['detectedEvent']['face_b']]==pair)
    for f,ids in [('faceA',model.faces[pair[0]]),('faceB',model.faces[pair[1]])]:
        assert np.max(np.abs(pos[ids]-np.array(target[f]['posedPositionsM'])))<1e-7
    events,stats=C.scan(pos,model.faces,hand_faces);expected={(e['detectedEvent']['face_a'],e['detectedEvent']['face_b'])for e in supplied['events']};assert set(events)==expected
    rest_events,_=C.narrow(model.pos.astype(float),model.faces,np.array([pair]),hand_faces)
    narrow={};states={'repaired_rest':(model.pos.astype(float),model.norm.astype(float)),'current_pip_v02':(pos,norm),'pure_mcp_control':(pure['positions'],pure['normals'])}
    for state,(pp,nn)in states.items():
        ev,_=C.narrow(pp,model.faces,np.array([pair]),hand_faces)
        a,b=pp[model.faces[pair]];both={'a_to_b':finite(a,b),'b_to_a':finite(b,a)}
        narrow[state]={'intersects':bool(ev),'event':next(iter(ev.values()))if ev else None,'finite_context':both}
    a_ids,b_ids=model.faces[pair]
    row={'chain':chain,'clip':'FingerProbe','time_s':time,'pair':pair,'world_sha256':digest(world_path),'current_vs_builder_pose_error_m':error,'whole_hand_event_count':len(events),'scan_stats':stats,'rest_pair_event_count':len(rest_events),'relation':target['restTopologyRelation'],'source_provenance':[target[f]['provenance']for f in ['faceA','faceB']],'rest_vertex_ids':[a_ids.tolist(),b_ids.tolist()],'weights_per_vertex':{f:target[f]['weightsPerVertex']for f in ['faceA','faceB']},'moving_web_displacement_m':(pos[a_ids]-model.pos[a_ids]).tolist(),'neighbor_wall_displacement_m':(pos[b_ids]-model.pos[b_ids]).tolist(),'neighbor_wall_max_displacement_m':float(np.linalg.norm(pos[b_ids]-model.pos[b_ids],axis=1).max()),'moving_web_max_displacement_m':float(np.linalg.norm(pos[a_ids]-model.pos[a_ids],axis=1).max()),'states':narrow}
    result['cases'].append(row)
    center=np.mean(np.vstack([pos[a_ids],pos[b_ids][[1,2]]]),axis=0);center[1]=np.mean(pos[a_ids,1]);sign=1 if chain.endswith('.L')else-1;files=[]
    for state,(pp,nn)in states.items():
        proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *a,p=pp,n=nn,**k:(p,n))
        for view,angle,elev in [('dorsal',0,65),('palmar',0,-65),('oblique',sign*35,20),('reverse_oblique',sign*145,20)]:
            path=OUT/f'{chain}-{state}-{view}.png';render(proxy,path,angle=angle,elevation=elev,center=center,span=.060,size=(900,900),caption=f'{chain} web | {state} | {view} | FingerProbe {time:.1f}s');files.append(path)
            result['captures'].append({'path':str(path.relative_to(ROOT)),'sha256':digest(path),'chain':chain,'state':state,'angle':angle,'elevation':elev,'center_m':center.tolist(),'span_m':.060,'pair':pair})
    sheet(files,OUT/f'{chain}-root-web-twelve-views.jpg',columns=4,thumb=(400,400))
    # Whole-hand context at the actual isolated peak.
    proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *a,p=pos,n=norm,**k:(p,n));handcenter=np.array([sign*.744,.445,-.025]);files=[]
    for view,angle,elev in [('dorsal',0,65),('palmar',0,-65),('oblique',sign*35,20)]:
        path=OUT/f'{chain}-whole-hand-{view}.png';render(proxy,path,angle=angle,elevation=elev,center=handcenter,span=.24,size=(1000,1000),caption=f'{chain} isolated peak | {view} | FingerProbe {time:.1f}s');files.append(path);result['captures'].append({'path':str(path.relative_to(ROOT)),'sha256':digest(path),'chain':chain,'state':'whole_hand_peak','angle':angle,'elevation':elev,'center_m':handcenter.tolist(),'span_m':.24,'pair':pair})
    sheet(files,OUT/f'{chain}-whole-hand-three-views.jpg',columns=3,thumb=(500,500))
    print(json.dumps({'chain':chain,'events':len(events),'moving_web_max_mm':row['moving_web_max_displacement_m']*1000,'wall_max_mm':row['neighbor_wall_max_displacement_m']*1000,'witness_intersects':narrow['current_pip_v02']['intersects']}),flush=True)
(OUT/'independent-root-web-context.json').write_text(json.dumps(result,indent=2)+'\n')
