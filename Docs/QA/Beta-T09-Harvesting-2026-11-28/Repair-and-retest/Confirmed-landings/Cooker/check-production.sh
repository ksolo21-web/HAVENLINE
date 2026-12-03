set -eu
stage=/dev/shm/t09-c4-compass/game
out="${T09_PRODUCTION_OUTPUT:-/dev/shm/t09-c4-compass/production}"
mkdir -p "$out/data" "$out/config" "$out/cache" "$out/home" "$out/pictures" "$out/data/Havenline-Level-1-Settlement-Trial"
shader="$out/data/Havenline-Level-1-Settlement-Trial/shader_cache"
mkdir -p "$shader"
export XDG_DATA_HOME="$out/data" XDG_CONFIG_HOME="$out/config" XDG_CACHE_HOME="$out/cache" HOME="$out/home"
export DISPLAY=:111 XAUTHORITY=/tmp/hvn95-release/review-auth LP_NUM_THREADS=1 LIBGL_ALWAYS_SOFTWARE=1 MESA_SHADER_CACHE_DISABLE=true
LAYOUT_PICTURES="$out/pictures" godot --windowed --disable-render-loop --resolution 1280x720 --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 --path "$stage" --script /dev/shm/t09-c4-compass/production-probe.gd > "$out/live.log" 2>&1
godot --headless --fixed-fps 60 --audio-driver Dummy --path "$stage" --script res://tests/qa_camp_layout.gd -- --layout-cold >"$out/cold.log" 2>&1
python - <<'PY'
from pathlib import Path
import json
import os
p=Path(os.environ.get('T09_PRODUCTION_OUTPUT','/dev/shm/t09-c4-compass/production'))
rows={}
for n in ('live','cold'):
 log=(p/(n+'.log')).read_text().splitlines()
 rows[n]=json.loads(next(l for l in log if l.startswith('CAMP_LAYOUT ')).split(' ',1)[1])
 assert all(rows[n]['checks'].values()),rows[n]
 print(n,len(rows[n]['checks']))
(p/'Checks.json').write_text(json.dumps(rows,indent=2)+'\n')
PY
