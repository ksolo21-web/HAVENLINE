"""Read-only exact-export cloth contact entry/exit evidence."""
from pathlib import Path
from types import SimpleNamespace
import hashlib,json,os,subprocess,sys
import numpy as np
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'));sys.path.insert(0,str(ROOT/'pipeline_tools'))
from render_glb import GLB,render,sheet
import triangle_collision as C
os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
src=ROOT/'local_rig/character1-slender-body-trial-v06.glb'
sha='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'
assert hashlib.sha256(src.read_bytes()).hexdigest()==sha
m=GLB(src);ai=next(i for i,a in enumerate(m.j['animations'])if a['name']=='DeepKneeProbe')
context=json.loads((HERE/'deep_knee_contact_context/independent-deep-knee-context.json').read_text())
case=context['cases'][0];center=np.mean([x['position_m']for x in case['event']['witnesses']],axis=0)
times=np.linspace(.9,2.1,37);views=[('outside_low',60,-45),('front_inside',30,-15)]
out=HERE/'deep_knee_contact_sequence';out.mkdir(exist_ok=True)
paths={n:[]for n,_,_ in views};records=[]
for i,t in enumerate(times):
    p,n=m.pose(ai,float(t));proxy=SimpleNamespace(path=m.path,faces=m.faces,uv=m.uv,tex=m.tex,pose=lambda *args,p=p,n=n,**kw:(p,n))
    events,stats=C.narrow(p,m.faces,np.array([[116024,129478],[114316,130569]]),np.ones(len(m.faces),bool))
    row={'time_s':float(t),'events':list(events.values()),'captures':[]}
    for name,az,el in views:
        folder=out/name;folder.mkdir(exist_ok=True);file=folder/f'{i:04d}.png'
        render(proxy,file,angle=az,elevation=el,center=center,span=.20,size=(800,800),caption=f'v06 DeepKnee | {t:.6f}s | {name} | {i+1}/{len(times)}')
        paths[name].append(file);row['captures'].append({'path':str(file.relative_to(ROOT)),'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
    records.append(row)
    if i%6==0:print(json.dumps({'done':i+1,'total':len(times),'views':len(views)}),flush=True)
sheets=[];videos=[]
for name,files in paths.items():
    for start in range(0,len(files),18):
        page=out/f'{name}-{start:02d}-{min(start+18,len(files))-1:02d}.jpg';sheet(files[start:start+18],page,columns=6,thumb=(300,300));sheets.append(str(page.relative_to(ROOT)))
    video=out/f'{name}.mp4';subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate','30','-i',str(out/name/'%04d.png'),'-c:v','libx264','-threads','1','-crf','18','-pix_fmt','yuv420p',str(video)],check=True);videos.append(str(video.relative_to(ROOT)))
manifest={'candidate_sha256':sha,'scope':'Exact textured whole-mesh rendering of left deep-knee contact entry/exit; camera crop only. No geometry, pose, floor or per-frame camera correction.','clip':'DeepKneeProbe','center_m':center.tolist(),'span_m':.20,'views':views,'times_s':times.tolist(),'records':records,'sheets':sheets,'videos':videos,'candidate_unchanged':hashlib.sha256(src.read_bytes()).hexdigest()==sha}
(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print('DEEP CONTACT SEQUENCE COMPLETE',flush=True)
