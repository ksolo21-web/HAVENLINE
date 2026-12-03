#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
font="$1"
[[ "$(git hash-object "$font")" == 082c76327d21d663948c8ccd2271fa527bd0c145 ]]
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
cp "$font" "$tmp/type.ttf"
cp "$here/run.gd" "$tmp/"
cd "$tmp"
printf 'config_version=5\n[application]\nconfig/name="Map legend component"\n' > project.godot
sed '/var top: = legend_y + legend_height + 3.0/a\	if expanded: top = maxf(top, legend.get_rect().end.y + 3.0)' run.gd > candidate.gd
mkdir cache config user
export XDG_CACHE_HOME="$PWD/cache" XDG_DATA_HOME="$PWD/user" XDG_CONFIG_HOME="$PWD/config"
for label in run candidate; do
 timeout 15 "${GODOT_BIN:-godot}" --headless --path "$PWD" --audio-driver Dummy -s "$label.gd" > "$label.log" 2>&1
 ! grep -Eq '^(SCRIPT ERROR:|Parse Error:|ERROR:)' "$label.log"
done
python3 - <<'PY'
import json
from pathlib import Path
def load(name):
    return [json.loads(line) for line in Path(name).read_text().splitlines() if line.startswith("{")]
base, fix = load("run.log"), load("candidate.log")
assert len(base) == len(fix) == 12
assert all(r["closed_unchanged"] for r in base + fix)
assert [r["width"] for r in base if r["gap"] < 0] == [260.0,280.0,300.0,320.0]
assert all(r["gap"] >= 3 for r in fix)
print("Verified 12 baseline and 12 candidate widths")
PY
