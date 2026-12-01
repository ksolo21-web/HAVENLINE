#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
game=$(realpath "${1:?pass imported native project}")
tmp=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
ok=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
trap 'rm -rf "$tmp" "$ok"' EXIT
export XDG_CACHE_HOME="$tmp/cache" XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config"
for p in "$tmp" "$ok"; do printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"; done
run() {
  local p="$1"; shift
  timeout 110 godot --headless --fixed-fps 60 --audio-driver Dummy --path "$game" --script "$d/probe.gd" -- "--l1-disposable-profile=$p" "$@"
}
run "$tmp" --t11-place-write --seed
run "$tmp" --t11-place-write --defeat
run "$tmp" --t11-place-write --replace
run "$tmp" --t11-place-write --bank
run "$tmp" --t11-place-read --banked
