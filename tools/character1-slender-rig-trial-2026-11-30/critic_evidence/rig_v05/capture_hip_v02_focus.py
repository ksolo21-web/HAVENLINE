"""Actual complete-mesh source/posed crops for v02 fold and strain review."""
from types import SimpleNamespace
import json,os
import numpy as np
from verify_moderate_run import Evaluator,ROOT,HERE
from render_glb import GLB,render,sheet

OUT=HERE/'continuous_hip_v02_review';e=Evaluator();m=e.model
w=np.load(ROOT/'evidence/rig_v05/continuous_hip_field_v02/weights.npz')
source=GLB(ROOT/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb')
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')

def posed(t):
    world=e.world('Run',t);p=e.posed(world,joints=w['joints'],weights=w['weights'].astype(float));mat=world[e.jointnodes]@m.ibm.astype(float);n=np.zeros_like(p)
    for k in range(4):n+=w['weights'][:,k,None]*np.einsum('nij,nj->ni',mat[w['joints'][:,k],:3,:3],m.norm.astype(float))
    n/=np.linalg.norm(n,axis=1)[:,None]
    return p,n

def proxy(model,p,n):
    return SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *a,**kw:(p,n))

views=[];folds=[];strains=[]
foldrows=np.unique(m.faces[[84516,85301,86097,86098]])
for name,t in [('source',None),('Run020',.2),('Run060',.6)]:
    model=source if t is None else m
    p,n=(source.pos.astype(float),source.norm.astype(float)) if t is None else posed(t)
    center=p[foldrows].mean(0)
    for az in [-90,-135,180]:
        f=OUT/f'fold-{name}-{az}.png';render(proxy(model,p,n),f,angle=az,elevation=0,center=center,span=.22,size=(720,720),caption=f'Original fold region | {name} | {az} deg | whole mesh')
        folds.append(f);views.append({'path':str(f.relative_to(ROOT)),'kind':'fold','state':name,'time_s':t,'angle':az,'center':center.tolist(),'span_m':.22})
sheet(folds,OUT/'original-fold-source-and-motion-nine-views.jpg',columns=3,thumb=(420,420))
for name,t,edge in [('maximum-extension',.5833333333333334,[61174,61521]),('minimum-ratio',.225,[46671,47085])]:
    for state in ['source','posed']:
        model=source if state=='source' else m
        p,n=(source.pos.astype(float),source.norm.astype(float)) if state=='source' else posed(t)
        center=p[edge].mean(0)
        for az in [0,-50,50,180]:
            f=OUT/f'strain-{name}-{state}-{az}.png';render(proxy(model,p,n),f,angle=az,elevation=-6,center=center,span=.36,size=(720,720),caption=f'{name} | {state} {t:.5f}s | {az} deg')
            strains.append(f);views.append({'path':str(f.relative_to(ROOT)),'kind':'strain','state':state,'time_s':t,'angle':az,'edge':edge,'center':center.tolist(),'span_m':.36})
sheet(strains,OUT/'strain-source-and-motion-sixteen-views.jpg',columns=4,thumb=(420,420))
(OUT/'actual-focus-manifest.json').write_text(json.dumps({'weights_sha256':'fd727a8b6a470cc0315e85de06e17a1e83f730fd3bc756729995d5b3bd5ae8ad','keys_sha256':'a7efbe3a3fa09a6d5411253ae57ae95a9bedfc7db197f5a74283ecb36a3cf920','source_sha256':'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634','method':'Complete actual textured model; camera crop only. Source states render original Meshy GLB. Posed states use frozen packed weights and trial keys. Local camera centers follow the same source witness region for shape comparison; no ground/contact claim. No witness overlay obscures the surfaces.','views':views},indent=2)+'\n')
print(json.dumps({'fold_views':len(folds),'strain_views':len(strains)}))
