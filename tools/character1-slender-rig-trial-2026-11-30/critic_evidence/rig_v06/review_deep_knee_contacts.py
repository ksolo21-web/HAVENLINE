"""Independent finite-face and exposed-view diagnosis of v06 deep knee contacts."""
from pathlib import Path
from types import SimpleNamespace
import ast,hashlib,json,os,sys
import numpy as np
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools'));sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,render,sheet
import triangle_collision as C
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
model=GLB(ROOT/'local_rig/character1-slender-body-trial-v06.glb')
assert hashlib.sha256(model.path.read_bytes()).hexdigest()=='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'
ai=next(i for i,a in enumerate(model.j['animations'])if a['name']=='DeepKneeProbe')
for path,func in [(ROOT/'critic_evidence/rig_v05/review_pip_volume.py','finite'),(ROOT/'critic_evidence/rig_v05/capture_pip_exposed_views.py','first_hit')]:
    tree=ast.parse(path.read_text());exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef)and n.name==func],type_ignores=[]),'independent_'+func,'exec'),globals())
out=HERE/'deep_knee_contact_context';out.mkdir(exist_ok=True)
cases=[('L_finite',1.4666666984558105,[116024,129478]),('L_segment',1.4333332777023315,[114316,130569])]
data={'candidate_sha256':hashlib.sha256(model.path.read_bytes()).hexdigest(),'scope':'Targeted current DeepKneeProbe contacts; full clip scan is separate','cases':[],'captures':[]}
for name,t,pair in cases:
    pos,norm=model.pose(ai,t);tri=pos[model.faces];lo=tri.min(1);hi=tri.max(1)
    ev,stats=C.narrow(pos,model.faces,np.asarray([pair]),np.ones(len(model.faces),bool));assert len(ev)==1
    rest_events,_=C.narrow(model.pos.astype(float),model.faces,np.asarray([pair]),np.ones(len(model.faces),bool))
    a,b=tri[pair];context={'a_to_b':finite(a,b),'b_to_a':finite(b,a)};event=next(iter(ev.values()))
    normals=np.cross(tri[pair,1]-tri[pair,0],tri[pair,2]-tri[pair,0]);normals/=np.linalg.norm(normals,axis=1)[:,None]
    record={'name':name,'clip':'DeepKneeProbe','time_s':t,'pair':pair,'event':event,'scan_stats':stats,'rest_events':list(rest_events.values()),'finite_context':context,'posed_face_normals':normals.tolist(),'normal_dot':float(normals[0]@normals[1]),'rest_positions_m':model.pos[model.faces[pair]].tolist(),'posed_positions_m':tri[pair].tolist(),'source_centroid_separation_m':float(np.linalg.norm(model.pos[model.faces[pair[0]]].mean(0)-model.pos[model.faces[pair[1]]].mean(0)))}
    print(json.dumps({k:v for k,v in record.items()if k not in ['rest_positions_m','posed_positions_m','scan_stats']}),flush=True)
    bary=np.array([[1/3,1/3,1/3],[.8,.1,.1],[.1,.8,.1],[.1,.1,.8]])
    witness=np.array([v['position_m']for v in event['witnesses']]);points=np.vstack([bary@a,bary@b,witness,witness.mean(0)])
    scores=[]
    for el in [-75,-45,-15,15,45,75]:
        for az in range(-180,180,30):
            rad,elev=np.radians([az,el]);direction=np.array([np.sin(rad)*np.cos(elev),np.sin(elev),np.cos(rad)*np.cos(elev)])
            hits=[first_hit(tri,lo,hi,p,direction)for p in points];visible=[i for i,h in enumerate(hits)if h is None]
            scores.append({'angle':az,'elevation':el,'visible_sample_ids':visible,'hits':hits,'count':len(visible),'contact_count':sum(i>=8 for i in visible)})
    ranked=sorted(scores,key=lambda s:(s['contact_count'],s['count']),reverse=True);best=[ranked[0]]
    def vector(v):
        az,el=np.radians([v['angle'],v['elevation']]);return np.array([np.sin(az)*np.cos(el),np.sin(el),np.cos(az)*np.cos(el)])
    for v in ranked[1:]:
        if vector(v)@vector(best[0])<np.cos(np.radians(35)):
            best.append(v);break
    record['visibility']={'samples_m':points.tolist(),'sample_semantics':'0..3 thigh samples,4..7 calf samples,8..9 intersection endpoints,10 midpoint','chosen_views':best,'all_72_directions':scores,'limits':'Sampled line-of-sight; positive hits below0.5 micrometres treated as originating surface. Occlusion does not erase actual intersections.'}
    proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *args,p=pos,n=norm,**kw:(p,n))
    center=witness.mean(0);files=[]
    for az,el in [(0,0),(90,0),(180,0),(-90,0),(45,-15),(145,-15)]:
        file=out/f'{name}-context-{az}-{el}.png';render(proxy,file,angle=az,elevation=el,center=center,span=.34,size=(1000,1000),caption=f'v06 {name} | DeepKnee {t:.6f}s | {az}/{el}');files.append(file)
        data['captures'].append({'path':str(file.relative_to(ROOT)),'sha256':hashlib.sha256(file.read_bytes()).hexdigest(),'name':name,'kind':'textured_context','angle':az,'elevation':el,'center_m':center.tolist(),'span_m':.34})
    sheet(files,out/f'{name}-six-context-views.jpg',columns=3,thumb=(500,500));files=[]
    faces=np.arange(model.faces.size,dtype=np.uint32).reshape(-1,3);uv=np.full((model.faces.size,2),.5,dtype=np.float32);uv[pair[0]*3:pair[0]*3+3,0]=.125;uv[pair[1]*3:pair[1]*3+3,0]=.875
    tex=np.empty((4,12,3),np.uint8);tex[:]=[180,180,180];tex[:,:4]=[45,210,225];tex[:,8:]=[240,75,60]
    diag=SimpleNamespace(path=model.path,faces=faces,uv=uv,tex=tex,pose=lambda *args,**kw:(pos[model.faces].reshape(-1,3),norm[model.faces].reshape(-1,3)))
    for index,v in enumerate(best):
        for label,pr in [('textured',proxy),('diagnostic',diag)]:
            file=out/f'{name}-focus-{index}-{label}.png';render(pr,file,angle=v['angle'],elevation=v['elevation'],center=center,span=.070,size=(1000,1000),caption=f'{name} {label} | {v["angle"]}/{v["elevation"]} | thigh cyan; calf red');files.append(file)
            data['captures'].append({'path':str(file.relative_to(ROOT)),'sha256':hashlib.sha256(file.read_bytes()).hexdigest(),'name':name,'kind':label+'_focus','angle':v['angle'],'elevation':v['elevation'],'center_m':center.tolist(),'span_m':.070})
    sheet(files,out/f'{name}-four-focus-views.jpg',columns=2,thumb=(600,600));data['cases'].append(record)
    (out/'independent-deep-knee-context.partial.json').write_text(json.dumps(data,indent=2)+'\n')
    print(json.dumps({'case_complete':name,'chosen_visibility':[(v['angle'],v['elevation'],v['count'],v['contact_count'])for v in best]}),flush=True)
(out/'independent-deep-knee-context.json').write_text(json.dumps(data,indent=2)+'\n')
