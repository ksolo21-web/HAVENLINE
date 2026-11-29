from pathlib import Path
import json,subprocess as sp,sys,hashlib
project=Path(sys.argv[1]);outfile=Path(sys.argv[2]);sha=sys.argv[3];repo='repos/ksolo21-web/HAVENLINE/'
git=lambda ref:json.loads(sp.check_output(['gh','api',repo+ref]))
tip=git('git/commits/'+sha)
tree=next(row['sha'] for row in git('git/trees/'+tip['tree']['sha'])['tree'] if row['path']=='HavenlineLevel1')
listing=git('git/trees/'+tree+'?recursive=1');assert not listing['truncated']
wanted={r['path']:r['sha'] for r in listing['tree'] if r['type']=='blob'}
missing=[];mismatches=[]
for rel,expected in wanted.items():
 f=project/rel
 if not f.is_file():missing.append(rel); continue
 h=hashlib.sha1(f'blob {f.stat().st_size}\0'.encode())
 with f.open('rb') as file:
  while chunk:=file.read(524288):h.update(chunk)
 if h.hexdigest()!=expected:mismatches.append(rel)
out={'scene':'res://field_opening.tscn','commit':sha,'project_tree':tree,'all_tracked_blobs':len(wanted),'verified':len(wanted)-len(missing)-len(mismatches),'missing':missing,'mismatches':mismatches,'project':str(project)}
outfile.write_text(json.dumps(out,indent=2)+'\n')
print(out)
assert not missing and not mismatches
