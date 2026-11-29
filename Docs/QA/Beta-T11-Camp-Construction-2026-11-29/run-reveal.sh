#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
project="${T11_REVEAL_PROJECT:-$here/project}"
fixture="${T11_PAID_FIXTURE:-$here/../t11-render-evidence/cold-render/paid-fixture.json}"
expected=dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e
actual=$(sha256sum "$fixture" | cut -d ' ' -f1)
[[ "$actual" == "$expected" ]] || { echo "fixture checksum mismatch" >&2; exit 2; }
profile=$(mktemp -d /tmp/havenline-l1-v3-t11-parity-XXXXXXXX)
trap 'rm -rf -- "$profile"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
cp -- "$fixture" "$profile/field-inventory-v1.json"
export XDG_DATA_HOME="$profile/xdg/data" XDG_CONFIG_HOME="$profile/xdg/config" XDG_CACHE_HOME="$profile/xdg/cache"
mkdir -p -- "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
timeout 90 godot4 --headless --audio-driver Dummy --fixed-fps 60 --resolution 2184x1968 --path "$project" --script res://tests/qa_t11_canonical_receipt_reveal.gd -- "--l1-disposable-profile=$profile" --t11-cold-paid --t11-cues-inner --t11-cues-large-ui --t11-cues-reduced-muted --t11-software-low-shadow "--t11-shelter-asset=$project/tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb" 2>&1 | tee "$here/receipt-reveal.log"
after=$(sha256sum "$profile/field-inventory-v1.json" | cut -d ' ' -f1)
[[ "$after" == "$expected" ]]
