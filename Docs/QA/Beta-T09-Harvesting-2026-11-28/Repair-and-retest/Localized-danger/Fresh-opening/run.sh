set -eu
root=/dev/shm/t09-fresh-opening
out="$root/$1"
mkdir -p "$out/data" "$out/home" "$out/cache" "$out/config" "$out/tmp"
export OPENING_DIR="$out" XDG_DATA_HOME="$out/data" HOME="$out/home" XDG_CACHE_HOME="$out/cache" XDG_CONFIG_HOME="$out/config" TMPDIR="$out/tmp" LP_NUM_THREADS=2 MESA_SHADER_CACHE_DISABLE=true LIBGL_ALWAYS_SOFTWARE=1
shift
godot "$@" --fixed-fps 30 --rendering-method gl_compatibility --path /dev/shm/t09-c4-wolf/game --script "$root/opening.gd" > "$out/Godot.log" 2>&1
