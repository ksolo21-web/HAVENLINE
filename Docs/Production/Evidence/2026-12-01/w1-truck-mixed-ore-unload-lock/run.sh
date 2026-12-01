#!/bin/bash
set -eu
d=$(cd "$(dirname "$0")" && pwd)
g=${1:?Supply the imported HavenlineLevel1 directory}
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
trap 'rm -rf "$p"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
export XDG_DATA_HOME="$d/data" XDG_CACHE_HOME="$d/cache" XDG_CONFIG_HOME="$d/config"
for phase in write retry final; do
 timeout 65 godot --headless --path "$g" --audio-driver Dummy --fixed-fps 60 --script "$d/probe.gd" -- "--$phase" --l1-disposable-profile="$p" >"$d/$phase.log" 2>&1 || { cat "$d/$phase.log"; exit 1; }
done
