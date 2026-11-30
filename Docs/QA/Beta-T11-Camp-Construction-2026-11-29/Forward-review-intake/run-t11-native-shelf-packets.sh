#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
project="${1:-candidate}"
p=$(mktemp -d /tmp/havenline-l1-v3-t11-shelf-packets-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
mkdir -p "$p"/{data,config,cache}
export XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config" XDG_CACHE_HOME="$p/cache" LP_NUM_THREADS=1 OMP_NUM_THREADS=1
cmd=(godot --headless --audio-driver Dummy --fixed-fps 60 --path "$project" --script "$PWD/t11_live_shelf_packet_probe.gd" -- "--l1-disposable-profile=$p")
"${cmd[@]}" > t11-live-shelf-packet.log 2>&1
"${cmd[@]}" --native-shelf-reopen > t11-live-shelf-packet-reopen.log 2>&1
