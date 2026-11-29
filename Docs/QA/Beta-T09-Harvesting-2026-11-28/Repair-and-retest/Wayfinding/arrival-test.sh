set -eu
project="$1"
out="$2"
mkdir -p "$out/xdg" "$out/config" "$out/cache" "$out/home"
# Keep the production fixture's normal /tmp marker contract despite this host's full disk.
# Only this process and its test child see writes to their private temporary overlay.
bwrap --ro-bind / / --dev-bind /dev /dev --bind "$out" "$out" --overlay-src /tmp --tmp-overlay /tmp -- env HOME="$out/home" XDG_DATA_HOME="$out/xdg" XDG_CONFIG_HOME="$out/config" XDG_CACHE_HOME="$out/cache" godot --headless --audio-driver Dummy --fixed-fps 60 --path "$project" --script res://tests/qa_camp_arrival.gd >"$out/QA.log" 2>&1
