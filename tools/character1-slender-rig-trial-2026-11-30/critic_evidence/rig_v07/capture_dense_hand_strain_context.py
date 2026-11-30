"""Read-only full-mesh crops for current exported hand strain/contact witnesses."""
from pathlib import Path
from types import SimpleNamespace
import ast, hashlib, json, os, sys
import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,render,sheet
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
OUT=HERE/'dense_hand_strain_context';OUT.mkdir(exist_ok=True)
SRC=ROOT/'local_rig/character1-slender-rig-v07.glb'
SHA='7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
digest=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert digest(SRC)==SHA
m=GLB(SRC)
def extract(path,name):
    tree=ast.parse(path.read_text());fn=next(x for x in tree.body if isinstance(x,ast.FunctionDef) and x.name==name)
    scope={'np':np};exec(compile(ast.Module(body=[fn],type_ignores=[]),str(path),'exec'),scope);return scope[name]
first_hit=extract(ROOT/'critic_evidence/rig_v05/capture_pip_exposed_views.py','first_hit')
finite=extract(ROOT/'critic_evidence/rig_v05/review_pip_volume.py','finite')
ai=next(i for i,a in enumerate(m.j['animations']) if a['name']=='HandRanges')
t=2.700000047683716;p,n=m.pose(ai,t);tr=p[m.faces];lo,hi=tr.min(1),tr.max(1)
dirs=[]
for elevation in [-75,-45,-15,15,45,75]:
    for angle in range(-180,180,30):
        a,e=np.radians([angle,elevation]);dirs.append((angle,elevation,np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])))
cases=[('Left-Little-extension',[92783,92814],[53401,53761],.080),('Left-Middle-root-compression',[180586], [100549,103620],.045),('Right-Middle-PIP',[116718,117829],None,.045),('Left-Middle-PIP',[95219,97005],None,.045)]
records=[]
for name,faces,edge,span in cases:
    foc=tr[faces];center=foc.mean((0,1));bary=np.array([[1/3,1/3,1/3],[.8,.1,.1],[.1,.8,.1],[.1,.1,.8]])
    samples=np.concatenate([bary@tri for tri in foc]);vis=[]
    for a,e,d in dirs:
        hits=[first_hit(tr,lo,hi,x,d) for x in samples];vis.append({'angle':a,'elevation':e,'direction':d.tolist(),'visible_count':sum(h is None for h in hits),'hits':hits})
    ranked=sorted(vis,key=lambda v:v['visible_count'],reverse=True);views=[ranked[0]]
    views.append(next(v for v in ranked[1:] if np.dot(v['direction'],views[0]['direction'])<np.cos(np.radians(45))))
    captures=[]
    for vi,v in enumerate(views):
        files=[]
        for time in [2.10,2.40,t,3.00,3.30]:
            pp,nn=m.pose(ai,time);proxy=SimpleNamespace(path=m.path,faces=m.faces,uv=m.uv,tex=m.tex,pose=lambda *args,P=pp,N=nn,**kw:(P,N))
            path=OUT/f'{name}-v{vi}-{time:.8f}.png'
            render(proxy,path,angle=v['angle'],elevation=v['elevation'],center=center,span=span,size=(900,900),caption=f'v07 {name} | HandRanges {time:.6f}s | {v["angle"]}/{v["elevation"]} | actual full mesh')
            files.append(path);captures.append({'path':str(path.relative_to(ROOT)),'sha256':digest(path),'time_s':time,'angle':v['angle'],'elevation':v['elevation'],'center_m':center.tolist(),'span_m':span})
        path=OUT/f'{name}-v{vi}-entry-peak-exit.jpg';sheet(files,path,columns=5,thumb=(500,500));captures.append({'path':str(path.relative_to(ROOT)),'sha256':digest(path),'sheet':True})
    rec={'name':name,'faces':faces,'edge':edge,'time_s':t,'selected_views':views,'all_72_direction_visibility':vis,'captures':captures}
    if edge:
        rec['rest_edge_m']=float(np.linalg.norm(m.pos[edge[1]]-m.pos[edge[0]]));rec['posed_edge_m']=float(np.linalg.norm(p[edge[1]]-p[edge[0]]))
    else:
        rec['finite']={'a_to_b':finite(foc[0],foc[1]),'b_to_a':finite(foc[1],foc[0])}
    records.append(rec);print(name,'complete',flush=True)
report={'candidate_sha256':SHA,'cases':records,'candidate_unchanged':digest(SRC)==SHA,'limits':'All original triangles remain visible to rasterizer. Fixed anatomical crop, actual exported poses. CPU diffuse diagnostic only. Ray tests select exposed directions; not an all-view visibility proof. Edge strain and finite signed-plane range do not alone decide practical quality.','visual_review':'Pending actual independent image inspection.'}
(OUT/'manifest.json').write_text(json.dumps(report,indent=2)+'\n');print('manifest',digest(OUT/'manifest.json'),flush=True)
