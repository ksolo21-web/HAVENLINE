set -eu
project="$1"
out="$2"
mkdir -p "$out"/{home,xdg,config,cache,pictures}
bwrap --ro-bind / / --dev-bind /dev /dev --bind "$out" "$out" --overlay-src /tmp --tmp-overlay /tmp -- env HOME="$out/home" XDG_DATA_HOME="$out/xdg" XDG_CONFIG_HOME="$out/config" XDG_CACHE_HOME="$out/cache" HAVENLINE_GATE_PICTURES="$out/pictures" LP_NUM_THREADS=2 LIBGL_ALWAYS_SOFTWARE=1 MESA_SHADER_CACHE_DISABLE=true DISPLAY="${C4_DISPLAY:-:111}" XAUTHORITY="${C4_XAUTH:-/tmp/hvn95-release/review-auth}" bash -c '
  set -eu
  dir=$(mktemp -d /tmp/havenline-l1-v3-XXXXXX)
  printf "HAVENLINE-ALFRED-V3-DISPOSABLE\n" > "$dir/L1-DISPOSABLE"
  exec godot --windowed --resolution 1280x720 --disable-render-loop --fixed-fps 60 --audio-driver Dummy --rendering-method gl_compatibility --path "$1" --script res://tests/qa_camp_arrival.gd -- "--l1-disposable-profile=$dir" --lifecycle-fixture
' _ "$project" > "$out/QA.log" 2>&1 
