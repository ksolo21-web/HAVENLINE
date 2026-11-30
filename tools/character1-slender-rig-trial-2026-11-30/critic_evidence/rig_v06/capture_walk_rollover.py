"""Fixed-world exact-v06 Walk toe-roll views, including right stance across loop."""
from pathlib import Path
import ast,ctypes,hashlib,json,math,subprocess,sys
import numpy as np
from PIL import Image,ImageDraw,ImageFont
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,ptr
SRC=ROOT/'local_rig/character1-slender-body-trial-v06.glb';SHA='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'
assert hashlib.sha256(SRC.read_bytes()).hexdigest()==SHA
m=GLB(SRC);floor=-.9519140124320984
lib=ctypes.CDLL(str(ROOT/'critic_evidence/rig_v03/raster_ground.so'))
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',14)
F=np.ascontiguousarray(m.faces,dtype=np.uint32);UV=np.ascontiguousarray(m.uv,dtype=np.float32);T=np.ascontiguousarray(m.tex,dtype=np.uint8)
tree=ast.parse((ROOT/'critic_evidence/rig_v03/capture_cycles.py').read_text())
exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef)and n.name in ['render','sheet']],type_ignores=[]),'ground_renderer','exec'),globals())
ai=next(i for i,a in enumerate(m.j['animations'])if a['name']=='WalkForward');dur=m.duration(ai)
root=next(i for i,n in enumerate(m.j['nodes'])if n.get('name')=='Root')
travel=m.globals(ai,dur)[root,:3,3]-m.globals(ai,0)[root,:3,3]
used=np.unique(m.faces);out=HERE/'walk_rollover_fixed_world';out.mkdir(exist_ok=True);cases=[]
for side,start,finish,sign in [('L',.45,.80,1),('R',1.05,1.40,-1)]:
    ts=np.linspace(start,finish,22);rows=used[(m.pos[used,1]<-.60)&(m.pos[used,0]*sign>0)]
    def pose(t):
        cycle=math.floor(t/dur);p,n=m.pose(ai,float(t-cycle*dur));return p+cycle*travel,n
    poses=[pose(t)for t in ts];allpoints=np.concatenate([p[rows]for p,n in poses]);center=(allpoints.min(0)+allpoints.max(0))*.5
    center[1]=floor+.18;views=[('side',90*sign),('quarter',45*sign)];paths={n:[]for n,_ in views};records=[]
    for i,(t,(p,n)) in enumerate(zip(ts,poses)):
        rec={'time_s':float(t),'rows_min_y_m':float(p[rows,1].min()),'files':[]}
        for name,angle in views:
            folder=out/f'{side}_{name}';folder.mkdir(exist_ok=True);f=folder/f'{i:04d}.png'
            render(p,n,angle,center,.46,(850,750),f'v06 WalkForward {side} | fixed world {name} | {t:.6f}s | {i+1}/{len(ts)}').save(f)
            paths[name].append(f);rec['files'].append({'path':str(f.relative_to(ROOT)),'sha256':hashlib.sha256(f.read_bytes()).hexdigest()})
        records.append(rec)
    sheets=[];videos=[]
    for name,files in paths.items():
        for startidx in range(0,len(files),12):
            f=out/f'{side}_{name}-{startidx:02d}-{min(startidx+12,len(files))-1:02d}.jpg';sheet(files[startidx:startidx+12],f,columns=4,thumb=(425,375));sheets.append(str(f.relative_to(ROOT)))
        video=out/f'{side}_{name}.mp4';subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate',str(21/(finish-start)),'-i',str(out/f'{side}_{name}'/'%04d.png'),'-c:v','libx264','-threads','1','-crf','18','-pix_fmt','yuv420p',str(video)],check=True);videos.append(str(video.relative_to(ROOT)))
    cases.append({'side':side,'times_s':ts.tolist(),'fixed_center_m':center.tolist(),'span_m':.46,'views':views,'sheets':sheets,'videos':videos,'frames':records})
    print(json.dumps({'complete_side':side,'frames':len(ts)*len(views)}),flush=True)
(out/'manifest.json').write_text(json.dumps({'candidate_sha256':SHA,'clip':'WalkForward','floor_y_m':floor,'scope':'Fixed-world toe-roll closeups. Entire mesh is rendered with camera crop only; no per-frame camera or vertical correction. Right stance crosses the exact loop with declared Root travel carried forward.','cases':cases,'candidate_unchanged':hashlib.sha256(SRC.read_bytes()).hexdigest()==SHA},indent=2)+'\n')
print('FIXED WORLD WALK ROLLOVER COMPLETE',flush=True)
