#!/usr/bin/env bash
# usage: run.sh GLB_DIR OUT_DIR piece1,piece2,...   (headless Godot 4.7.2 Compatibility under xvfb; temp project deleted afterwards)
set -euo pipefail
GD=$(realpath "$1"); OUT=$(realpath -m "$2"); PIECES=$3; mkdir -p "$OUT"; HERE=$(dirname "$(realpath "$0")")
G=${GODOT:-/home/box/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64}
T=$(mktemp -d /tmp/pad_capture.XXXX); trap 'rm -rf "$T"' EXIT
cat > "$T/project.godot" <<'P'
config_version=5
[application]
config/name="padshot"
config/features=PackedStringArray("4.7")
[display]
window/size/viewport_width=2520
window/size/viewport_height=1080
[rendering]
renderer/rendering_method="gl_compatibility"
P
for p in ${PIECES//,/ }; do cp "$GD/$p.glb" "$T/$p.glb"; done; cp "$HERE/shot.gd" "$T/shot.gd"; cp "$HERE/field_snow.gdshader" "$T/field_snow.gdshader"
(cd "$T" && xvfb-run -a -s "-screen 0 2520x1080x24" "$G" --path . --rendering-driver opengl3 --import >/dev/null 2>&1 || true)
(cd "$T" && W_OUT="$OUT" W_PIECES="$PIECES" timeout 300 xvfb-run -a -s "-screen 0 2520x1080x24" "$G" --path . --rendering-driver opengl3 -s shot.gd >"$OUT/godot_capture.log" 2>&1 || true)
ls -la "$OUT"/godot_*.png
