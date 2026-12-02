#!/usr/bin/env bash
# Warden v10 helper (own copy). usage: render_cam.sh HERO CROWD OUT MODE ORTHO ; MODE = bc1 | etc2 | astc
set -euo pipefail
H=$1; C=$2; OUT=$(realpath -m "$3"); MODE=$4; ORTHO=$5; mkdir -p "$OUT"; HERE=/home/box/havenline-private/c1-v11-wip-2026-12-02
G=/home/box/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64
T=$(mktemp -d /tmp/w10_render.XXXX); trap 'rm -rf "$T"' EXIT
{
cat <<'P'
config_version=5
[application]
config/name="wardenshot"
config/features=PackedStringArray("4.7")
[display]
window/size/viewport_width=3840
window/size/viewport_height=2160
[rendering]
renderer/rendering_method="gl_compatibility"
P
if [ "$MODE" != bc1 ]; then echo 'textures/vram_compression/import_etc2_astc=true'; echo 'textures/vram_compression/import_s3tc_bptc=false'; fi
} > "$T/project.godot"
cp "$H" "$T/hero.glb"; cp "$C" "$T/crowd.glb"; cp "$HERE/shot_cam.gd" "$T/shot.gd"
export W_ORTHO=$ORTHO
imp(){ (cd "$T" && xvfb-run -a -s "-screen 0 3840x2160x24" "$G" --path . --rendering-driver opengl3 --import >/dev/null 2>&1 || true); }
imp
if [ "$MODE" = astc ]; then sed -i 's/^compress\/high_quality=.*/compress\/high_quality=true/' "$T"/*_Image_*.import; rm -rf "$T/.godot/imported"; imp; fi
if [ "$MODE" = etc2 ]; then KEEP=etc2; elif [ "$MODE" = astc ]; then KEEP=astc; else KEEP=; fi
echo "--- remap before:"; rg -n "^path\." "$T"/hero_Image_1.jpg.import || true
if [ -n "$KEEP" ]; then for f in "$T"/*_Image_*.import; do sed -i -E "/^path\.(s3tc|bptc|etc2|astc)=/{/^path\.$KEEP=/!d}" "$f"; done; fi
echo "--- remap after:"; rg -n "^path\." "$T"/hero_Image_1.jpg.import || true
echo "mode=$MODE ortho=$ORTHO"; rg -n "^compress/(mode|high_quality)" "$T"/*_Image_*.import | sed "s#$T/##" | sort | head -12
ls "$T/.godot/imported" | rg "ctex" | sed -E "s/^[^.]*\.[^.]*\.//; s/-[0-9a-f]{32}//" | sort | uniq -c
(cd "$T" && W_OUT="$OUT" W_TAG=default W_ORTHO=$ORTHO timeout 300 xvfb-run -a -s "-screen 0 3840x2160x24" "$G" --path . --rendering-driver opengl3 -s shot.gd >"$OUT/godot_default.log" 2>&1 || true)
rg "FMT|converting|not supported" "$OUT/godot_default.log" | sort | uniq -c | head -20
ls -la "$OUT"/*.png
