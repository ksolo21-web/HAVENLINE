"""Read-only exact root-web exposure and neutral diagnostic captures."""
from pathlib import Path
from types import SimpleNamespace
import ast, hashlib, json, os, sys
import numpy as np

HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB, render, sheet
OUT=HERE/'root_web_review';BASE=ROOT/'evidence/rig_v05/functional_thumb_opposition/finger_mcp_volume/v01'
model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
source=ast.parse((HERE/'capture_pip_exposed_views.py').read_text())
exec(compile(ast.Module(body=[n for n in source.body if isinstance(n,ast.FunctionDef) and n.name=='first_hit'],type_ignores=[]),'independent_visibility','exec'),globals())
data=json.loads((OUT/'independent-root-web-context.json').read_text());records=[];captures=[]
dirs=[]
for el in [-75,-45,-15,15,45,75]:
    for az in range(-180,180,30):
        a,e=np.radians([az,el]);dirs.append((az,el,np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])))
for case in data['cases']:
    chain=case['chain'];label=f"FingerProbe-{case['time_s']:.6f}";pair=case['pair']
    base=np.load(BASE/label/'baseline.npz');pure=np.load(BASE/label/'pure_spherical.npz')
    pos=base['positions'];tri=pos[model.faces];lo=tri.min(1);hi=tri.max(1)
    bary=np.array([[1/3,1/3,1/3],[.8,.1,.1],[.1,.8,.1],[.1,.1,.8]])
    web=bary@tri[pair[0]]
    witness=np.array([w['position_m']for w in case['states']['current_pip_v02']['event']['witnesses']])
    points=np.vstack([web,witness,witness.mean(0)])
    scores=[]
    for az,el,d in dirs:
        hits=[first_hit(tri,lo,hi,p,d)for p in points]
        visible=[i for i,h in enumerate(hits)if h is None]
        scores.append({'angle':az,'elevation':el,'visible_sample_ids':visible,'hits':hits,'count':len(visible),'web_count':sum(i<4 for i in visible),'witness_count':sum(i>=4 for i in visible)})
    ranked=sorted(scores,key=lambda s:(s['witness_count'],s['web_count']),reverse=True);best=[ranked[0]]
    def direction(v):
        a,e=np.radians([v['angle'],v['elevation']]);return np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])
    for candidate in ranked[1:]:
        if direction(candidate)@direction(best[0])<np.cos(np.radians(35)):
            best.append(candidate);break
    center=witness.mean(0);files=[]
    states={'repaired_rest':(model.pos.astype(float),model.norm.astype(float)), 'current_pip_v02':(base['positions'],base['normals']), 'pure_mcp_control':(pure['positions'],pure['normals'])}
    # This expanded geometry is used ONLY in diagnostic render proxies. No model is written.
    diagnostic_faces=np.arange(model.faces.size,dtype=np.uint32).reshape(-1,3)
    diagnostic_uv=np.full((model.faces.size,2),.5,dtype=np.float32)
    diagnostic_uv[pair[0]*3:pair[0]*3+3,0]=.125
    diagnostic_uv[pair[1]*3:pair[1]*3+3,0]=.875
    texture=np.empty((4,12,3),np.uint8);texture[:]=[180,180,180];texture[:,:4]=[45,210,225];texture[:,8:]=[240,75,60]
    for state,(p,n)in states.items():
        for index,view in enumerate(best):
            for diagnostic in [False,True]:
                material='diagnostic'if diagnostic else'textured'
                if diagnostic:
                    p2=p[model.faces].reshape(-1,3);n2=n[model.faces].reshape(-1,3)
                    proxy=SimpleNamespace(path=model.path,faces=diagnostic_faces,uv=diagnostic_uv,tex=texture,pose=lambda *a,p=p2,n=n2,**k:(p,n))
                else:proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *a,p=p,n=n,**k:(p,n))
                path=OUT/f'exposed-{chain}-{state}-{index}-{material}.png'
                caption=f'{chain} | {state} | {material} | {view["angle"]}/{view["elevation"]}'
                if diagnostic:caption+=' | web cyan; wall red'
                render(proxy,path,angle=view['angle'],elevation=view['elevation'],center=center,span=.018,size=(1000,1000),caption=caption)
                files.append(path);captures.append({'path':str(path.relative_to(ROOT)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'chain':chain,'state':state,'material':material,'angle':view['angle'],'elevation':view['elevation'],'center_m':center.tolist(),'span_m':.018,'pair':pair})
    sheet(files,OUT/f'exposed-{chain}-twelve-views.jpg',columns=4,thumb=(500,500))
    records.append({'chain':chain,'pair':pair,'samples_m':points.tolist(),'sample_semantics':'0..3 moving web barycentric samples; 4..5 crossing endpoints; 6 crossing midpoint','directions_tested':72,'chosen_views':best,'directions':scores,'limitations':'Sampled line-of-sight only. Positive hits under 0.5 micrometres are treated as the originating surface. Diagnostic colors identify exact triangles and are not model/material edits.'})
    print(json.dumps({'chain':chain,'chosen':[(v['angle'],v['elevation'],v['web_count'],v['witness_count'])for v in best]}),flush=True)
(OUT/'exposed-root-web-visibility.json').write_text(json.dumps({'records':records,'captures':captures},indent=2)+'\n')
