#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
p="$PWD/HavenlineLevel1"
tmp=$(mktemp -d /tmp/t09dock-xdg.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
[[ "$(git hash-object dock-before.gd)" = "829a2ddfe2c1e6c352f4ff75aaa9408099aa0357" ]]
[[ "$(git hash-object dock-t11.gd)" = "$(git rev-parse b58e274:HavenlineLevel1/field_camp_dock.gd)" ]]
check() {
  local label="$1" test="$2"; shift 2
  set +e
  timeout 105 godot4 --headless --audio-driver Dummy --fixed-fps 60 --path "$p" --script "res://tests/$test" -- "$@" > "$label.log" 2>&1
  local status=$?
  set -e
  printf '%s\n' "$status" > "$label.exit"
  printf '%s: %s\n' "$label" "$status"
}
cp dock-before.gd "$p/field_camp_dock.gd"
cp opening-before.gd "$p/field_opening.gd"
T09_QA_COVER=1 check red-cover qa_t09_second_pointer.gd --cover
check red-inner qa_t09_second_pointer.gd
cp dock-candidate.gd "$p/field_camp_dock.gd"
cp opening-candidate.gd "$p/field_opening.gd"
T09_QA_COVER=1 check green-cover qa_t09_second_pointer.gd --cover
check green-inner qa_t09_second_pointer.gd
check green-touch-resume qa_field_touch_resume.gd
check green-wayfinding qa_field_navigation.gd
check green-camp-entry qa_camp_arrival.gd
check green-gate-routes qa_camp_gate_routes.gd
