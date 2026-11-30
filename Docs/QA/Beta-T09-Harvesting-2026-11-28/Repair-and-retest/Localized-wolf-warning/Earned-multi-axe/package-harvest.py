import gzip
import hashlib
import json
import subprocess as sp
import sys
import numpy as np
from pathlib import Path
from PIL import Image, ImageDraw,ImageFont
base=Path('/dev/shm/t09-c4-wolf')
rev='3083f56e7a578038b0fa2c36a3ba404a65e930dd'
p=base/'harness'/rev/'south'
out=base/'For-Alfred'/'Multi-axe-harvest'
originals=out/'Original-frames'
originals.mkdir(parents=True,exist_ok=True)
actions=json.loads((p/'Multi-axe-action.json').read_text());r=json.loads((p/'Route.json').read_text())
rows=r['samples'];chosen_id=actions['source']; first=r['first_frame']+1
landing=actions['matched_carry_flights'][0]
frames=[('Standing pine and earned tools',actions['standing']['native_frame']),
        ('First confirmed axe contact',actions['three_accepted_impacts'][0]['movie_process']),
        ('Third confirmed contact',actions['three_accepted_impacts'][2]['movie_process']),
        ('Tree tilting',actions['progressive_tilt']['native_frame']),
        ('Felled canopy',actions['terminal_tilt']['native_frame']),
        ('Cleared tree base',actions['cleared_and_yielding']['native_frame']),
        ('Airborne wood from this pine',actions['airborne_loot']['native_frame']),
        ('One log travels to the back',landing['first_native_frame']+2),
        ('That log reaches the pack',landing['landing']['process']+1)]
frame_ids=list({x[1] for x in frames})
sp.run([sys.executable,str(base/'harness/live_frame.py'),str(p),*map(str,frame_ids)],check=True)
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18)
board=Image.new('RGB',(1536,3*324),'#172430');draw=ImageDraw.Draw(board)
index=[]
details=Image.new('RGB',(990,3*245),'#172430')
detail_draw=ImageDraw.Draw(details)
row_at={int(x['movie_process']):x for x in rows}
for i,(label,idx) in enumerate(frames):
    f=p/'Live-originals'/f'{idx:05}.jpg'
    n=f'{i+1:02}-{idx:04}.jpg';dest=originals/n;dest.write_bytes(f.read_bytes());im=Image.open(f);im.thumbnail((512,288));x=i%3*512;y=i//3*324;board.paste(im,(x,y));draw.text((x+8,y+293),label,fill='white',font=font)
    row=row_at[idx]
    pts=list(row['bay_positions'].values())
    m=np.array([q['world']+[1.] for q in pts])
    target=np.array([list(map(float,q['camera'][1:-1].split(','))) for q in pts])
    matrix=np.linalg.solve(m,target)
    origin=row['tree_action']['position']
    if i>=7:
        moving=next((w for w in row['tree_action']['wood_in_flight'] if w['sequence']==landing['sequence']),None)
        origin=moving['world'] if moving else row['position']
    u,v=[round(t) for t in (np.array([*origin,1.])@matrix)]
    rect=(u-160,v-165,u+170,v+52)
    detail=Image.open(f).crop(rect)
    xx=i%3*330; yy=i//3*245
    details.paste(detail,(xx,yy))
    detail_draw.text((xx+4,yy+220),label,fill='white',font=font)
    index.append({'label':label,'native_frame':idx,'film_frame':idx-first,'diagnostic_crop_xyxy':list(rect),'crop_center_source_position':origin,'filename':'Original-frames/'+n,'sha256':hashlib.sha256(dest.read_bytes()).hexdigest()})
board.save(out/'Action-sequence.jpg',quality=92)
details.save(out/'Tree-and-loot-details.jpg',quality=94)
(out/'Original-frame-index.json').write_text(json.dumps(index,indent=2)+'\n')
(out/'Multi-axe-action.json').write_text(json.dumps(actions,indent=2)+'\n')
source=p/'Native.avi';start=actions['standing']['native_frame'];end=max(i for l,i in frames)+7
result=out/'Earned-multi-axe-cycle.mp4'
sp.run(['ffmpeg','-v','error','-y','-threads','2','-i',str(source),'-map','0:v','-map','0:a','-vf',f'trim=start_frame={start}:end_frame={end},setpts=PTS-STARTPTS','-af',f'atrim=start_sample={start*1600}:end_sample={end*1600},asetpts=PTS-STARTPTS','-c:v','libx264','-preset','fast','-crf','17','-pix_fmt','yuv420p','-threads','2','-c:a','aac','-b:a','192k','-movflags','+faststart',str(result)],check=True)
meta=json.loads(sp.check_output(['ffprobe','-v','error','-count_frames','-of','json','-show_streams',str(result)]))
v,a=meta['streams'];assert int(v['nb_read_frames'])==end-start and v['r_frame_rate']=='30/1' and a['channels']==2 and int(a['sample_rate'])==48000
sp.run(['ffmpeg','-v','error','-threads','2','-i',str(result),'-f','null','-'],check=True)
(out/'AV-readback.json').write_text(json.dumps({'source':rev,'tree':'a47b0d91aa80277e4fa1c35cafd237aa2d980082','scene':'res://field_opening.tscn','original_frame_start':start,'original_frame_end_exclusive':end,'frames':end-start,'method':'One continuous excerpt from same-run native Godot MovieWriter A/V, exact original MJPEG packets retained at named times. No inside cuts.','mp4_sha256':hashlib.sha256(result.read_bytes()).hexdigest(),'ffprobe':meta},indent=2)+'\n')
print(len(frames),start,end)
