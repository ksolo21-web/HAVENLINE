"""Select actual externally exposed views of PIP witness neighborhoods."""
from pathlib import Path
from types import SimpleNamespace
import os,sys,json,hashlib,math
import numpy as np
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,render,sheet
BASE=ROOT/'evidence/rig_v05/functional_thumb_opposition/finger_pip_volume'
OUT=HERE/'pip_volume_review'
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
review=json.loads((OUT/'independent-pip-context.json').read_text())
captures=[];records=[]
dirs=[]
for elev in [-75,-45,-15,15,45,75]:
    for az in range(-180,180,30):
        a,e=np.radians([az,elev]);d=np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])
        dirs.append((az,elev,d))

def first_hit(tri,lo,hi,origin,direction):
    safe=np.where(abs(direction)>1e-14,direction,np.where(direction>=0,1e-14,-1e-14))
    a=(lo-origin)/safe;b=(hi-origin)/safe
    near=np.maximum(np.minimum(a,b).max(axis=1),0);far=np.maximum(a,b).min(axis=1)
    ids=np.flatnonzero((far>=near-1e-10)&(far>5e-7)&(near<4))
    if not len(ids):return None
    t=tri[ids];e1=t[:,1]-t[:,0];e2=t[:,2]-t[:,0];p=np.cross(np.broadcast_to(direction,e2.shape),e2)
    det=np.einsum('ij,ij->i',e1,p);ok=abs(det)>1e-14
    inv=np.zeros_like(det);inv[ok]=1/det[ok];s=origin-t[:,0]
    u=np.einsum('ij,ij->i',s,p)*inv;q=np.cross(s,e1)
    v=q@direction*inv;dist=np.einsum('ij,ij->i',e2,q)*inv
    ok&=(u>=-1e-9)&(v>=-1e-9)&(u+v<=1+1e-9)&(dist>5e-7)&(dist<4)
    if not ok.any():return None
    k=np.flatnonzero(ok)[np.argmin(dist[ok])]
    return {'face':int(ids[k]),'distance_m':float(dist[k])}

for chain in ['Middle.L','Ring.L','Index.R','Middle.R','Index.L']:
    version='v02'if chain=='Index.L'else'v01'
    contexts=review['versions'][version]['cases'][-1]['changed_pip_events']
    witness=max([x for x in contexts if x['chain']==chain],key=lambda x:x['minority_side_max_m'])
    pair=witness['pair'];ar=np.load(BASE/version/'half_angle_fist.npz');pos=ar['positions'];tri=pos[model.faces]
    lo=tri.min(1);hi=tri.max(1);foc=tri[pair]
    bary=np.array([[1/3,1/3,1/3],[.8,.1,.1],[.1,.8,.1],[.1,.1,.8]])
    samples=np.concatenate([bary@foc[0],bary@foc[1]])
    scores=[]
    for az,elev,direction in dirs:
        hits=[first_hit(tri,lo,hi,p,direction)for p in samples]
        visible=[i for i,h in enumerate(hits)if h is None]
        scores.append({'angle':az,'elevation':elev,'visible_surface_samples':visible,'blocked_samples':hits,'count':len(visible)})
    ranked=sorted(scores,key=lambda x:x['count'],reverse=True)
    best=[ranked[0]]
    a,e=np.radians([best[0]['angle'],best[0]['elevation']]);direction0=np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])
    for s in ranked[1:]:
        a,e=np.radians([s['angle'],s['elevation']]);d=np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])
        if d@direction0<np.cos(np.radians(35)):
            best.append(s);break
    center=foc.mean((0,1));files=[]
    for state in ['baseline_fist','pure_spherical_fist','half_angle_fist']:
        data=np.load(BASE/version/(state+'.npz'));proxy=SimpleNamespace(path=model.path,faces=model.faces,uv=model.uv,tex=model.tex,pose=lambda *a,z=data,**k:(z['positions'],z['normals']))
        for i,v in enumerate(best):
            path=OUT/f'exposed-{version}-{chain}-{state}-{i}.png'
            render(proxy,path,angle=v['angle'],elevation=v['elevation'],center=center,span=.045,size=(900,900),caption=f'{chain} PIP | {state} | {v["angle"]}/{v["elevation"]} | witness {pair[0]}/{pair[1]}')
            files.append(path);captures.append({'path':str(path.relative_to(ROOT)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'version':version,'chain':chain,'state':state,'angle':v['angle'],'elevation':v['elevation'],'center_m':center.tolist(),'span_m':.045})
    sheet(files,OUT/f'exposed-{version}-{chain}-six-views.jpg',columns=2,thumb=(600,600))
    records.append({'version':version,'chain':chain,'pair':pair,'surface_samples_m':samples.tolist(),'directions_tested':len(dirs),'chosen_views':best,'all_visibility_samples':scores,'limits':'Eight barycentric surface samples per pair across72 external orthographic directions. This is sampled line-of-sight context, not proof of invisibility from every possible view. Positive hits below0.5micrometres are treated as the originating surface.'})
    print(json.dumps({'chain':chain,'best_visible_counts':[x['count']for x in best],'views':[(x['angle'],x['elevation'])for x in best]}),flush=True)
(OUT/'exposed-view-visibility.json').write_text(json.dumps({'patches':records,'captures':captures},indent=2)+'\n')
