from pathlib import Path
import json,subprocess as sp,os,sys,hashlib
d=Path(__file__).resolve().parent
f=d/sys.argv[1][:8];out=f/'static';out.mkdir(exist_ok=True)
p=Path(sys.argv[2]).resolve() if len(sys.argv)>2 else Path('/dev/shm/t09-fuel-audio/game')
tree=json.loads((f/'source.json').read_text())['tree']
manifest=json.loads(sp.check_output(['gh','api',f'repos/ksolo21-web/HAVENLINE/git/trees/{tree}?recursive=1']))['tree']
def bind():
 for e in manifest:
  file=p/e['path']
  if e['type']!='blob' or not file.is_file():continue
  raw=file.read_bytes()
  assert hashlib.sha1(f'blob {len(raw)}\0'.encode()+raw).hexdigest()==e['sha'],e['path']
bind()
profile=out/'private-profile';cache=profile/'Havenline-Level-1-Settlement-Trial/shader_cache';cache.parent.mkdir(exist_ok=True,parents=True)
if not cache.exists():cache.symlink_to('/tmp/havenline-t01-closure/shader-cache')
env=dict(os.environ,XDG_DATA_HOME=str(profile),XDG_CACHE_HOME='/run/lock/havenline-beta-t08/engine-cache',DISPLAY=':111',XAUTHORITY='/tmp/hvn95-release/review-auth',LP_NUM_THREADS='2',MESA_SHADER_CACHE_DISABLE='true',LIBGL_ALWAYS_SOFTWARE='1',R11_OUTPUT=str(out))
with (out/'Static-run.log').open('w') as log:
 sp.run(['godot','--path',str(p),'--rendering-method','gl_compatibility','--resolution','2400x1080','--windowed','--audio-driver','Dummy','--fixed-fps','60','--disable-render-loop','--script',str(d/'static.gd')],env=env,stdout=log,stderr=log,timeout=300,check=True)
bind()
a=json.loads((out/'Static-device-coverage.json').read_text());mat=json.loads((d/'Device-fixture.json').read_text());wanted=[(r['state']['id'],r['state']['logical_size']) for r in mat['states']]
observed=[(r['id'],r['declared_logical_size']) for r in a['rows']]
assert wanted==observed[:6] and observed[-1]==('phone_actual_16_9',[1920,1080])
fail=[]
for r in a['rows']:
 for key in ['pointer_released','immediate_ledger_unchanged','separate_reader_verified','saved_economy_matches']:
  if r[key]!=True:fail.append([r['id'],key])
 for phase,row in r['presentation'].items():
  pic=out/row['file']
  assert pic.is_file() and pic.stat().st_size>3500 and len(row['native_pixel_sha256'])==64
  assert row['native_frame']==str(tuple(r['declared_logical_size']))
  if row['outside_safe'] or row['tab'] or any(row['subject_occlusion'].values()):fail.append([r['id'],phase,row['outside_safe'],row['subject_occlusion']])
  if phase=='moving' and (row['touch_id']!=0 or row['player_physical_speed']<.1):fail.append([r['id'],'missing actual movement'])
  if phase=='paused' and row['touch_id']!=-1:fail.append([r['id'],'stale touch'])
 assert r['resumed_pointer']==0
print('Static cases',observed,'readability exceptions',fail)
(out/'Static-verification.json').write_text(json.dumps({'runtime':sys.argv[1],'official_cases':wanted,'checked':observed,'exceptions':fail,'static_source_matrix_sha256':hashlib.sha256((d/'Device-fixture.json').read_bytes()).hexdigest(),'originals':'Full-size native pixel readback hashed before downsampling to 900 pixel wide JPEGs for delivery.','hardware_scope':'X11 safe rectangle and native window geometries. Physical mobile OS not sampled.'},indent=2)+'\n')
