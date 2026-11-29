#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
p="$PWD/HavenlineLevel1"
tmp=$(mktemp -d /tmp/t09dock-xdg.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
for mode in red green; do
  cp "$([ "$mode" = red ] && echo dock-before.gd || echo dock-candidate.gd)" "$p/field_camp_dock.gd"
  cp "$([ "$mode" = red ] && echo opening-before.gd || echo opening-candidate.gd)" "$p/field_opening.gd"
  for cover in 1 0; do
    name="final-$mode-$([ "$cover" = 1 ] && echo cover || echo inner)"
    code=0
    T09_QA_COVER=$cover timeout 100 godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "$p" --script res://tests/qa_t09_second_pointer.gd > "$name.log" 2>&1 || code=$?
    printf '%s\n' "$code" > "$name.exit"
    echo "$name: $code"
  done
done
