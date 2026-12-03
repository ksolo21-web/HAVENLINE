#!/usr/bin/env bash
set -euo pipefail
src="$(cd "$1" && pwd)"
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cd "$work"
cp "$src/"{field_logistics,field_resource_kinds}.gd .
cp "$src/tests/fixtures/w1_l07_start_v18.json" fixture.json
cp "$here/run.gd" .
[[ "$(git hash-object field_logistics.gd)" == 351ffa84f5d4518cfb36168d7162041ccdb1c7b9 ]]
[[ "$(git hash-object field_resource_kinds.gd)" == a912556f4a9c3a1e5f92c5b8656d3d720b07679e ]]
cat > field_progression.gd <<'FILE'
extends RefCounted
const FOOD_LINE := "meal_conveyor"
const SUPPLY_LINE := "supply_conveyors"
const STORAGE := ["storage_wood","storage_stone","storage_meat"]
const MACHINES := {"meat":"camp_cooker","wood":"saw_bench","stone":"quarry_drill"}
FILE
cat > project.godot <<'FILE'
config_version=5
[application]
config/name="Campaign line fixture"
FILE
mkdir cache conf data
export XDG_CACHE_HOME="$PWD/cache" XDG_CONFIG_HOME="$PWD/conf" XDG_DATA_HOME="$PWD/data"
timeout 12 "${GODOT_BIN:-godot}" --headless --path "$PWD" -s run.gd > output.log 2>&1
cat output.log
! grep -Eq '^(SCRIPT ERROR:|Parse Error:|ERROR:)' output.log
grep -qx 'RESULT 13/13' output.log
