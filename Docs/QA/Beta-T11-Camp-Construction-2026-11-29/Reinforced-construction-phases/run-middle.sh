#!/bin/bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
fixture="${T11_PAID_FIXTURE:-$d/../t11-render-evidence/cold-render/paid-fixture.json}"
starter="${T11_STARTER_ASSET:-$d/../t11-render-evidence/project/tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb}"
reinforced="${T11_REINFORCED_ASSET:-$d/../t11-reinforced-blender-candidate/seated/Havenline-T11-Reinforced-Shelter-Review.glb}"
base="${T11_COMPONENT_PROJECT:-$d/project}"
expect=dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e
[[ "$(sha256sum -- "$fixture" | cut -d ' ' -f1)" == "$expect" ]] || { echo 'Only pinned synthetic fixture allowed.' >&2; exit 2; }
kind="${1:-x11}"
out="$d/$kind${T11_REVEAL_OUT_SUFFIX:-}"
mkdir -- "$out"
profile=$(mktemp -d /tmp/havenline-l1-v3-reinforced-stages-XXXXXXXX)
trap 'rm -rf -- "$profile"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
cp -- "$fixture" "$profile/field-inventory-v1.json"
export XDG_CONFIG_HOME="$profile/xdg/config" XDG_DATA_HOME="$profile/xdg/data" XDG_CACHE_HOME="$profile/xdg/cache"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=1
rc=0; start=(); spec=()
case "$kind" in
 x11) start=(--disable-render-loop); spec=(--t11-rf-zoom=1.0 --t11-rf-low-raster --t11-stage-timber-capture);;
 headless) start=(--headless);;
 *) exit 2;;
esac
timeout 160 godot4 "${start[@]}" --fixed-fps 60 --audio-driver Dummy --resolution 1092x984 --path "$base" \
 --script res://tests/qa_t11_reinforced_components.gd -- "--l1-disposable-profile=$profile" "--t11-starter=$starter" "--t11-rf=$reinforced" "--t11-stage-asset=$d/material/T11-reinforcement-construction-stages.glb" "${spec[@]}" > "$out/godot.log" 2>&1 || rc=$?
echo "$rc" > "$out/godot.exit"
[[ "$(sha256sum -- "$profile/field-inventory-v1.json" | cut -d ' ' -f1)" == "$expect" ]]
find "$profile" -maxdepth 1 -name 'T11-reinforced-authored-timber-middle.jpg' -type f -exec cp --no-clobber -t "$out" -- {} +
exit "$rc"
