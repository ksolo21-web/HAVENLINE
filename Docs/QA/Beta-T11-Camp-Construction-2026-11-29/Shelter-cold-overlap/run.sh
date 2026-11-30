#!/usr/bin/env bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
base="${T11_LEVEL1_PROJECT:?exact Level 1 path required}"
seed="${T11_EARNED_PROFILE:?earned marked disposable profile required}"
[[ "$(cat "$seed/L1-DISPOSABLE")" == "HAVENLINE-ALFRED-V3-DISPOSABLE" ]]
p=$(mktemp -d /tmp/havenline-l1-v3-t11-shell-cold-XXXXXXXX)
cp -- "$seed/L1-DISPOSABLE" "$seed/field-inventory-v1.json" "$p/"
export XDG_CONFIG_HOME="$p/config" XDG_DATA_HOME="$p/data" XDG_CACHE_HOME="$p/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"
run() { timeout 80 godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "$base" --script "$d/shelter_cold_probe.gd" -- "--l1-disposable-profile=$p" "$@"; }
printf 'Seed SHA: '
sha256sum "$p/field-inventory-v1.json" | cut -d' ' -f1
run --enter
run
