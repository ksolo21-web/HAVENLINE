#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
baseline=$(realpath "$1")
candidate=$(realpath "$2")
outside_fixture=$(realpath "$3")
for label in fresh legacy; do
 (
  p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
  trap 'rm -rf "$p"' EXIT
  printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
  export XDG_CACHE_HOME="$p/cache" XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config"
  run() {
   local game=$1 script=$2; shift 2
   timeout 110 godot --headless --fixed-fps 60 --audio-driver Dummy --path "$game" --script "$script" -- "--l1-disposable-profile=$p" "$@"
  }
  echo "CASE $label"
  args=()
  if [[ "$label" == legacy ]]; then
   run "$baseline" "$outside_fixture" --t11-place-write
   args+=(--legacy)
  fi
  run "$candidate" "$d/probe.gd" --t11-place-write "${args[@]}"
  run "$candidate" "$d/probe.gd" --t11-place-read
 )
done
