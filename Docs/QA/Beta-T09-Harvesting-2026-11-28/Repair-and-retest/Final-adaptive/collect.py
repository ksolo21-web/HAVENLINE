from pathlib import Path
import hashlib,json,shutil,subprocess as sp,sys,ast
from PIL import Image,ImageDraw
from io import BytesIO
root=Path(__file__).resolve().parent
src=root/sys.argv[1][:8]
out=src/'For-Alfred'
out.mkdir(exist_ok=True)
records={}
for case,stem,label,frames in [('fold','fold-and-return','Adaptive-fold-return',[3,10,18,24,33,46]),('portrait','portrait','Adaptive-portrait',[4,14,20,30,39,55]),('paid','paid-and-loaded','Paid-camp-high-load',[4,14,20,30,39,55]),('landscape','landscape','Normal-landscape',[4,14,20,30,39,55])]:
 d=src/case; p=d/(stem+'.mp4')
 r=json.loads((d/(stem+'.json')).read_text())
 assert hashlib.sha256(p.read_bytes()).hexdigest()==r['sha256']
 probe=json.loads(sp.check_output(['ffprobe','-v','error','-count_frames','-select_streams','v:0','-show_entries','stream=codec_name,width,height,avg_frame_rate,nb_read_frames,duration','-of','json',str(p)]))['streams'][0]
 assert int(probe['nb_read_frames'])==r['frames']
 sp.run(['ffmpeg','-v','error','-i',str(p),'-f','null','-'],check=True)
 events=[e['event'] for e in r['events']]
 counts=r['rows'][-1][6:8]; start=r['rows'][0][6:8]; typ={e:events.count(e) for e in ['impact_stone','deplete_stone','wolf_brace','enemy_attack','player_hurt','defeat','pickup_full']}
 assert typ['impact_stone']==3 and typ['deplete_stone']==1 and typ['wolf_brace']>=1
 assert typ['enemy_attack']>=1 and typ['defeat']==1
 assert all(row[-1]=='' for row in r['rows'])
 records[label]={'media':probe,'sha256':r['sha256'],'event_counts':typ,'stone_meat_start':start,'stone_meat_end':counts,'zoom_values':sorted(set(row[8] for row in r['rows'])),'staged_carry':r.get('staged_carry',{}),'final_carry':r.get('final_carry',{})}
 shutil.copyfile(p,out/(label+'.mp4'));shutil.copyfile(d/(stem+'.json'),out/(label+'.json'))
 w,h=probe['width'],probe['height'];scale=min(360/w,280/h);sw,sh=max(1,int(w*scale)),max(1,int(h*scale))
 plate=Image.new('RGB',(sw*3,(sh+20)*2));draw=ImageDraw.Draw(plate)
 for j,n in enumerate(frames):
  jpg=sp.check_output(['ffmpeg','-v','error','-threads','1','-i',str(p),'-vf',f'select=eq(n\\,{n}),scale={sw}:{sh}','-frames:v','1','-c:v','mjpeg','-f','image2pipe','pipe:1'])
  x,y=j%3*sw,j//3*(sh+20);plate.paste(Image.open(BytesIO(jpg)),(x,y));draw.text((x+3,y+sh+2),f'Frame {n}  |  {n/15:.2f} s')
 plate.save(out/(label+'.jpg'),quality=83)
for f in ['source.json']:shutil.copyfile(src/f,out/f)
shutil.copyfile(src/'fold/Fold-verification.json',out/'Fold-verification.json')
for f in ['launch.py','fold.gd','crowded.gd','paid-crowded.gd','summarize_fold.py']:shutil.copyfile(root/f,out/f)
(out/'Route-verification.json').write_text(json.dumps(records,indent=2)+'\n')
