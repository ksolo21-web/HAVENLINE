#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
game=$(realpath "$1")
for case in 64 128 muted; do
  (
    p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
    trap 'rm -rf -- "$p"' EXIT
    printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
    mkdir -p "$p"/{cache,config,data}
    export XDG_CACHE_HOME="$p/cache" XDG_CONFIG_HOME="$p/config" XDG_DATA_HOME="$p/data"
    args=()
    if [ "$case" != 64 ]; then args+=(--grouped); fi
    if [ "$case" = muted ]; then args+=(--muted-cues); fi
    godot --headless --fixed-fps 60 --audio-driver Dummy --path "$game" --script "$d/probe.gd" -- --t11-place-write "--l1-disposable-profile=$p" "${args[@]}" 2>&1 | tee "$d/$case.log"
    if grep -Eq 'ERROR:|WARNING:' "$d/$case.log"; then exit 1; fi
  )
done
