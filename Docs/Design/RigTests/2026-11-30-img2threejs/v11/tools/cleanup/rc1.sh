#!/usr/bin/env bash
# usage: rc1.sh HERO OUT TAG [lossless image list e.g. "0 2"]  -> renders hero with default import except listed images forced mode 0
set -eu
H=$1; OUT=$(realpath -m $2); TAG=$3; LL=${4:-}; mkdir -p $OUT
G=/home/box/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64
T=$(mktemp -d /tmp/c1dbg/cl/p.XXXX); trap 'rm -rf "$T"' EXIT
printf 'config_version=5\n[application]\nconfig/name="w"\nconfig/features=PackedStringArray("4.7")\n[display]\nwindow/size/viewport_width=3840\nwindow/size/viewport_height=2160\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > $T/project.godot
cp $H $T/hero.glb; cp /tmp/c1dbg/cl/shot1.gd $T/shot.gd
cd $T; xvfb-run -a -s "-screen 0 3840x2160x24" $G --path . --rendering-driver opengl3 --import >/dev/null 2>&1 || true
if [ -n "$LL" ]; then for i in $LL; do sed -i 's/^compress\/mode=.*/compress\/mode=0/' hero_Image_$i.*.import; done; rm -rf .godot/imported; xvfb-run -a -s "-screen 0 3840x2160x24" $G --path . --rendering-driver opengl3 --import >/dev/null 2>&1 || true; fi
[ -n "${SHOWIMP:-}" ] && grep -H "compress/mode\|mipmaps/generate\|detect_3d\|normal_map" *.import | sed "s#$T/##"
W_OUT=$OUT W_TAG=$TAG timeout 300 xvfb-run -a -s "-screen 0 3840x2160x24" $G --path . --rendering-driver opengl3 -s shot.gd >/dev/null 2>&1 || true
