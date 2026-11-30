"""Independent actual exported-v06 body evidence; no model or motion edits."""
from pathlib import Path
import argparse, ast, ctypes, hashlib, json, math, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB,ptr
SRC=ROOT/'local_rig/character1-slender-body-trial-v06.glb'
EXPECTED='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'
assert hashlib.sha256(SRC.read_bytes()).hexdigest()==EXPECTED
m=GLB(SRC);used=np.unique(m.faces);rest,_=m.pose();floor=-.9519140124320984
lo=rest[used].min(0);hi=rest[used].max(0);height=hi[1]-lo[1];base_center=(lo+hi)*.5
lib=ctypes.CDLL(str(ROOT/'critic_evidence/rig_v03/raster_ground.so'))
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',15)
F=np.ascontiguousarray(m.faces,dtype=np.uint32);UV=np.ascontiguousarray(m.uv,dtype=np.float32);T=np.ascontiguousarray(m.tex,dtype=np.uint8)
tree=ast.parse((ROOT/'critic_evidence/rig_v03/capture_cycles.py').read_text())
exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef)and n.name in ['render','sheet']],type_ignores=[]),'independent_ground_renderer','exec'),globals())
views=[('front',0),('back',180),('left',-90),('right',90),('front_quarter',35),('rear_quarter',145)]
rootnode=next(i for i,n in enumerate(m.j['nodes'])if n.get('name')=='Root');rootrest=m.globals()[rootnode,:3,3]
clips={a['name']:i for i,a in enumerate(m.j['animations'])}
ap=argparse.ArgumentParser();ap.add_argument('--preflight',action='store_true');ap.add_argument('--clips',nargs='*',default=['Walk','Run','DeepKneeProbe','WalkForward','RunForward']);args=ap.parse_args()
manifest={'candidate':str(SRC.relative_to(ROOT)),'sha256':EXPECTED,'scope':'Actual exported body trial only. Legacy HandRanges/FingerProbe explicitly unapproved. Body gait images include the actual hands but do not certify hand function.','renderer':'Actual GLB skin evaluation, original base-color/UV and normals under a CPU textured renderer; not native PBR certification','ground_y':floor,'vertical_camera_and_floor':'Fixed per view across each complete clip, no per-frame vertical correction','forward_cameras':'Whole body fixed at midpoint of Root horizontal travel; leg cameras follow Root X/Z only. World-ground ticks are fixed.','clips':[]}

