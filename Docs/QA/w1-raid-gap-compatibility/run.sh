#!/usr/bin/env bash
set -euo pipefail
game=$(realpath "${1:?pass the imported HavenlineLevel1 checkout}")
src=$(cd "$(dirname "$0")" && pwd)
w=$(mktemp -d)
trap 'rm -rf "$w"' EXIT
git -C "$game" show 2d0dc4932bfaf3694cb1fc43d467539c094297b3:HavenlineLevel1/field_raid_director.gd >"$w/legacy.gd"
sed -e 's/REPEAT_MIN_WAIT := 2400\./REPEAT_MIN_WAIT := 2100./' -e 's/REPEAT_MAX_WAIT := 3300\./REPEAT_MAX_WAIT := 3000./' "$w/legacy.gd" >"$w/constants_only.gd"
sed 's/data.seconds_left > REPEAT_MAX_WAIT/data.seconds_left > maxf(REPEAT_MAX_WAIT, 3300.)/' "$w/constants_only.gd" >"$w/compat_fixture.gd"
cp "$src/probe.gd" "$w/"
mkdir -p "$w/cache" "$w/data" "$w/config"
XDG_CACHE_HOME="$w/cache" XDG_DATA_HOME="$w/data" XDG_CONFIG_HOME="$w/config" godot --headless --audio-driver Dummy --path "$game" --script "$w/probe.gd"
