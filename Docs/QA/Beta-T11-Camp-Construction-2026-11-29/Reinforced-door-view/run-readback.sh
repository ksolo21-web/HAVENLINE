#!/bin/bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
fixture="${T11_PAID_FIXTURE:-$d/../t11-render-evidence/cold-render/paid-fixture.json}"
starter="${T11_STARTER_ASSET:-$d/../t11-render-evidence/project/tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb}"
reinforced="${T11_REINFORCED_ASSET:-$d/../t11-reinforced-blender-candidate/seated/Havenline-T11-Reinforced-Shelter-Review.glb}"
base="${T11_REINFORCED_PROJECT:-$d/project}"
expected=dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e
[[ "$(sha256sum "$fixture" | cut -d ' ' -f1)" == "$expected" ]] || { echo 'Exact isolated fixture required.' >&2; exit 2; }
if [[ $# == 0 ]]; then set -- headless; fi
for mode in "$@"; do
    profile=$(mktemp -d /tmp/havenline-l1-v3-reinforced-readback-XXXXXXXX)
    trap 'rm -rf -- "$profile"' EXIT
    printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
    cp -- "$fixture" "$profile/field-inventory-v1.json"
    export XDG_CONFIG_HOME="$profile/xdg/config" XDG_DATA_HOME="$profile/xdg/data" XDG_CACHE_HOME="$profile/xdg/cache"
    export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=1
    mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"
    resolution=2184x1968
    start=()
    user=()
    case "$mode" in
        headless) start=(--headless);;
        1.0|2.0) start=(--disable-render-loop); user=("--t11-rf-zoom=$mode");;
        half-1.0|half-2.0) resolution=1092x984; start=(--disable-render-loop); user=("--t11-rf-zoom=${mode#half-}" --t11-rf-low-raster);;
        *) exit 2;;
    esac
    rc=0
    timeout 150 godot4 "${start[@]}" --audio-driver Dummy --fixed-fps 60 --resolution "$resolution" --path "$base" --script res://tests/qa_t11_reinforced_door_view.gd -- "--l1-disposable-profile=$profile" "--t11-starter=$starter" "--t11-rf=$reinforced" "${user[@]}" > "$d/$mode.log" 2>&1 || rc=$?
    printf '%s\n' "$rc" > "$d/$mode.exit"
    [[ "$(sha256sum "$profile/field-inventory-v1.json" | cut -d ' ' -f1)" == "$expected" ]]
    find "$profile" -maxdepth 1 -name '*-zoom-*.jpg' -type f -exec cp --no-clobber -t "$d" -- {} +
    [[ "$rc" == 0 ]] || exit "$rc"
    rm -rf -- "$profile"
    trap - EXIT
done
