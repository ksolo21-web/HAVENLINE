#!/usr/bin/env bash
set -euo pipefail
source_dir="$(cd "$1" && pwd)"
fixture="$(cd "$(dirname "$0")" && pwd)"
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT
cp "$fixture/witness.gd" "$scratch"
cd "$scratch"
cp "$source_dir/"{field_save,opening_save}.gd .
[[ "$(git hash-object field_save.gd)" == d2b943637a15fdd3acc6c93fccc04195b0ab46f4 ]]
[[ "$(git hash-object opening_save.gd)" == 7ba67c0919048ee1c7396a6ef42cb8ec5de99d24 ]]
cp field_save.gd original.gd
cat > project.godot <<'INNER'
config_version=5
[application]
config/name="Campaign save witness"
config/use_custom_user_dir=true
config/custom_user_dir_name="Havenline-Level-1-Settlement-Trial"
INNER
cat > field_progression.gd <<'INNER'
extends RefCounted
const PLAYGROUND_RESET_BACKUP := "not-used.json"
INNER
cat > field_inventory.gd <<'INNER'
extends RefCounted
var configured_costs := {}
var state := {}
func configure(costs: Dictionary) -> bool:
	configured_costs = costs
	return true
func restore(s: Dictionary) -> bool:
	state = s.duplicate(true)
	return state.has("paid") and state.get("version") == 18 and state.has("collected")
func snapshot() -> Dictionary:
	return state.duplicate(true)
INNER
cp field_inventory.gd opening_ledger.gd
mkdir "$scratch/cache" "$scratch/config"
for variant in base fix; do
 cp original.gd field_save.gd
 if [[ "$variant" == fix ]]; then
 python3 - <<'PY'
from pathlib import Path
p=Path("field_save.gd")
s=p.read_text()
needle='\t\t\tout = _finish()\n\t\tvar holding'
assert s.count(needle)==1
p.write_text(s.replace(needle,'\t\t\tout = _finish()\n\t\t\tif out.result != OK: return out\n\t\tvar holding'))
PY
 fi
 for mode in poll flush; do
  export XDG_DATA_HOME="$scratch/profile-$mode-$variant" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache"
  expected=36
  if [[ "$variant-$mode" == fix-poll ]]; then expected=35; fi
  printf '%s %s: ' "$mode" "$variant"
  "${GODOT_BIN:-godot}" --headless --path "$scratch" -s witness.gd -- "$mode" "$variant" | grep HOST
  "${GODOT_BIN:-godot}" --headless --path "$scratch" -s witness.gd -- cold "$expected" | grep COLD
 done
done
echo "RESULT: PASS (8 engine launches)"
