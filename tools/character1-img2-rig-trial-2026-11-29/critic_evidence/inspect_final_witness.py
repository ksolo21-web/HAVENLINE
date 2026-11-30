import sys,json,pathlib,copy
import numpy as np
from PIL import Image,ImageDraw
sys.path.insert(0,str(pathlib.Path(__file__).parent))
from full_cycle import GLB,render
BASE=pathlib.Path('/workspace/scratch/5965ad90f4e4')
out=pathlib.Path(sys.argv[2] if len(sys.argv)>2 else '/dev/shm/5965ad90f4e4-final-witnesses');out.mkdir(exist_ok=True)
candidate=pathlib.Path(sys.argv[1]) if len(sys.argv)>1 else BASE/'meshy_output/havenline-character-copy/adapted_candidate/Havenline-Character1-Img2-Adapted-Copy.glb'
models={'candidate':GLB(candidate),'source':GLB(BASE/'source_assets/repo_Character1Fresh.glb')}
events=json.load(open('/tmp/havenline-rig-current-evidence/full_surface/quick-witnesses.json'))['worst_per_clip_face_pair']
targets=[('Walk',94,25021),('Walk',3624,23332),('Run',802,16140),('Run',1654,15668),('Walk',10040,23664),('Run',20086,22813)]
report=[]
for clip,fa,fb in targets:
 e=next(x for x in events if x['clip']==clip and x['candidate']['face_a']==fa and x['candidate']['face_b']==fb);t=e['time_seconds'];w=e['candidate']['witnesses'];c=np.mean([x['position_m'] for x in w],axis=0)
 side=-1 if c[0]<0 else 1;angles=[90*side,40*side,140*side]
 entries=[]
 for version,m in models.items():
  ai=next(i for i,a in enumerate(m.j['animations']) if a['name']==clip);p,n=m.pose(ai,t)
  for k,angle in enumerate(angles):
   f=out/f'{clip}_{fa}_{fb}_{version}_{k}.png'
   im=render(m,p,n,angle,c,.62,size=(768,768),label=f'{version} {clip} {t:.6f}s faces {fa}/{fb} view {angle}');im.save(f);entries.append(str(f))
   # Isolate the exact triangles only in a separate diagnostic, preserving world positions.
   mm=copy.copy(m);mm.faces=m.faces[[fa,fb]]
   iso=render(mm,p,n,angle,c,.12,size=(768,768),label=f'Actual two faces, {version}, {clip} {t:.6f}s');iso.save(out/f'{clip}_{fa}_{fb}_{version}_{k}_isolated.png')
 report.append({'clip':clip,'time':t,'faces':[fa,fb],'length_m':e['candidate']['intersection_length_m'],'center':c.tolist(),'images':entries})
(out/'manifest.json').write_text(json.dumps(report,indent=2))
print(out)
