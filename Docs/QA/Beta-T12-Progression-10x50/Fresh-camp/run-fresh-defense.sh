#!/usr/bin/env bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
profile="${T12_DEFENSE_PROFILE:?marked disposable profile required}"
[[ "$(cat "$profile/L1-DISPOSABLE")" == "HAVENLINE-ALFRED-V3-DISPOSABLE" ]]
mkdir -p "$profile"/{cache,data,config}
export XDG_CACHE_HOME="$profile/cache" XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config"
timeout 110 godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "${T12_LEVEL1_PROJECT:-$d/candidate}" --script "$d/fresh_banked_to_defense.gd" -- "--l1-disposable-profile=$profile" "$@"
