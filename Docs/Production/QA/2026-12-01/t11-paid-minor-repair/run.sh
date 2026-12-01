#!/bin/bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
game=${1:?pass imported candidate HavenlineLevel1}
for mode in minor half; do
  p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
  trap 'rm -rf "$p"' EXIT
  printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
  mkdir -p "$p"/{cache,data,config}
  export XDG_CACHE_HOME="$p/cache" XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config"
  if [[ $mode == minor ]]; then
    godot --headless --audio-driver Dummy --path "$game" --script "${QUOTE_SCRIPT:-res://tests/qa_t11_basic_recovery_quote.gd}"
    args=(--minor-damage)
  else
    args=()
  fi
  for phase in write read; do
    godot --headless --fixed-fps 60 --audio-driver Dummy --path "$game" --script "$d/probe.gd" -- "--l1-disposable-profile=$p" "--t11-place-$phase" "${args[@]}"
  done
  rm -rf "$p"
  trap - EXIT
done
