#!/bin/bash
set -euo pipefail
d=$(cd -- "$(dirname -- "$0")" && pwd)
fixture="${T11_PAID_FIXTURE:-$d/../t11-render-evidence/cold-render/paid-fixture.json}"
starter="${T11_STARTER_ASSET:-$d/../t11-render-evidence/project/tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb}"
reinforced="${T11_REINFORCED_ASSET:-$d/../t11-reinforced-blender-candidate/seated/Havenline-T11-Reinforced-Shelter-Review.glb}"
base="${T11_REINFORCED_REVEAL_PROJECT:-$d/project}"
expect=dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e
[[ "$(sha256sum -- "$fixture" | cut -d ' ' -f1)" == "$expect" ]] || { echo 'Only pinned synthetic fixture allowed.' >&2; exit 2; }
out="$d/audio${T11_REVEAL_OUT_SUFFIX:-}"
mkdir -- "$out"
profile=$(mktemp -d /tmp/havenline-l1-v3-reinforced-audio-XXXXXXXX)
trap 'rm -rf -- "$profile"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
cp -- "$fixture" "$profile/field-inventory-v1.json"
export XDG_CONFIG_HOME="$profile/xdg/config" XDG_DATA_HOME="$profile/xdg/data" XDG_CACHE_HOME="$profile/xdg/cache"
rc=0
timeout 165 godot4 --headless --max-fps 60 --audio-driver Dummy --resolution 2184x1968 --path "$base" \
 --script res://tests/qa_t11_reinforcement_reveal_audio.gd -- "--l1-disposable-profile=$profile" "--t11-starter=$starter" "--t11-rf=$reinforced" > "$out/audio.log" 2>&1 || rc=$?
echo "$rc" > "$out/audio.exit"
[[ "$(sha256sum -- "$profile/field-inventory-v1.json" | cut -d ' ' -f1)" == "$expect" ]]
find "$profile" -maxdepth 1 -name 'T11-reinforced-native-mix.wav' -type f -exec cp --no-clobber -t "$out" -- {} +
exit "$rc"
