#!/bin/bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
fixture="${T11_PAID_FIXTURE:-$d/../t11-render-evidence/cold-render/paid-fixture.json}"
expected=dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e
[[ "$(sha256sum "$fixture" | cut -d ' ' -f1)" == "$expected" ]] || { echo 'Exact synthetic fixture required.' >&2; exit 2; }
if [[ $# == 0 ]]; then set -- full baked baked-cue; fi
for mode in "$@"; do
  [[ "$mode" == full || "$mode" == baked || "$mode" == baked-cue ]] || exit 2
  profile=$(mktemp -d /tmp/havenline-l1-v3-baked-perf-XXXXXXXX)
  trap 'rm -rf -- "$profile"' EXIT
  printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
  cp -- "$fixture" "$profile/field-inventory-v1.json"
  export XDG_CONFIG_HOME="$profile/xdg/config" XDG_DATA_HOME="$profile/xdg/data" XDG_CACHE_HOME="$profile/xdg/cache"
  mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"
  opts=()
  case "$mode" in
    baked) opts=(--t11-baked-opt);;
    baked-cue) opts=(--t11-baked-opt --t11-baked-cue);;
  esac
  timeout 150 godot4 --headless --resolution 2184x1968 --audio-driver Dummy --fixed-fps 60 --path "${T11_PERF_PROJECT:-$d/project}" --script res://tests/qa_t11_baked_anchor_perf.gd -- "--l1-disposable-profile=$profile" "--t11-shelter-asset=${T11_PERF_PROJECT:-$d/project}/tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb" --t11-cold-paid --t11-cues-inner --t11-cues-large-ui --t11-cues-reduced-muted --t11-software-low-shadow "${opts[@]}" > "$d/$mode.log" 2>&1
  [[ "$(sha256sum "$profile/field-inventory-v1.json" | cut -d ' ' -f1)" == "$expected" ]]
  rm -rf -- "$profile"
  trap - EXIT
done
