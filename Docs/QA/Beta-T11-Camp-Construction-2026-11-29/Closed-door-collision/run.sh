#!/usr/bin/env bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
base="${T11_REINFORCED_PROJECT:-$d/../t11-reinforced-door-view/project}"
fixture="${T11_PAID_FIXTURE:-$d/../t11-render-evidence/cold-render/paid-fixture.json}"
starter="${T11_STARTER_ASSET:-$d/../t11-render-evidence/project/tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb}"
reinforced="${T11_REINFORCED_ASSET:-$d/../t11-reinforced-blender-candidate/seated/Havenline-T11-Reinforced-Shelter-Review.glb}"
p=$(mktemp -d /tmp/havenline-l1-v3-t11-shell-XXXXXXXX)
trap 'rm -rf -- "$p"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$p/L1-DISPOSABLE"
cp -- "$fixture" "$p/field-inventory-v1.json"
export XDG_CONFIG_HOME="$p/config" XDG_DATA_HOME="$p/data" XDG_CACHE_HOME="$p/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME"
timeout 100 godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "$base" --script "$d/qa_t11_closed_shelter_collision.gd" -- "--l1-disposable-profile=$p" "--t11-starter=$starter" "--t11-rf=$reinforced"
