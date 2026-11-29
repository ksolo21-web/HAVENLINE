#!/usr/bin/env python3
"""Reconcile native source from the published flow sandbox onto a separately pinned Codex review base."""
import concurrent.futures as cf
import hashlib
import pathlib
import shutil
import subprocess
import urllib.parse
import urllib.request
import sys

BASE="8ceba5a4c0d20adc6ec5e837540eed439ca94551"
TARGET="ae0e4448426cdce04f08c7f90f8f4c0c0cd42c44"
PREFIX="HavenlineLevel1/"
repo,src,dst=sys.argv[1:]
def git(*args): return subprocess.check_output(["git","-C",repo,*args],text=True)
def ids(rev):
    store={}
    for entry in git("ls-tree","-rz",rev,"--",PREFIX).split("\0"):
        if not entry: continue
        head,path=entry.split("\t",1)
        store[path.removeprefix(PREFIX)]=head.split()[2]
    return store
old,new=ids(BASE),ids(TARGET)
skip={"field_inventory.gd"}  # the published private receipt support; underlying source must be unchanged.
assert all(old[p]==new[p] for p in skip)
src=pathlib.Path(src)
dst=pathlib.Path(dst)
if dst.exists(): raise FileExistsError(dst)
shutil.copytree(src,dst)
def is_qa(path):
    return path.startswith(("qa_t11","tests/qa_t11","tests/t11_","tests/fixtures/t11_shelter/"))
def oid(contents):
    return hashlib.sha1(("blob %s\0"%len(contents)).encode()+contents).hexdigest()
changed=[p for p in new if old.get(p)!=new[p] and not is_qa(p)]
removes=[p for p in old if p not in new and not is_qa(p)]
if removes: raise RuntimeError("unreviewed native deletions: "+repr(removes))
def apply(p):
    url="https://raw.githubusercontent.com/ksolo21-web/HAVENLINE/"+TARGET+"/"+PREFIX+urllib.parse.quote(p)
    with urllib.request.urlopen(url,timeout=30) as f: data=f.read(30_000_001)
    if len(data)>30_000_000 or oid(data)!=new[p]: raise RuntimeError(p)
    target=dst/p
    target.parent.mkdir(parents=True,exist_ok=True)
    target.write_bytes(data)
    return p
with cf.ThreadPoolExecutor(max_workers=8) as pool:
    files=list(pool.map(apply,changed))
for p,sha in new.items():
    if is_qa(p) or p in skip or not p.endswith((".gd",".tscn",".godot",".tres",".wav",".glb")): continue
    on_disk=dst/p
    if not on_disk.is_file() or oid(on_disk.read_bytes())!=sha:
        raise RuntimeError("other native byte mismatch: "+p)
print("verified and installed",len(files),"changed native paths; unchanged synthetic overlay: ",*skip)
