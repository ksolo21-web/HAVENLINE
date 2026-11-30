"""Independent read-only v06 local surface context at recorded Walk witnesses."""
from pathlib import Path
from types import SimpleNamespace
import ast,hashlib,json,os,sys
import numpy as np
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools'));sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,render,sheet
import triangle_collision as C
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
new=GLB(ROOT/'local_rig/character1-slender-body-trial-v06.glb');old=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
assert hashlib.sha256(new.path.read_bytes()).hexdigest()=='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'
assert np.array_equal(new.pos,old.pos)and np.array_equal(new.faces,old.faces)
tree=ast.parse((ROOT/'critic_evidence/rig_v05/review_pip_volume.py').read_text())
exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef)and n.name=='finite'],type_ignores=[]),'finite_face_context','exec'),globals())
out=HERE/'witness_context';out.mkdir(exist_ok=True)
cases=[{'name':'left_axilla','time':.7250000238418579,'edge':[20524,21091],'span':.18,'views':[(0,-12),(55,-12),(90,-12),(145,-12)]},
       {'name':'left_rear_waist','time':.6833333373069763,'pair':[65609,176798],'span':.12,'views':[(60,0),(90,0),(145,0),(180,0)]}]
data={'candidate_sha256':hashlib.sha256(new.path.read_bytes()).hexdigest(),'scope':'Two recorded Walk witnesses, actual whole-mesh camera crop and repaired rest comparison','cases':[],'captures':[]}
for case in cases:
    poses={}
    for name,model in [('v05',old),('v06',new)]:
        ai=next(i for i,a in enumerate(model.j['animations'])if a['name']=='Walk');poses[name]=model.pose(ai,case['time'])
    poses['repaired_rest']=(new.pos.astype(float),new.norm.astype(float))
    ids=np.asarray(case['edge'])if'edge'in case else np.unique(new.faces[case['pair']])
    center=poses['v06'][0][ids].mean(0);files=[];record={**case,'center_m':center.tolist(),'source_positions_m':new.pos[ids].tolist(),'states':{}}
    for state in ['repaired_rest','v05','v06']:
        p,n=poses[state];rec={'vertex_positions_m':p[ids].tolist()}
        if'edge'in case:
            rec['edge_length_m']=float(np.linalg.norm(p[ids[1]]-p[ids[0]]))
        else:
            ev,stats=C.narrow(p,new.faces,np.asarray([case['pair']]),np.ones(len(new.faces),bool))
            a,b=p[new.faces[case['pair']]];rec.update({'event':list(ev.values()),'narrow_stats':stats,'finite_context':{'a_to_b':finite(a,b),'b_to_a':finite(b,a)}})
        record['states'][state]=rec
        actualcenter=p[ids].mean(0)if state=='repaired_rest'else center
        proxy=SimpleNamespace(path=new.path,faces=new.faces,uv=new.uv,tex=new.tex,pose=lambda *a,p=p,n=n,**kw:(p,n))
        for az,el in case['views']:
            path=out/f'{case["name"]}-{state}-{az}-{el}.png';render(proxy,path,angle=az,elevation=el,center=actualcenter,span=case['span'],size=(950,950),caption=f'{case["name"]} | {state} | Walk {case["time"]:.6f}s | {az}/{el}');files.append(path)
            data['captures'].append({'path':str(path.relative_to(ROOT)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'case':case['name'],'state':state,'center_m':actualcenter.tolist(),'span_m':case['span'],'angle':az,'elevation':el})
    sheet(files,out/f'{case["name"]}-twelve-views.jpg',columns=4,thumb=(475,475));data['cases'].append(record)
    print(json.dumps({'case_complete':case['name'],'states':record['states']},default=str),flush=True)
(out/'independent-body-witness-context.json').write_text(json.dumps(data,indent=2)+'\n')
