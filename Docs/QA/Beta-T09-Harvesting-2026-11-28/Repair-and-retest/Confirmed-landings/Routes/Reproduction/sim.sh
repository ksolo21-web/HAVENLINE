set -eu
w=/dev/shm/t09-c4-contact/route
r="$1"
i="$2"
out="$w/$r-$i"
profile="$out/xdg/Havenline-Level-1-Settlement-Trial/world-one"
mkdir -p "$profile" "$out/config"
cp /workspace/shared/downloads/Havenline/camp-production/Gameplay/Replay/earned-input.save.json "$profile/field-inventory-v1.json"
ROUTE_DIR="$out" ROUTE_ID="$r" XDG_DATA_HOME="$out/xdg" XDG_CONFIG_HOME="$out/config" godot --headless --audio-driver Dummy --path "${C4_GAME:-/dev/shm/t09-whole-game}" --fixed-fps 30 --script "$w/route.gd" >"$out/Run.log" 2>&1
