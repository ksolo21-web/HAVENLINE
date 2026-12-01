#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
game=$(realpath "$1")
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
trap 'rm -rf -- "$p"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
mkdir -p "$p"/{cache,config,data}
export XDG_CACHE_HOME="$p/cache" XDG_CONFIG_HOME="$p/config" XDG_DATA_HOME="$p/data"
godot --headless --audio-driver Dummy --fixed-fps 60 --frame-delay 17 --path "$game" --script "$d/probe.gd" -- --t11-place-write "--l1-disposable-profile=$p" 2>&1 | tee "$d/run.log"
if grep -Eq 'ERROR:|WARNING:' "$d/run.log"; then exit 1; fi
