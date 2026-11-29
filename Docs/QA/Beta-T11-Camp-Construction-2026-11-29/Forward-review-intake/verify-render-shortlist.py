#!/usr/bin/env python3
"""Verify the selected T11 shortlist bytes, not reference conformance."""
import concurrent.futures as futures
import hashlib
import json
import pathlib
import re
import sys
import urllib.parse
import urllib.request

doc=json.loads(pathlib.Path(sys.argv[1]).read_text())
def verify(row):
    match=re.fullmatch(r"https://github\.com/ksolo21-web/HAVENLINE/blob/([0-9a-f]{40})/(.+)",row["url"])
    if not match or match[2]!=row["path"]:
        raise ValueError("unexpected reference source: "+row["image_id"])
    url="https://raw.githubusercontent.com/ksolo21-web/HAVENLINE/"+match[1]+"/"+urllib.parse.quote(row["path"])
    with urllib.request.urlopen(url,timeout=20) as conn:
        raw=conn.read(25*1024*1024+1)
    digest=hashlib.sha256(raw).hexdigest()
    blob=hashlib.sha1(("blob %d\0"%len(raw)).encode()+raw).hexdigest()
    if len(raw)>25*1024*1024 or not raw.startswith(b"\x89PNG\r\n\x1a\n") or digest!=row["sha256"] or blob!=row["git_blob_sha"]:
        raise ValueError("mismatch: "+row["image_id"])
    return {"ref":match[1],"path":row["path"],"bytes":len(raw),"git_blob":blob,"sha256":digest}
with futures.ThreadPoolExecutor(max_workers=6) as pool:
    verified=list(pool.map(verify,doc["selected_render_starting_points_not_complete"]))
print(json.dumps({"verified_files":len(verified),"reference_match_judged":False,
                  "complete_scope":False,"files":verified},indent=2))
