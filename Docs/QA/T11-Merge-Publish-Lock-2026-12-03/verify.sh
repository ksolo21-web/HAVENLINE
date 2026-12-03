#!/usr/bin/env bash
set -euo pipefail
src="$(cd "$1" && pwd)"
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
cp "$src/"{field_save,opening_save}.gd .
[[ "$(git hash-object field_save.gd)" == e7f4b832107dbab23f7b71cf478a859a2106d187 ]]
[[ "$(git hash-object opening_save.gd)" == 7ba67c0919048ee1c7396a6ef42cb8ec5de99d24 ]]
cp "$here/run.gd" .
cat > project.godot <<'FILE'
config_version=5
[application]
config/name="Campaign save witness"
config/use_custom_user_dir=true
config/custom_user_dir_name="Havenline-Level-1-Settlement-Trial"
FILE
cat > field_inventory.gd <<'FILE'
extends RefCounted
const SAVE_VERSION := 17
var configured_costs := {}
var state := {}
func configure(costs: Dictionary) -> bool:
	configured_costs = costs
	return true
func restore(s: Dictionary) -> bool:
	state = s.duplicate(true)
	return state.has("paid") and state.get("version") == 17 and state.has("collected")
func snapshot() -> Dictionary:
	return state.duplicate(true)
FILE
cat > field_progression.gd <<'FILE'
extends RefCounted
const PLAYGROUND_RESET_BACKUP := "not-used.json"
FILE
cp field_inventory.gd opening_ledger.gd
mkdir cache config user
export XDG_CACHE_HOME="$PWD/cache" XDG_CONFIG_HOME="$PWD/config" XDG_DATA_HOME="$PWD/user"
timeout 12 "${GODOT_BIN:-godot}" --headless --path "$PWD" -s run.gd > first.log 2>&1
timeout 12 "${GODOT_BIN:-godot}" --headless --path "$PWD" -s run.gd -- cold > cold.log 2>&1
cat first.log cold.log
! grep -Eq '^(SCRIPT ERROR:|Parse Error:|ERROR:)' first.log cold.log
grep -qx 'RESULT 7/7' first.log
grep -qx 'RESULT 1/1' cold.log
