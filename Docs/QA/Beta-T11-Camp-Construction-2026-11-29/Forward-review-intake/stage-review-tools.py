#!/usr/bin/env python3
"""Stage an immutable policy for isolated review/verification; never mutate a candidate."""
import argparse
import ast
import concurrent.futures as cf
import hashlib
import json
import pathlib
import subprocess
import urllib.request

MAIN = "a4e643aeb563b6f9cfda8b840c0651d13326eec8"
TOOLS = "tools/havenline/production/"
D = "Docs/Production/"
GITHUB = "https://raw.githubusercontent.com/ksolo21-web/HAVENLINE/"
FILES = ("REFERENCE_ACCEPTANCE_POLICY.json", "DEPENDENCY_GRAPH.json",
         "CRITIC_MATRIX.json", "CRITIC_EXECUTION.json", "APPROVAL_INVALIDATIONS.json", "T09/CriticRaw/C2.json", "T10/POST_T09_ADAPTER_CONTRACT.json",
         "ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.json")
CORE = {"validate_migration", "reference_acceptance", "critic_harness", "closure_validator"}
TEST = TOOLS + "tests/test_reference_acceptance.py"

def run(*args):
    return subprocess.check_output(args, text=True).strip()

def blob_id(data):
    return hashlib.sha1(("blob %d\0" % len(data)).encode() + data).hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("git_dir", help="Git repository that has the pinned commit and trees")
    p.add_argument("empty_stage", type=pathlib.Path, help="new disposable directory, must not exist")
    a = p.parse_args()
    a.empty_stage.mkdir(exist_ok=False)
    inventory = {}
    for row in run("git","-C",a.git_dir,"ls-tree","-r",MAIN,"--",TOOLS,D).splitlines():
        meta, path = row.split("\t",1)
        parts=meta.split()
        if parts[1]=="blob":
            inventory[path]=parts[2]
    modules = {pathlib.PurePosixPath(x).stem:x for x in inventory
               if x.startswith(TOOLS) and "/" not in x.removeprefix(TOOLS) and x.endswith(".py")}
    known = {}
    def fetch(path):
        with urllib.request.urlopen(GITHUB+MAIN+"/"+path, timeout=20) as r:
            data=r.read()
        if blob_id(data)!=inventory[path]:
            raise ValueError("Git blob mismatch: "+path)
        dst=a.empty_stage/path
        dst.parent.mkdir(parents=True, exist_ok=True)
        dst.write_bytes(data)
        return path, data
    pending = {D+x for x in FILES} | {TEST} | {modules[m] for m in CORE}
    with cf.ThreadPoolExecutor(max_workers=8) as pool:
        while pending:
            results = list(pool.map(fetch, sorted(pending)))
            known.update(results)
            pending=set()
            for path, data in results:
                if not path.endswith(".py"):
                    continue
                for node in ast.walk(ast.parse(data,filename=path)):
                    names = [n.name for n in node.names] if isinstance(node,ast.Import) else (
                        [node.module] if isinstance(node,ast.ImportFrom) and node.module else [])
                    pending.update(modules[x] for x in names if x in modules and modules[x] not in known)
    print(json.dumps({"policy_source_commit":MAIN,"blobs":{k:inventory[k] for k in sorted(known)},
                      "policy_sha256":hashlib.sha256(known[D+FILES[0]]).hexdigest()},indent=2))

if __name__ == "__main__":
    main()
