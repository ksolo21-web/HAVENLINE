#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
game=$(realpath "$1")
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
trap 'rm -rf -- "$p"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
mkdir -p "$p"/{cache,config,data}
export XDG_CACHE_HOME="$p/cache" XDG_CONFIG_HOME="$p/config" XDG_DATA_HOME="$p/data"
for phase in write read; do
  godot --headless --fixed-fps 60 --path "$game" --script "$d/probe.gd" -- "--t11-place-$phase" "--l1-disposable-profile=$p" 2>&1 | tee "$d/$phase.log"
  if grep -Eq 'ERROR:|WARNING:' "$d/$phase.log"; then exit 1; fi
done
