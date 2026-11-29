import hashlib,json,math,os,platform,random,shutil,signal,statistics,struct,subprocess,sys,tempfile,time
from pathlib import Path
D=Path(__file__).resolve().parent
ASSETS={
 "starter": ("t11-render-evidence/project/tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb","78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151"),
 "final":("t11-reinforced-blender-candidate/seated/Havenline-T11-Reinforced-Shelter-Review.glb","3321c9829bd4b4acf1425b36abdc3415295136c6a497c3bcb0a4125ff44620d8"),
 "phase":("t11-reinforced-reveal-components/material/T11-reinforcement-construction-stages.glb","0e899988cbbd58f733f036b40c88a54590eb9f0cc4ac67633a3df198e9b1bb1f")}
MODES=("idle","starter","final","phase","overlap","retire")
OUT=D/(sys.argv[1] if len(sys.argv)>1 else "run")
N=int(sys.argv[2]) if len(sys.argv)>2 else 7
assert 1<=N<=20
OUT.mkdir()
paths={role:(D.parent/val[0]) for role,val in ASSETS.items()}
provenance={}
for role,p in paths.items():
 data=p.read_bytes(); sha=hashlib.sha256(data).hexdigest(); assert sha==ASSETS[role][1]
 json_n,kind=struct.unpack_from("<I4s",data,12); assert data[:4]==b'glTF' and kind==b'JSON'
 g=json.loads(data[20:20+json_n]); tris=sum(g["accessors"][x["indices"]]["count"]//3 if "indices" in x else g["accessors"][x["attributes"]["POSITION"]]["count"]//3 for m in g["meshes"] for x in m["primitives"] if x.get("mode",4)==4)
 provenance[role]={"file":p.name,"sha256":sha,"bytes":len(data),"triangles":tris,"images":len(g.get("images",[])),"mesh_primitives":sum(len(m["primitives"]) for m in g["meshes"])}
del data
def sample(round_n,mode):
 t0=time.monotonic()
 file=OUT/f'{round_n:02d}-{mode}.log'
 with tempfile.TemporaryDirectory(prefix="t11-safe-mem-audit-") as td,file.open("wb") as log:
  td=Path(td); marker=td/"T11-AUDIT"
  marker.write_text("HAVENLINE-T11-ASSET-AUDIT-ONLY\n")
  shutil.copytree(D/"probe",td/"probe",ignore=shutil.ignore_patterns(".godot"))
  env=os.environ|dict(XDG_CONFIG_HOME=str(td/"config"),XDG_CACHE_HOME=str(td/"cache"),XDG_DATA_HOME=str(td/"data"),LP_NUM_THREADS="1")
  cmd=["godot4","--headless","--audio-driver","Dummy","--disable-render-loop","--fixed-fps","60","--path",str(td/"probe"),"--script","res://audit.gd","--",str(marker),mode,*(str(p) for p in paths.values())]
  proc=subprocess.Popen(cmd,env=env,stdout=log,stderr=subprocess.STDOUT,start_new_session=True)
  while True:
   pid,status,ru=os.wait4(proc.pid,os.WNOHANG)
   if pid:break
   if time.monotonic()-t0>=28:os.killpg(proc.pid,signal.SIGKILL)
   time.sleep(.01)
  proc.returncode=os.waitstatus_to_exitcode(status)
 if proc.returncode:raise RuntimeError((mode,proc.returncode,file))
 body=file.read_text()
 if any(w in body for w in ("SCRIPT ERROR","ERROR:")):raise RuntimeError(file)
 row=json.loads(next(s[14:] for s in body.splitlines() if s.startswith("T11_RESIDENCY ")))
 row.update({"round":round_n,"peak_rss_kib":ru.ru_maxrss,"wall_process_ms":(time.monotonic()-t0)*1000,"user_cpu_seconds":ru.ru_utime,"sys_cpu_seconds":ru.ru_stime,"raw_log":file.name})
 assert row["mode"]==mode and all(s["rss_kib"]>0 for s in row["snapshots"])
 for role,g in row["geometry"].items():
  assert g["triangles"]==provenance[role]["triangles"] and g["surfaces"]==provenance[role]["mesh_primitives"], (role,g,provenance[role])
 print(round_n,mode,row["peak_rss_kib"],flush=True)
 return row
rng=random.Random(1103); rows=[]
for round_n in range(N):
 order=list(MODES);rng.shuffle(order)
 for mode in order:rows.append(sample(round_n,mode))
def stats(arr):
 s=sorted(arr)
 return {"n":len(s),"p50":statistics.median(s),"p95_nearest_rank":s[math.ceil(len(s)*.95)-1],"min":s[0],"max":s[-1]}
summary={}
for mode in MODES:
 records=[r for r in rows if r['mode']==mode]
 summary[mode]={"peak_rss_kib":stats([r['peak_rss_kib'] for r in records]),"retained_delta_kib":{},"imports_ms":{}}
 for p in records[0]['snapshots']:
  key=p['point']; live=p['live_assets']
  summary[mode]["retained_delta_kib"][key]=stats([next(s['rss_kib'] for s in r['snapshots'] if s['point']==key)-r['snapshots'][0]['rss_kib'] for r in records])|{"live_bytes":sum(provenance[k]["bytes"] for k in live),"live_triangles":sum(provenance[k]["triangles"] for k in live),"live_assets":live}
 for o in records[0]['imports']:
  role=o['role']; summary[mode]["imports_ms"][role]={k:stats([next(i[k] for i in r['imports'] if i['role']==role) for r in records]) for k in ('parse_ms','generate_ms','attach_ms','total_ms')}
report={"scope":"fresh-process cold Godot GLTFDocument; OS cache not dropped, no booted game, E/S or render/GPU/device metric","platform":platform.platform(),"godot":subprocess.check_output(["godot4","--version"],text=True,stderr=subprocess.DEVNULL).strip(),"raw":rows,"summary":summary,"assets":provenance,"probe_sha":hashlib.sha256((D/"probe/audit.gd").read_bytes()).hexdigest()}
(OUT/'T11-shelter-residency-audit.json').write_text(json.dumps(report,indent=2)+'\n')
