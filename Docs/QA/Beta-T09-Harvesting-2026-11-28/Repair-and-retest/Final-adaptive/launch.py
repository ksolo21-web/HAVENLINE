import subprocess as s,os,sys,json,hashlib
from pathlib import Path
import argparse
parser=argparse.ArgumentParser(description='Record the T09 natural harvest / wolf overlap on the gameplay camera.')
parser.add_argument('project',type=Path)
parser.add_argument('output',type=Path)
parser.add_argument('--scenario',required=True,choices=['portrait','landscape','paid','fold'])
args=parser.parse_args()
if args.scenario=='paid':
 import time
 while (Path(__file__).parent/'hold-paid').exists():time.sleep(2)
script=Path(__file__).resolve().parent/('paid-crowded.gd' if args.scenario=='paid' else 'fold.gd' if args.scenario=='fold' else 'crowded.gd')
d=args.output.resolve()
d.mkdir(parents=True,exist_ok=True)
p=args.project.resolve()
name,size,adaptive,port={'portrait':('portrait','450x800','1',25111),'landscape':('landscape','800x450','0',25104),'fold':('fold-and-return','450x800','1',25113),'paid':('paid-and-loaded','672x504','0',25112)}[args.scenario]
env=dict(os.environ,DISPLAY=os.environ.get('DISPLAY',':111'),LP_NUM_THREADS='2',MESA_SHADER_CACHE_DISABLE='true',LIBGL_ALWAYS_SOFTWARE='1',XDG_DATA_HOME=str(d/('profile-'+name)),XDG_CACHE_HOME=os.environ.get('XDG_CACHE_HOME',str(d/'cache')),CROWD_PORT=str(port),CROWD_ACCESS=adaptive)
prof=Path(env['XDG_DATA_HOME'])/'Havenline-Level-1-Settlement-Trial';prof.mkdir(exist_ok=True,parents=True)
shader_cache=os.environ.get('HAVENLINE_SHADER_CACHE')
if shader_cache and not (prof/'shader_cache').exists():(prof/'shader_cache').symlink_to(Path(shader_cache).resolve())
dest=d/(name+'.mp4')
enc=s.Popen(['ffmpeg','-y','-v','error','-f','rawvideo','-video_size','800x800' if args.scenario=='fold' else size,'-pix_fmt','rgb24','-framerate','15','-i',f'tcp://127.0.0.1:{port}?listen=1','-c:v','libx264','-threads','2','-crf','31','-preset','veryfast','-pix_fmt','yuv420p',str(dest)])
try:
 with (d/(name+'.log')).open('w') as f:
  s.run(['godot','--path',str(p),'--rendering-method','gl_compatibility','--resolution',size,'--windowed','--audio-driver','Dummy','--fixed-fps','60','--disable-render-loop','--script',str(script)],env=env,stdout=f,stderr=f,timeout=300,check=True)
 assert enc.wait(timeout=8)==0
finally:
 if enc.poll() is None:enc.terminate()
row=json.loads(next(x[6:] for x in (d/(name+'.log')).read_text().splitlines() if x.startswith('CROWD ')))
s.run(['ffmpeg','-v','error','-i',str(dest),'-f','null','-'],check=True)
row['sha256']=hashlib.sha256(dest.read_bytes()).hexdigest();row['dimensions']=size
(d/(name+'.json')).write_text(json.dumps(row))
print(name, row['frames'], row['viewport'],[e['event'] for e in row['events']],flush=True)
