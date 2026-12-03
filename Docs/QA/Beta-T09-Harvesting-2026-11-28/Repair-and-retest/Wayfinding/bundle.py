"""Collect the small gate and HUD proofs, preserving native images without resampling."""
import gzip,hashlib,json,shutil,sys
from pathlib import Path
root=Path(__file__).parent
destination=Path(sys.argv[1]);destination.mkdir(parents=True,exist_ok=True)
summaries={}
for case in sys.argv[2:]:
 p=root/'proofs'/case
 dst=destination/case;dst.mkdir(exist_ok=True)
 for f in list(p.glob('*.jpg'))+list(p.glob('pictures/*.jpg')):
  shutil.copyfile(f,dst/f.name)
 for n in ['Visual-checks.json','Route-checks.json','Recorded-controller.gd','Source-before.json','Source-after.json','Verified-project.json']:
  if (p/n).exists():shutil.copyfile(p/n,dst/n)
 if (p/'Visual-checks.json').is_file():summaries[case]=json.loads((p/'Visual-checks.json').read_text())
 if (p/'QA.log').exists():
  for prefix,name in [('CAMP_ARRIVAL ','Gate-checks.json'),('CAMP_THRESHOLDS ','Gate-transitions.json')]:
   rows=[line.removeprefix(prefix) for line in (p/'QA.log').read_text().splitlines() if line.startswith(prefix)]
   if rows:(dst/name).write_text(json.dumps(json.loads(rows[-1]),indent=2)+'\n')
 if (p/'Route.json').exists():
  with gzip.open(dst/'Route.json.gz','wb',compresslevel=6) as gz:gz.write((p/'Route.json').read_bytes())
shutil.copyfile(root/'Source.sha256',destination/'Source.sha256')
for f in ('Review-plan.md','sparse.sh','gate-photos.sh','arrival-test.sh','summarize.py','bundle.py'):shutil.copyfile(root/f,destination/f)
(destination/'Readback-index.json').write_text(json.dumps(summaries,indent=2)+'\n')
