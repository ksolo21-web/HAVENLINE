set -eu
w=/dev/shm/t09-c4-contact/route
r="$1"
rev="$2"
proj="$3"
out="$w/$rev/$r"
profile="$out/xdg/Havenline-Level-1-Settlement-Trial"
mkdir -p "$profile/world-one" "$out/config" "$out/home" "$out/cache" "$out/tmp"
cp /workspace/shared/downloads/Havenline/camp-production/Gameplay/Replay/earned-input.save.json "$profile/world-one/field-inventory-v1.json"
if test ! -e "$profile/shader_cache"; then ln -s /tmp/havenline-t01-closure/shader-cache "$profile/shader_cache"; fi
cp "$w/input_audit_probe.gd" "$out/input_audit_probe.gd"
cp "$w/route.gd" "$out/Recorded-controller.gd"
python "$w/bind.py" "$proj" "$out/Source-before.json" "$rev"
ROUTE_DIR="$out" ROUTE_ID="$r" XDG_DATA_HOME="$out/xdg" XDG_CONFIG_HOME="$out/config" XDG_CACHE_HOME="$out/cache" TMPDIR="$out/tmp" HOME="$out/home" LIBGL_ALWAYS_SOFTWARE=1 MESA_SHADER_CACHE_DISABLE=true DISPLAY="${C4_DISPLAY:-:111}" XAUTHORITY="${C4_XAUTH:-/tmp/hvn95-release/review-auth}" LP_NUM_THREADS="${C4_LP_THREADS:-3}" godot --windowed --path "$proj" --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 30 --write-movie "$out/Native.avi" --script "$out/Recorded-controller.gd" > "$out/Engine.log" 2>&1
python "$w/bind.py" "$proj" "$out/Source-after.json" "$rev"
python "$w/verify_route.py" "$out"

python "$w/metrics.py" "$out"

python "$w/check-inputs.py" "$out"
python "$w/check-layout.py" "$out"
