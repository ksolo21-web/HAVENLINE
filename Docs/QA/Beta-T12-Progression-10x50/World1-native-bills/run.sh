#!/usr/bin/env bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
project="${T12_LEVEL1_PROJECT:?}"
p=$(mktemp -d /tmp/havenline-t12-bill-audit-XXXXXXXX)
trap 'rm -rf -- "$p"' EXIT
export XDG_CONFIG_HOME="$p/config" XDG_DATA_HOME="$p/data" XDG_CACHE_HOME="$p/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"
godot4 --headless --path "$project" --script "$d/native_world1_bills.gd"
godot4 --headless --path "$project" --script res://tests/qa_truck_quotes.gd
