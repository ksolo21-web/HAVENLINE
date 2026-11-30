"""Read-only exposed axilla inspection, exact v06 bytes and previous v05 comparison."""
from pathlib import Path
from types import SimpleNamespace
import ast, hashlib, json, os, subprocess, sys
import numpy as np

HERE=Path(__file__).resolve().parent; ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,render,sheet
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
tree=ast.parse((ROOT/'critic_evidence/rig_v05/capture_pip_exposed_views.py').read_text())
exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='first_hit'],type_ignores=[]),'independent_first_hit','exec'),globals())
new=GLB(ROOT/'local_rig/character1-slender-body-trial-v06.glb')
old=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
sha='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'
assert hashlib.sha256(new.path.read_bytes()).hexdigest()==sha
assert np.array_equal(new.pos,old.pos) and np.array_equal(new.faces,old.faces)
ai=next(i for i,a in enumerate(new.j['animations']) if a['name']=='Walk')
oi=next(i for i,a in enumerate(old.j['animations']) if a['name']=='Walk')
t=.7250000238418579; edge=np.array([20524,21091]); pos,norm=new.pose(ai,t)
incident=np.where(np.any(np.isin(new.faces,edge),axis=1))[0]
both=np.where(np.sum(np.isin(new.faces,edge),axis=1)==2)[0]
tri=pos[new.faces];lo=tri.min(1);hi=tri.max(1)
points=np.vstack([pos[edge],pos[edge].mean(0),tri[incident].mean(1)])
def direction(az,el):
    a,e=np.radians([az,el]);return np.array([np.sin(a)*np.cos(e),np.sin(e),np.cos(a)*np.cos(e)])
scores=[]
for el in [-75,-45,-15,15,45,75]:
    for az in range(-180,180,30):
        hits=[first_hit(tri,lo,hi,p,direction(az,el)) for p in points]
        vis=[i for i,h in enumerate(hits) if h is None]
        scores.append({'angle':az,'elevation':el,'visible_samples':vis,'count':len(vis),'edge_count':sum(i<3 for i in vis),'hits':hits})
ranked=sorted(scores,key=lambda x:(x['edge_count'],x['count']),reverse=True);best=[ranked[0]]
for v in ranked[1:]:
    if direction(v['angle'],v['elevation'])@direction(best[0]['angle'],best[0]['elevation'])<np.cos(np.radians(35)):
        best.append(v);break
out=HERE/'axilla_exposed_sequence';out.mkdir(exist_ok=True)
center=pos[edge].mean(0);captures=[];static=[];records=[]
def proxy(p,n):return SimpleNamespace(path=new.path,faces=new.faces,uv=new.uv,tex=new.tex,pose=lambda *a,**kw:(p,n))
diagfaces=np.arange(new.faces.size,dtype=np.uint32).reshape(-1,3)
uv=np.full((new.faces.size,2),.5,dtype=np.float32)
for f in incident:uv[f*3:f*3+3,0]=.125
for f in both:uv[f*3:f*3+3,0]=.875
tex=np.empty((4,12,3),np.uint8);tex[:]=[180,180,180];tex[:,:4]=[45,210,225];tex[:,8:]=[240,75,60]
for label,(p,n) in [('rest',(new.pos.astype(float),new.norm.astype(float))),('v05',old.pose(oi,t)),('v06',(pos,norm))]:
    c=p[edge].mean(0) if label=='rest' else center
    records.append({'state':label,'edge_length_m':float(np.linalg.norm(p[edge[1]]-p[edge[0]])),'edge_positions_m':p[edge].tolist()})
    diag=SimpleNamespace(path=new.path,faces=diagfaces,uv=uv,tex=tex,pose=lambda *a,p=p,n=n,**kw:(p[new.faces].reshape(-1,3),n[new.faces].reshape(-1,3)))
    for j,v in enumerate(best):
        for typ,pr in [('textured',proxy(p,n)),('diagnostic',diag)]:
            file=out/f'{label}-view{j}-{typ}.png'
            render(pr,file,angle=v['angle'],elevation=v['elevation'],center=c,span=.12,size=(900,900),caption=f'{label} axilla | Walk {t:.6f}s | {v["angle"]}/{v["elevation"]} | {typ}')
            static.append(file);captures.append({'path':str(file.relative_to(ROOT)),'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
sheet(static,out/'source-v05-v06-twelve-exposed-views.jpg',columns=4,thumb=(450,450))
duration=max(float(new.acc(s['input'])[-1]) for s in new.j['animations'][ai]['samplers'])
times=np.linspace(0,duration,37);paths=[[],[]];frames=[]
for i,tm in enumerate(times):
    p,n=new.pose(ai,float(tm));row={'time_s':float(tm),'edge_length_m':float(np.linalg.norm(p[edge[1]]-p[edge[0]])),'paths':[]}
    for j,v in enumerate(best):
        folder=out/f'view{j}';folder.mkdir(exist_ok=True);file=folder/f'{i:04d}.png'
        render(proxy(p,n),file,angle=v['angle'],elevation=v['elevation'],center=center,span=.20,size=(800,800),caption=f'v06 Walk axilla | {tm:.6f}s | view{j} | {i+1}/{len(times)}')
        paths[j].append(file);row['paths'].append(str(file.relative_to(ROOT)));captures.append({'path':str(file.relative_to(ROOT)),'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
    frames.append(row)
    if i%6==0: print(json.dumps({'done':i+1,'total':len(times),'views':len(best)}),flush=True)
sheets=['source-v05-v06-twelve-exposed-views.jpg'];videos=[]
for j,files in enumerate(paths):
    for start in range(0,len(files),18):
        f=out/f'view{j}-{start:02d}-{min(start+18,len(files))-1:02d}.jpg';sheet(files[start:start+18],f,columns=6,thumb=(300,300));sheets.append(f.name)
    video=out/f'view{j}.mp4';subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate','30','-i',str(out/f'view{j}'/'%04d.png'),'-c:v','libx264','-threads','1','-crf','18','-pix_fmt','yuv420p',str(video)],check=True);videos.append(video.name)
data={'candidate_sha256':sha,'clip':'Walk','witness_time_s':t,'edge':edge.tolist(),'incident_faces':incident.tolist(),'edge_faces':both.tolist(),'positions_source_m':new.pos[edge].tolist(),'comparison':records,'visibility_samples_m':points.tolist(),'visibility':scores,'chosen_views':best,'center_m':center.tolist(),'temporal_span_m':.20,'static_span_m':.12,'captures':captures,'frames':frames,'sheets':sheets,'videos':videos,'limits':'Whole mesh retained; camera crop and diagnostic colors only. Sampled rays select exposed witness views, not a proof of universal visibility. CPU original base-color/UV/normals, not native PBR certification.','candidate_unchanged':hashlib.sha256(new.path.read_bytes()).hexdigest()==sha}
(out/'manifest.json').write_text(json.dumps(data,indent=2)+'\n')
print(json.dumps({'complete':True,'selected':[(v['angle'],v['elevation'],v['count'],v['edge_count'])for v in best]}),flush=True)
