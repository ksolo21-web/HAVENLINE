set -eu
while pgrep -x godot | xargs -r ps -o args= -p 2>/dev/null | rg -q "/adaptive/observe[.]gd";do sleep 2;done
case_id="$1"
tag="$2"
raster="$3"
zoom="$4"
large="$5"
project="$6"
out="/dev/shm/t09-c4-wolf/proofs/$tag"
mkdir -p "$out/xdg/Havenline-Level-1-Settlement-Trial/world-one" "$out/cache" "$out/home" "$out/tmp" "$out/config"
cp /workspace/shared/downloads/Havenline/camp-production/Gameplay/Replay/earned-input.save.json "$out/xdg/Havenline-Level-1-Settlement-Trial/world-one/field-inventory-v1.json"
cp /dev/shm/t09-c4-wolf/harness/input_audit_probe.gd "$out/input_audit_probe.gd"
cp /dev/shm/t09-c4-wolf/harness/route.gd "$out/Recorded-controller.gd"
shader="$out/xdg/Havenline-Level-1-Settlement-Trial/shader_cache"
test -e "$shader" || ln -s /tmp/havenline-t01-closure/shader-cache "$shader"
C4_STILLS=1 C4_PINCH="$zoom" C4_LARGE="$large" XDG_DATA_HOME="$out/xdg" XDG_CACHE_HOME="$out/cache" XDG_CONFIG_HOME="$out/config" HOME="$out/home" TMPDIR="$out/tmp" ROUTE_DIR="$out" ROUTE_ID="$case_id" LIBGL_ALWAYS_SOFTWARE=1 MESA_SHADER_CACHE_DISABLE=true LP_NUM_THREADS=2 DISPLAY="${C4_DISPLAY:-:111}" XAUTHORITY="${C4_XAUTH:-/tmp/hvn95-release/review-auth}" godot --windowed --resolution "$raster" --fixed-fps 30 --audio-driver Dummy --rendering-method gl_compatibility --disable-render-loop --path "$project" --script "$out/Recorded-controller.gd" > "$out/Engine.log" 2>&1
python /dev/shm/t09-c4-contact/route/verify_route.py "$out"
