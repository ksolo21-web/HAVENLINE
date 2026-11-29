#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
project="${T11_SINGLE_PROJECT:-$here/project}"
fixture="${T11_PAID_FIXTURE:-$here/../t11-render-evidence/cold-render/paid-fixture.json}"
expected=dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e
[[ "$(sha256sum "$fixture" | cut -d ' ' -f1)" == "$expected" ]] || { echo "fixture checksum mismatch" >&2; exit 2; }
[[ "$(cat "$project/QA_SINGLE_LEDGER_MARK")" == "T11-SINGLE-LEDGER-DISPOSABLE" ]] || { echo "missing project marker" >&2; exit 2; }
[[ "$(sha256sum "$project/field_save.gd" | cut -d ' ' -f1)" == a96586b538307cc45be2bdda5cb56213447e0de101b76075d5cd03091f912ec3 ]] || { echo "native journal checksum mismatch" >&2; exit 2; }
profile=$(mktemp -d /tmp/havenline-l1-v3-t11-single-XXXXXXXX)
trap 'rm -rf -- "$profile"' EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
cp -- "$fixture" "$profile/field-inventory-v1.json"
export XDG_DATA_HOME="$profile/xdg/data" XDG_CONFIG_HOME="$profile/xdg/config" XDG_CACHE_HOME="$profile/xdg/cache"
mkdir -p -- "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
run=(godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "$project" --script res://qa_t11_delivery/combined_depot_feeder.gd -- "--l1-disposable-profile=$profile")
timeout 120 "${run[@]}" --t11-touch-writer --t11-admit-synthetic-arrival --t11-combined-flow ${T11_RUN_EXTRA:-} > "$here/writer${T11_MODE:-funded}.log" 2>&1 || { cat "$here/writer${T11_MODE:-funded}.log"; exit 1; }
timeout 120 "${run[@]}" --t11-touch-cold ${T11_RUN_EXTRA:-} > "$here/cold${T11_MODE:-funded}.log" 2>&1 || { cat "$here/cold${T11_MODE:-funded}.log"; exit 1; }
cat "$here/writer${T11_MODE:-funded}.log" "$here/cold${T11_MODE:-funded}.log"
[[ "$(sha256sum "$fixture" | cut -d ' ' -f1)" == "$expected" ]]
