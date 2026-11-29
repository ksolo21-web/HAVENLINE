#!/usr/bin/env bash
# Run from a desktop graphical Godot session in an isolated QA checkout.
# Arguments: HavenlineLevel1 path, synthetic paid fixture, starter GLB, new evidence directory.
set -euo pipefail
[ "$#" -eq 4 ] || { echo 'Usage: run-paid-inner-shelter-raster.sh PROJECT SYNTHETIC_FIXTURE STARTER_GLB NEW_OUTPUT_DIR' >&2; exit 2; }
project=$(realpath -e -- "$1")
fixture=$(realpath -e -- "$2")
asset=$(realpath -e -- "$3")
expected=dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e
actual=$(sha256sum -- "$fixture"); actual=${actual%% *}
[ "$actual" = "$expected" ] || { echo 'Refusing a save other than the exact generated QA fixture.' >&2; exit 2; }
mkdir -- "$4"
out=$(realpath -e -- "$4")
status=0
for stage in starter-preview starter-pending starter-complete; do
    stage_out="$out/$stage"
    mkdir -- "$stage_out"
    profile=$(mktemp -d /tmp/havenline-l1-v3-paid-render-XXXXXXXX)
    printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
    cp -- "$fixture" "$profile/field-inventory-v1.json"
    rc=0
    XDG_CONFIG_HOME="$profile/xdg/config" XDG_DATA_HOME="$profile/xdg/data" \
        XDG_CACHE_HOME="$profile/xdg/cache" LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=1 \
        timeout 150 "${GODOT_BIN:-godot4}" --resolution 2184x1968 --audio-driver Dummy \
        --disable-render-loop --fixed-fps 60 --path "$project" \
        --script res://tests/qa_t11_paid_compact_visual.gd -- \
        "--l1-disposable-profile=$profile" "--t11-shelter-asset=$asset" --t11-cold-paid \
        --t11-cues-inner --t11-cues-large-ui --t11-cues-reduced-muted \
        --t11-capture-presentation --t11-software-low-shadow --t11-independent-3d \
        "--t11-stage=$stage" > "$stage_out/render.log" 2>&1 || rc=$?
    find "$profile" -maxdepth 1 -type f -name '*.png' -exec cp -t "$stage_out" -- {} +
    printf '%s\n' "$rc" > "$stage_out/render.exit"
    if [ "$rc" -ne 0 ]; then status=1; fi
done
exit "$status"
