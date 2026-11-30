#!/usr/bin/env bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
base="${T12_LEVEL1_PROJECT:?isolated exact project required}"
fixture="${T12_PAID_FIXTURE:?disposable v14 fixture required}"
p=$(mktemp -d /tmp/havenline-l1-v3-t12-fuel-XXXXXXXX)
trap 'rm -rf -- "$p"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
cp -- "$fixture" "$p/field-inventory-v1.json"
export XDG_CONFIG_HOME="$p/config" XDG_DATA_HOME="$p/data" XDG_CACHE_HOME="$p/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"
run() { timeout 100 godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "$base" --script "$d/delivery.gd" -- "--l1-disposable-profile=$p" "$@"; }
run
run --retry
run --reopen
