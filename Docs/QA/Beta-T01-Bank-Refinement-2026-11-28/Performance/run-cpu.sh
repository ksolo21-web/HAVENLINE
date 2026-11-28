#!/usr/bin/env bash
set -euo pipefail
a=/tmp/havenline-t01-c6-closure
project=$1
output=$2
display_size=${3:-3840x2160}
profile=$(mktemp -d /tmp/havenline-l1-v3-c6cpu-XXXXXXXX)
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME=/tmp/havenline-t01-closure/cache
mkdir -p "$XDG_DATA_HOME/Havenline-Level-1-Settlement-Trial"
ln -s /tmp/havenline-t01-closure/shader-cache "$XDG_DATA_HOME/Havenline-Level-1-Settlement-Trial/shader_cache"
export DISPLAY=:111 XAUTHORITY=/tmp/hvn95-release/review-auth LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2 MESA_SHADER_CACHE_DISABLE=true
export C6_SAMPLES=${C6_SAMPLES:-7} C6_PRESET=${C6_PRESET:-0}
timeout 780 godot --rendering-method gl_compatibility --windowed --resolution "$display_size" --disable-render-loop --disable-vsync --audio-driver Dummy --path "$project" --fixed-fps 60 --script "$a/native_cpu.gd" -- "--l1-disposable-profile=$profile" >"$output" 2>&1
rg -q '^C6_LAB ' "$output"
