#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
p=$(mktemp -d /tmp/havenline-l1-v3-t12-trade-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
mkdir -p "$p"/{data,config,cache} trade-results
export XDG_DATA_HOME="$p/data" XDG_CONFIG_HOME="$p/config" XDG_CACHE_HOME="$p/cache" LP_NUM_THREADS=1 OMP_NUM_THREADS=1
for mode in trade-write trade-retry trade-reopen; do
  godot --headless --audio-driver Dummy --fixed-fps 60 --path project --script "$PWD/cooker_trade_probe.gd" -- "--l1-disposable-profile=$p" "--apron-case=$mode" > "trade-results/$mode.log" 2>&1
done
