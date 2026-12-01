#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
game=$(realpath "${1:?pass imported native project}")
for first in player worker; do
 for outcome in clean fault; do
  (
   p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
   trap 'rm -rf "$p"' EXIT
   printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
   export XDG_CACHE_HOME="$p/cache" XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config"
   extra=()
   [ "$first" = worker ] && extra+=(--worker-first)
   [ "$outcome" = fault ] && extra+=(--fault)
   echo "CASE $first first / $outcome"
   for mode in write read; do
    timeout 110 godot --headless --fixed-fps 60 --audio-driver Dummy --path "$game" --script "$d/probe.gd" -- "--l1-disposable-profile=$p" "--t11-place-$mode" "${extra[@]}"
   done
  )
 done
done
