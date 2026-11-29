import hashlib,json,os,random,shutil,statistics,subprocess,sys,time
from pathlib import Path
D=Path(__file__).resolve().parent
ANALYSIS=D/(sys.argv[2] if len(sys.argv)>2 else 'evidence')
P=ANALYSIS/'isolated'
SOURCE=[
 ("reinforced.glb",D.parent/"t11-reinforced-blender-candidate/seated/Havenline-T11-Reinforced-Shelter-Review.glb","3321c9829bd4b4acf1425b36abdc3415295136c6a497c3bcb0a4125ff44620d8"),
 ("phase.glb",D.parent/"t11-reinforced-reveal-components/material/T11-reinforcement-construction-stages.glb","0e899988cbbd58f733f036b40c88a54590eb9f0cc4ac67633a3df198e9b1bb1f")]
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
step=sys.argv[1]
env=dict(os.environ)|{f'XDG_{k}_HOME':str(ANALYSIS/"xdg"/k.lower()) for k in ('CONFIG','CACHE','DATA')}
def invoke(args, filename, timeout=50):
 t=time.monotonic()
 with (ANALYSIS/filename).open('x') as log:
  rv=subprocess.run(['godot4','--headless','--audio-driver','Dummy','--path',str(P)]+args,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=timeout)
 if rv.returncode: raise RuntimeError((filename,rv.returncode))
 return time.monotonic()-t

if step=='cook':
 ANALYSIS.mkdir()
 shutil.copytree(D/'importable',P)
 if os.getenv("PRESERVE_GEOMETRY")=="1":
  for p in (D/"import-recipe").glob("*.glb.import"):shutil.copyfile(p,P/p.name)
 for k,p,digest in SOURCE:
  assert sha(p)==digest
  shutil.copyfile(p,P/k)
  assert sha(P/k)==digest
 (P/'DISPOSABLE').write_text('HAVENLINE-T11-PREWARM-DISPOSABLE\n')
 invoked=invoke(['--editor','--import'],'cook.log',90)
 warnings=[line for line in (ANALYSIS/'cook.log').read_text().splitlines() if 'ERROR:' in line]
 cooked=[]
 for name,p,digest in SOURCE:
  remap=(P/(name+'.import')).read_text()
  selected=next(line[len('path="'):-1] for line in remap.splitlines() if line.startswith('path="'))
  res=P/selected.removeprefix('res://')
  cooked.append({'asset':name,'source_sha256':digest,'imported':selected,'packed_sha256':sha(res),'packed_bytes':res.stat().st_size,'remap_sha256':sha(P/(name+'.import'))})
 (ANALYSIS/'cook.json').write_text(json.dumps({'present_runs':cooked,'wall_seconds':invoked,'errors':warnings},indent=2)+'\n')
 print(json.dumps(cooked))
elif step=='parity':
 shutil.copyfile(D/'importable/check.gd',P/'check.gd')
 invoke(['--disable-render-loop','--script','res://check.gd','--',str(P/"DISPOSABLE"),'identity_parity'],'parity.log')
elif step in ('smoke','measure','logic'):
 rnd=random.Random(1111)
 modes=['cold','prewarm','pending','failed','cancel','identity'] if step=='smoke' else (['cold','prewarm','pending','failed','cancel'] if step=='logic' else ['cold','prewarm'])
 sets=[]
 n=7 if step=='measure' else 1
 for i in range(n):
  rnd.shuffle(modes)
  for mode in modes:
   f=f'{step}-{i:02d}-{mode}.log'
   invoke(['--disable-render-loop','--script','res://check.gd','--',str(P/"DISPOSABLE"),mode],f)
   wire=(ANALYSIS/f).read_text()
   assert "SCRIPT ERROR" not in wire, f
   values=[json.loads(line[11:]) for line in wire.splitlines() if line.startswith('T11_PREWARM ')]
   assert len(values)==1 and all(values[0]['checks'].values()), (f,values)
   sets.append(values[0]); print(step,i,mode,values[0]['info'].get('status_at_confirm'),flush=True)
 (ANALYSIS/(step+'.json')).write_text(json.dumps(sets,indent=2)+'\n')
 if step=='measure':
  slow=[x['info']['cold_confirm_to_mount_usec'] for x in sets if x['mode']=='cold']
  hot=[x['info']['post_confirm_to_resolution_usec']+x['info']['timers_usec']['confirm_usec'] for x in sets if x['mode']=='prewarm']
  print('Cold packed confirm to mount usec p50/max:',statistics.median(slow),max(slow))
  print('Prewarmed packed confirm to mount usec p50/max:',statistics.median(hot),max(hot))
