import sys,json,hashlib,subprocess as sp,os,time
from pathlib import Path
r=Path(__file__).resolve().parent
p=Path(sys.argv[2]).resolve() if len(sys.argv)>2 else Path('/dev/shm/t09-fuel-audio/game')
sha=sys.argv[1]
repo='repos/ksolo21-web/HAVENLINE/'
def gh(path):
 return json.loads(sp.check_output(['gh','api',repo+path]))
tree=next(i['sha'] for i in gh('git/trees/'+gh('git/commits/'+sha)['tree']['sha'])['tree'] if i['path']=='HavenlineLevel1')
entries=gh('git/trees/'+tree+'?recursive=1')['tree']
def survey():
 found=0
 missing=[]
 for i in entries:
  f=p/i['path']
  if i['type']!='blob':continue
  if not f.is_file():
   missing.append(i['path']);continue
  raw=f.read_bytes()
  assert hashlib.sha1(f'blob {len(raw)}\0'.encode()+raw).hexdigest()==i['sha'],i['path']
  found+=1
 return {'repo':'ksolo21-web/HAVENLINE','scene':'res://field_opening.tscn','runtime':sha,'tree':tree,'matched_present_files':found,'absent_from_reduced_checkout':missing}
dest=r/sha[:8]
dest.mkdir(exist_ok=True)
identity=survey()
(dest/'source.json').write_text(json.dumps(identity,indent=2)+'\n')
env=os.environ.copy()
env.update(DISPLAY=':111',XAUTHORITY='/tmp/hvn95-release/review-auth',HAVENLINE_SHADER_CACHE='/tmp/havenline-t01-closure/shader-cache',XDG_CACHE_HOME='/run/lock/havenline-beta-t08/engine-cache',LP_NUM_THREADS='2')
for case in ('fold','portrait','paid','landscape'):
 out=dest/case
 if case in ('fold','portrait'):
  print('awaiting graphics handoff:',case,flush=True)
  while not (dest/('permit-'+case)).exists(): time.sleep(2)
 sp.run([sys.executable,str(r/'launch.py'),str(p),str(out),'--scenario',case],env=env,check=True)
 assert survey()==identity,'source drift'
 print('verified',case,flush=True)
