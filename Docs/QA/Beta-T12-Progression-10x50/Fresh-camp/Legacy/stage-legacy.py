from pathlib import Path
import hashlib, json, subprocess, os
r="dcad2f2201af34af1fe64dd2f35160c601e1cb81"
prefix="HavenlineLevel1/"
source_url="https://github.com/ksolo21-web/HAVENLINE.git"
base=Path(__file__).resolve().parent
gitdir=(base/"legacy-history-cache.txt").read_text().strip()
dest=base/"exact-legacy-candidate"
def git(*args,input=None):
    return subprocess.check_output(["git","-C",gitdir,*args],input=input)
def blob(data):
    return hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()
records={}
old_to_read={}
for row in git("ls-tree","-rz",r,"--",prefix).decode().split("\0"):
    if not row:
        continue
    props,name=row.split("\t")
    mode,kind,sha=props.split()
    assert mode in ("100644","100755") and kind=="blob"
    name=name.removeprefix(prefix)
    records[name]=(mode,sha)
    src=base/"candidate"/name
    if not src.is_file() or blob(src.read_bytes())!=sha:
        old_to_read[name]=sha
hashes=list(dict.fromkeys(old_to_read.values()))
print(f"{len(records)} files; {len(hashes)} missing from cached current source.",flush=True)
for i in range(0,len(hashes),100):
    git("-c","fetch.negotiationAlgorithm=noop","fetch","--no-tags","--no-write-fetch-head","--filter=blob:none",source_url,"--stdin",input=("\n".join(hashes[i:i+100])+"\n").encode())
verified={}
for name,(mode,sha) in records.items():
    b=git("cat-file","blob",sha) if name in old_to_read else (base/"candidate"/name).read_bytes()
    assert blob(b)==sha,name
    p=dest/name
    p.parent.mkdir(exist_ok=True,parents=True)
    p.write_bytes(b)
    if mode=="100755": os.chmod(p,0o755)
    verified[name]=hashlib.sha256(b).hexdigest()
out={"revision":r,"project_tree":git("rev-parse",r+":HavenlineLevel1").decode().strip(),"files":verified}
(base/"exact-legacy-manifest.json").write_text(json.dumps(out,indent=2)+"\n")
print("verified",len(verified),out["project_tree"],flush=True)
