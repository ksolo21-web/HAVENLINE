#!/bin/bash
set -eu
d=$(cd "$(dirname "$0")" && pwd)
game=${1:?pass imported HavenlineLevel1 path}
profile=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
trap 'rm -rf "$profile"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
mkdir -p "$d"/{cache,data,config}
export XDG_CACHE_HOME="$d/cache" XDG_DATA_HOME="$d/data" XDG_CONFIG_HOME="$d/config"
for phase in write read; do
  godot --headless --fixed-fps 60 --audio-driver Dummy --path "$game" --script "$d/probe_combined.gd" -- "--l1-disposable-profile=$profile" "--t11-place-$phase" "${@:2}"
done