if args.preflight:
    output=HERE/'preflight';output.mkdir(parents=True,exist_ok=True);captures=[]
    cases=[('Rest',None,0),('Walk','Walk',.30),('Walk_waist','Walk',.6833333333333333),('Walk_recovery','Walk',.72),('Run','Run',.20),('Run_other','Run',.60),('DeepKnee_L','DeepKneeProbe',1.5),('DeepKnee_R','DeepKneeProbe',4.5)]
    for label,clip,t in cases:
        ai=clips[clip]if clip else None;p,n=m.pose(ai,t);paths=[]
        for view,angle in views:
            file=output/f'{label}-{view}.png';render(p,n,angle,base_center,height*1.18,(850,900),f'v06 {label} {view} | {t:.6f}s').save(file);paths.append(file)
            captures.append({'clip':clip,'time_s':t,'view':view,'path':str(file.relative_to(ROOT)),'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
        center=base_center.copy();center[1]=floor+height*.255
        for view,angle in views[:4]:
            file=output/f'{label}-legs-{view}.png';render(p,n,angle,center,height*.64,(850,900),f'v06 {label} lower {view} | {t:.6f}s').save(file);paths.append(file)
            captures.append({'clip':clip,'time_s':t,'view':'legs_'+view,'path':str(file.relative_to(ROOT)),'sha256':hashlib.sha256(file.read_bytes()).hexdigest()})
        sheet(paths,output/f'{label}-ten-views.jpg',columns=5,thumb=(340,360))
        print(json.dumps({'preflight_complete':label,'views':len(paths)}),flush=True)
    manifest['captures']=captures;manifest['candidate_hash_unchanged']=hashlib.sha256(SRC.read_bytes()).hexdigest()==EXPECTED
    (output/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
    raise SystemExit

for name in args.clips:
    ai=clips[name];duration=m.duration(ai);forward=name.endswith('Forward');out=HERE/'cycles'/name;out.mkdir(parents=True,exist_ok=True)
    # Every chronological rendered sample is preserved. Slow diagnostic motion
    # is captured at24Hz; locomotion has at least30 samples per second.
    fps=24 if name=='DeepKneeProbe'else 30
    count=max(2,round(duration*fps));times=np.linspace(0,duration,count,endpoint=False)
    useviews=views if not forward else[views[0],views[2],views[3]]
    paths={v:[]for v,_ in useviews};paths.update({f'legs_{v}':[]for v,_ in views[:4]})
    travel=m.globals(ai,duration)[rootnode,:3,3]-m.globals(ai,0)[rootnode,:3,3]
    for frame,t in enumerate(times):
        p,n=m.pose(ai,float(t));root_delta=m.globals(ai,float(t))[rootnode,:3,3]-rootrest
        center=base_center.copy();center[[0,2]]+=travel[[0,2]]*.5
        for view,angle in useviews:
            folder=out/view;folder.mkdir(exist_ok=True);file=folder/f'{frame:04d}.png'
            size=(960,800)if forward else(700,800)
            if not file.exists():render(p,n,angle,center,height*1.18,size,f'v06 {name} {view} | {t:.4f}s | {frame+1}/{count}').save(file)
            paths[view].append(file)
        center=base_center.copy();center[1]=floor+height*.255;center[[0,2]]+=root_delta[[0,2]]
        for view,angle in views[:4]:
            folder=out/('legs_'+view);folder.mkdir(exist_ok=True);file=folder/f'{frame:04d}.png'
            if not file.exists():render(p,n,angle,center,height*.64,(800,800),f'v06 {name} legs {view} | {t:.4f}s | {frame+1}/{count}').save(file)
            paths['legs_'+view].append(file)
        if frame%12==0:print(json.dumps({'clip':name,'time_samples_done':frame+1,'required':count,'views_per_sample':len(paths)}),flush=True)
    sheets=[];videos=[]
    for view,files in paths.items():
        pages=[]
        for start in range(0,len(files),36):
            page=out/f'{view}-frames-{start:04d}-{min(start+36,len(files))-1:04d}.jpg';sheet(files[start:start+36],page,columns=6,thumb=(280,320));pages.append(str(page.relative_to(ROOT)))
        sheets.extend(pages)
        video=out/(view+'.mp4');subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate',str(count/duration),'-i',str(out/view/'%04d.png'),'-c:v','libx264','-threads','1','-crf','19','-pix_fmt','yuv420p',str(video)],check=True);videos.append(str(video.relative_to(ROOT)))
    row={'name':name,'duration_s':duration,'times_s':times.tolist(),'actual_frame_rate_hz':count/duration,'frames_per_view':count,'view_names':list(paths),'frame_count':count*len(paths),'root_travel_m':travel.tolist(),'sheets':sheets,'videos':videos,'frame_files':[{'path':str(p.relative_to(ROOT)),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()}for files in paths.values()for p in files]}
    manifest['clips'].append(row);(HERE/'cycle-manifest.partial.json').write_text(json.dumps(manifest,indent=2)+'\n')
    print(json.dumps({'clip_complete':name,'frames':row['frame_count'],'views':len(paths)}),flush=True)
manifest['candidate_hash_unchanged']=hashlib.sha256(SRC.read_bytes()).hexdigest()==EXPECTED
(HERE/'cycle-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print('ALL REQUESTED BODY CYCLE CAPTURES COMPLETE',flush=True)
