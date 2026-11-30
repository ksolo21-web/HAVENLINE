#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
p=$(mktemp -d /tmp/havenline-l1-v3-t12-fresh-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
mkdir -p "$p"/{data,config,cache}
export XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config" XDG_CACHE_HOME="$p/cache" LP_NUM_THREADS=1 OMP_NUM_THREADS=1
cmd=(godot --headless --audio-driver Dummy --fixed-fps 60 --path candidate --script "$PWD/fresh_hearth.gd" -- "--l1-disposable-profile=$p")
"${cmd[@]}" > fresh-retry.log 2>&1
"${cmd[@]}" --reload-only > fresh-reopen.log 2>&1
