from pathlib import Path
import hashlib,json,sys
from PIL import Image,ImageStat
d=Path(__file__).resolve().parent
p=Path(sys.argv[1]) if len(sys.argv)>1 else d/'x11'
def sha(n): return hashlib.sha256(n.read_bytes()).hexdigest()
def log(k):
    return json.loads(next(line[len(k):] for line in (p/'godot.log').read_text().splitlines() if line.startswith(k)))
low='-low' in p.name
raster=(364,328) if low else (728,656)
source='qa_t11_reinforced_playback_low.gd' if low else 'qa_t11_reinforced_playback.gd'
timeline=log('T11_COMPONENT_PLAYBACK ')
layout=log('T11_REINFORCED_GAME_READBACK ')
final=log('T11_COMPONENT_FINAL ')
rows=timeline['samples']
assert timeline['frames_captured']==len(rows)==26 and all(layout['checks'].values())
assert final['materials_restored'] and final['stable_anchor'] and final['stable_camera']
for row in rows:
    n=p/row['file']
    with Image.open(n) as im:
        im.load()
        assert im.size==raster and min(ImageStat.Stat(im).stddev)>10
    row['sha256']=sha(n)
keys=[rows[0],rows[2],rows[11],rows[-2]]
assert len({row['sha256'] for row in keys})==4
video=p/'T11-reinforced-construction-native-preview.mp4'
codec=json.loads((p/'codec.json').read_text())
assert len(codec['streams'])==1 and codec['streams'][0]['codec_type']=='video' and codec['streams'][0]['nb_read_frames']=='26'
report={"clip_sha":sha(video),"source_sha":sha(d/'project/tests'/source),"checks":layout['checks'],"final":final,"timing":timeline,"codec":codec,"scope":"Actual uninterrupted isolated Godot process; 15 fps fixed-step software readback. Silent; no synchronized mixer or device performance, no live purchase, no art approval. Stage changes replace whole components; no interpolation or object-assembly animation."}
(p/'T11-native-playback-receipt.json').write_text(json.dumps(report,indent=2)+'\n')
print(f"{len(layout['checks'])} checks passed; 26 decoded frames; {video}")
