"""Fresh full-mesh current-export forearm/elbow coverage of the wrist use state."""
from pathlib import Path
from types import SimpleNamespace
import hashlib
import json
import os
import subprocess
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB, render, sheet
os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT / 'pipeline_tools/source_identity_raster.so')
OUT = HERE / 'forearm_wrist_sequence'
OUT.mkdir(exist_ok=True)
SRC = ROOT / 'local_rig/character1-slender-rig-v07.glb'
SHA = '7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
digest = lambda p: hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert digest(SRC) == SHA
m = GLB(SRC)
ai = next(i for i,a in enumerate(m.j['animations']) if a['name'] == 'HandRanges')
times = np.linspace(7.4, m.duration(ai), 49)
views = []
for side, sign in [('L',1),('R',-1)]:
    for name, angle, elev in [('front',0,0),('back',180,0),('upper',0,70),('under',0,-70)]:
        folder = OUT / (side + '_' + name)
        folder.mkdir(exist_ok=True)
        views.append({'name':side+'_'+name,'side':side,'angle':angle,'elevation':elev,
                      'center_m':[sign*.50,.44,-.01],'span_m':.90,'folder':folder,'frames':[]})
for i,t in enumerate(times):
    p,n = m.pose(ai,float(t))
    proxy = SimpleNamespace(path=m.path, faces=m.faces, uv=m.uv, tex=m.tex, pose=lambda *a,**kw:(p,n))
    for v in views:
        f=v['folder']/f'{i:04d}.png'
        render(proxy,f,angle=v['angle'],elevation=v['elevation'],center=np.array(v['center_m']),span=v['span_m'],
               size=(720,720),caption=f'v07 HandRanges {t:.6f}s | {v["side"]} forearm/elbow {v["name"]} | actual full mesh')
        v['frames'].append({'time_s':float(t),'path':str(f.relative_to(ROOT)),'sha256':digest(f)})
    if i%12==0: print(json.dumps({'wrist_times_captured':i+1,'required_times':len(times),'views_each':8}),flush=True)
for v in views:
    v['sheets']=[]
    for i in range(0,len(times),12):
        f=v['folder']/f'chronological-{i:04d}-{min(i+11,len(times)-1):04d}.jpg'
        sheet([ROOT/x['path'] for x in v['frames'][i:i+12]],f,columns=4,thumb=(460,460))
        v['sheets'].append({'path':str(f.relative_to(ROOT)),'sha256':digest(f),
                            'first_frame':i,'last_frame':min(i+11,len(times)-1)})
    video=v['folder']/'wrist-entry-rotation-return.mp4'
    subprocess.run(['ffmpeg','-y','-loglevel','error','-framerate','24','-i',str(v['folder']/'%04d.png'),
                    '-c:v','libx264','-crf','20','-pix_fmt','yuv420p',str(video)],check=True)
    v['video']={'path':str(video.relative_to(ROOT)),'sha256':digest(video),
                'fps':24,'all_49_source_frames_retained':True,
                'final_endpoint_display_hold_s':1/24,
                'timing_note':'49 uniformly spaced actual samples over the two-second wrist segment; final endpoint remains on screen for one frame.'}
    del v['folder']
full=[]
for time in [0.,8.4]:
    p,n=m.pose(ai,time)
    proxy=SimpleNamespace(path=m.path,faces=m.faces,uv=m.uv,tex=m.tex,pose=lambda *a,**kw:(p,n))
    paths=[]
    for name,angle,elev in [('front',0,0),('back',180,0),('left',90,0),('right',-90,0),('front_quarter',35,8),('rear_quarter',145,8)]:
        f=OUT/f'wholebody-{time:.3f}-{name}.png'
        render(proxy,f,angle=angle,elevation=elev,center=np.array([0.,0.,0.]),span=2.20,
               size=(800,1000),caption=f'v07 HandRanges {time:.3f}s | {name} | actual full mesh')
        paths.append(f);full.append({'path':str(f.relative_to(ROOT)),'sha256':digest(f),'time_s':time,'angle':angle,'elevation':elev})
    sheet(paths,OUT/f'wholebody-{time:.3f}-six-views.jpg',columns=3,thumb=(400,500))
report={'candidate_sha256':SHA,'candidate':str(SRC.relative_to(ROOT)),
        'clip':'HandRanges','wrist_times_s':times.tolist(),'views':views,'full_body_static_context':full,
        'actual_full_mesh':True,'removed_or_hidden_faces':0,
        'method_scope':'Eight four-angle bilateral forearm/elbow views cover every24Hz pose of the entire7.4s-to-end wrist use state. Existing six-view full hand-cycle evidence covers the other hand actions. Full-body six-angle rest and peak context is additional, not a whole new body-motion approval.',
        'quality_approval':'PENDING_INDEPENDENT_VISUAL_REVIEW','candidate_unchanged':digest(SRC)==SHA}
f=OUT/'manifest.json';f.write_text(json.dumps(report,indent=2)+'\n')
print('MANIFEST',digest(f),flush=True)
