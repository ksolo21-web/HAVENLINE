#!/usr/bin/env bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
project="${T12_LEVEL1_PROJECT:?}"
seed="${T12_EARNED_PROFILE:?}"
[[ "$(cat "$seed/L1-DISPOSABLE")" == "HAVENLINE-ALFRED-V3-DISPOSABLE" ]]
p=$(mktemp -d /tmp/havenline-l1-v3-t12-legacy-supply-XXXXXXXX)
cp -- "$seed/L1-DISPOSABLE" "$seed/field-inventory-v1.json" "$p/"
export XDG_CONFIG_HOME="$p/config" XDG_DATA_HOME="$p/data" XDG_CACHE_HOME="$p/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"
run() { timeout 100 godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "$project" --script "$d/legacy_supply.gd" -- "--l1-disposable-profile=$p" "$@"; }
printf 'Seed SHA: '
sha256sum "$p/field-inventory-v1.json" | cut -d' ' -f1
if [[ "$*" == "--owned-control" ]]; then run --owned-control; exit; fi
run
run --reopen
