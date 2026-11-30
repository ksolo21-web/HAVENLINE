#!/usr/bin/env bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
profile="${T12_LEGACY_PROFILE:?marked disposable profile required}"
[[ "$(cat "$profile/L1-DISPOSABLE")" == "HAVENLINE-ALFRED-V3-DISPOSABLE" ]]
mkdir -p "$profile"/{cache,data,config}
export XDG_CACHE_HOME="$profile/cache" XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config"
timeout 140 godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "${T12_LEGACY_LEVEL1_PROJECT:-$d/exact-legacy-candidate}" --script "$d/fresh_legacy_finish.gd" -- "--l1-disposable-profile=$profile" "$@"
