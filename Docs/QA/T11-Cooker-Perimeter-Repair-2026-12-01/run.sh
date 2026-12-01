#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
game=$(realpath "${1:?pass imported native project}")
p=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
trap 'rm -rf "$p"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' >"$p/L1-DISPOSABLE"
export XDG_CACHE_HOME="$p/cache" XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config"
run() {
 timeout 110 godot --headless --fixed-fps 60 --audio-driver Dummy --path "$game" --script "$d/probe.gd" -- "--l1-disposable-profile=$p" "$@"
}
run --t11-place-write "${@:2}"
run --t11-place-read "${@:2}"
if [[ "${2:-}" == --loaded ]]; then
 run --t11-place-write --retry
 run --t11-place-read --final
fi
