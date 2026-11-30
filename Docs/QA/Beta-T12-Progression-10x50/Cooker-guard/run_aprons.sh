#!/usr/bin/env bash
set -u
cd "$(dirname "$0")"
project="${1:-project}"
out="${2:-apron-results}"
mkdir -p "$out"
for mode in output moved crossing manual; do
  p=$(mktemp -d /tmp/havenline-l1-v3-t12-apron-XXXXXXXX)
  printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
  mkdir -p "$p"/{data,config,cache}
  XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config" XDG_CACHE_HOME="$p/cache" LP_NUM_THREADS=1 OMP_NUM_THREADS=1 godot --headless --audio-driver Dummy --fixed-fps 60 --path "$project" --script "$PWD/cooker_aprons_probe.gd" -- "--l1-disposable-profile=$p" "--apron-case=$mode" > "$out/$mode.log" 2>&1
  printf '%s %d\n' "$mode" "$?"
done
