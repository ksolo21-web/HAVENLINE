#!/usr/bin/env bash
set -euo pipefail
game=$(realpath "${1:?pass the imported PR 117 HavenlineLevel1 directory}")
src=$(cd "$(dirname "$0")" && pwd)
printf '%s  %s\n' eff9eacab3f58603cfe66d69d1b372f18223e4b5fbeeea608334ca8cfb59e44c "$game/field_raid_director.gd" | sha256sum -c --status
work=$(mktemp -d /tmp/w1-gap-replay.XXXXXX)
profiles=()
trap 'rm -rf "$work" "${profiles[@]}"' EXIT
for variant in constants_only compat_fixture; do
  cp -as "$game" "$work/$variant"
  rm "$work/$variant/field_raid_director.gd"
  sed -e 's/REPEAT_MIN_WAIT := 2400\./REPEAT_MIN_WAIT := 2100./' -e 's/REPEAT_MAX_WAIT := 3300\./REPEAT_MAX_WAIT := 3000./' "$game/field_raid_director.gd" >"$work/$variant/field_raid_director.gd"
done
sed -i 's/data.seconds_left > REPEAT_MAX_WAIT/data.seconds_left > maxf(REPEAT_MAX_WAIT, 3300.)/' "$work/compat_fixture/field_raid_director.gd"
seed=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX); profiles+=("$seed")
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$seed/L1-DISPOSABLE"
run() {
  local g="$1" p="$2" key="$3"; shift 3
  mkdir -p "$p/cache" "$p/data" "$p/config"
  if ! XDG_CACHE_HOME="$p/cache" XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config" timeout 110 godot --headless --fixed-fps 60 --audio-driver Dummy --path "$g" --script "$src/probe.gd" -- "--l1-disposable-profile=$p" "$@" >"$work/$key.log" 2>&1; then
    tail -n 35 "$work/$key.log" >&2
    return 1
  fi
}
run "$game" "$seed" write --t11-place-write
for variant in legacy constants_only compat_fixture; do
  copy=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX); profiles+=("$copy")
  cp -a "$seed/." "$copy/"
  g="$work/$variant"; flag=()
  [[ "$variant" != legacy ]] || g="$game"
  [[ "$variant" != constants_only ]] || flag=(--constants-only)
  run "$g" "$copy" "$variant" --t11-place-read "${flag[@]}"
done
python3 - "$work" <<'PY'
from pathlib import Path
import json,sys
root=Path(sys.argv[1])
records={}
for k in ('write','legacy','constants_only','compat_fixture'):
    rows=[json.loads(s.split(' ',1)[1]) for s in (root/(k+'.log')).read_text().splitlines() if s.startswith('T11_BASIC_PLACEMENT ')]
    assert len(rows)==1 and rows[0]['checks'] and all(rows[0]['checks'].values()), k
    records[k]=rows[0]['checkpoint']
assert len({r['sha'] for r in records.values()})==1, 'save bytes diverged'
rejected=records['constants_only']
assert rejected['blocked'] and rejected['error']=='Saved world state could not be restored.'
for k in ('legacy','compat_fixture'):
    assert not records[k]['blocked'] and records[k]['remaining']==3175 and records[k]['gate']==25 and records[k]['wood']==4, k
print(json.dumps(records,indent=2))
print('RESULT: PASS')
PY
