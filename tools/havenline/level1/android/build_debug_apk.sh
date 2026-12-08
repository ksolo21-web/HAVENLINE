#!/usr/bin/env bash
set -euo pipefail
umask 077
# Isolate the Android toolchain and build parameters. Hydration can also
# use the host's configured proxy to retrieve the pinned public LFS art.
if [[ ${1:-} != --isolated ]]; then
  : "${RUNNER_TEMP:?set a private temporary build directory}" "${JAVA_HOME:?Java 17 required}" "${ANDROID_HOME:?Android SDK required}"
  exec env -i PATH="$PATH" HOME="$HOME" RUNNER_TEMP="$RUNNER_TEMP" JAVA_HOME="$JAVA_HOME" \
    ANDROID_HOME="$ANDROID_HOME" GITHUB_RUN_NUMBER="${GITHUB_RUN_NUMBER:-1}" \
    HAVENLINE_PR_HEAD_SHA="${HAVENLINE_PR_HEAD_SHA:-}" \
    HTTPS_PROXY="${HTTPS_PROXY:-${https_proxy:-}}" HTTP_PROXY="${HTTP_PROXY:-${http_proxy:-}}" \
    NO_PROXY="${NO_PROXY:-${no_proxy:-}}" \
    bash "$0" --isolated
fi
export PATH="$JAVA_HOME/bin:$PATH"
java_version=$(java --version)
[[ $java_version =~ ^(openjdk|java)[[:space:]]17[.] ]] || { echo 'Java 17 is required.' >&2; exit 1; }
root=$(git rev-parse --show-toplevel)
cd "$root"
project=HavenlineLevel1
support="$root/tools/havenline/level1/android"
preset="$root/$project/export_presets.cfg"
if git ls-files --error-unmatch -- "$preset" >/dev/null 2>&1 || [[ -e "$preset" || -L "$preset" ]]; then
  echo 'Refusing a tracked or existing Level 1 export preset.' >&2
  exit 1
fi
scratch=$(mktemp -d "$RUNNER_TEMP/level1-signing.XXXXXXXX")
out="$RUNNER_TEMP/level1-ci"
mkdir -p "$out/reports"
# Each report refers only to this invocation, including when a local run is retried.
rm -f -- "$out/reports/apk-report.json" "$out/reports/verify.log"
: > "$out/reports/build.log"
trap 'rm -rf -- "$scratch"; rm -f -- "$preset"' EXIT
templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
export HOME="$scratch/home" XDG_CONFIG_HOME="$scratch/config" XDG_DATA_HOME="$scratch/data" XDG_CACHE_HOME="$scratch/cache"
mkdir -p "$HOME" "$XDG_DATA_HOME/godot/export_templates"
ln -s "$templates" "$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
source_sha=$(git rev-parse HEAD)
sha=${HAVENLINE_PR_HEAD_SHA:-$source_sha}
[[ $sha =~ ^[a-f0-9]{40}$ ]]
git merge-base --is-ancestor "$sha" "$source_sha"
build_date=$(date -u +%F)
[[ $GITHUB_RUN_NUMBER =~ ^[1-9][0-9]*$ ]]
grep -Fxq 'run/main_scene="res://field_opening.tscn"' "$project/project.godot"
python3 "$support/grant_export.py" --debug-preset "$support/export_presets.cfg" \
  --release-preset "$root/Docs/QA/Beta-T07-Release-Art-2026-11-28/export_presets.cfg"
cp "$support/export_presets.cfg" "$preset"
sed -i "s/^version\/code=.*/version\/code=$GITHUB_RUN_NUMBER/;s/^version\/name=.*/version\/name=\"0.0.0-ci+${sha:0:7}\"/" "$preset"
godot_bin=$(command -v godot)
# The editor ignores override.cfg during export. Stage the committed project
# privately and preserve its authored scenes as text. Only this editor/export
# setting changes in the staged copy; the actual checkout stays untouched.
mkdir "$scratch/source"
git archive "$source_sha" "$project" | tar -xf - -C "$scratch/source"
cd "$scratch/source"
cp "$preset" "$project/export_presets.cfg"
printf '\n[editor]\nexport/convert_text_resources_to_binary=false\n' >> "$project/project.godot"
printf '\n[havenline]\nbuild/commit="%s"\nbuild/date="%s"\nbuild/allow_local_continue=true\n' "${sha:0:7}" "$build_date" >> "$project/project.godot"
python3 "$project/tools/hydrate_assets.py"
unset HTTPS_PROXY HTTP_PROXY NO_PROXY
run_engine() {
  local step=$1 limit=10m
  [[ $step != boot ]] || limit=90s
  shift
  # Suppress verbose tool output and all signing diagnostics; expose only stage status.
  local status=0
  timeout "$limit" "$godot_bin" --headless --audio-driver Dummy "$@" >"$scratch/engine.log" 2>&1 || status=$?
  if (( status != 0 )) || grep -Eq '^(ERROR:|SCRIPT ERROR|Parse Error)' "$scratch/engine.log"; then
    python3 - "$scratch/engine.log" <<'PY_ERROR' | tee -a "$out/reports/build.log"
# Publish only error categories and repository resource identifiers. Android
# tools may include temporary signing paths or arguments in their raw output.
import re, sys
log = open(sys.argv[1], errors="replace").read()
for line in log.splitlines():
    if not line.startswith(("ERROR:", "SCRIPT ERROR", "Parse Error")):
        continue
    category = next((s for s in ("Parse Error", "Failed to load script", "Failed loading resource",
                                 "resources still in use", "Could not", "Cannot") if s in line), "engine diagnostic")
    paths = re.findall(r"res://[A-Za-z0-9_./-]+", line)
    print(category, *paths)
PY_ERROR
    echo "$step failed (exit $status or engine diagnostic)." | tee -a "$out/reports/build.log"
    return 1
  fi
  if [[ $step == boot ]] && ! grep -Fxq CI_FRAME_300 "$scratch/engine.log"; then
    echo "Game exited before the 300-frame checkpoint." | tee -a "$out/reports/build.log"
    return 1
  fi
  echo "$step passed." | tee -a "$out/reports/build.log"
}
run_engine import --path "$project" --editor --import --quit
# Direct construction in an untagged editor emits one expected assertion.
# The probe also checks that the resulting object cannot return a grant.
timeout 90s "$godot_bin" --headless --audio-driver Dummy --path "$project" \
  --script "$support/grant_pack_probe.gd" -- --probe-direct >"$scratch/grant-no-tag.log" 2>&1
grep -Fq 'Test reward adapter requires the havenline_test_grant feature.' "$scratch/grant-no-tag.log"
grep -Fxq 'GRANT_PACK_PROBE PASS' "$scratch/grant-no-tag.log"
echo 'Untagged test fixture denied.' | tee -a "$out/reports/build.log"

if ! python3 "$root/tools/havenline/configure_android.py" --sdk "$ANDROID_HOME" --java "$JAVA_HOME" --godot "$godot_bin" > /dev/null 2>&1; then
  echo 'Debug editor configuration failed.' >&2
  exit 1
fi
# Export only the ephemeral public certificate for the signer comparison.
"$JAVA_HOME/bin/keytool" -exportcert -alias androiddebugkey -keystore "$XDG_CONFIG_HOME/godot/havenline-review.keystore" \
  -storepass android -file "$scratch/debug.der" >/dev/null 2>&1
start=$SECONDS
run_engine apk --path "$project" --export-debug 'Android CI Debug' "$out/level1.apk"
elapsed=$((SECONDS-start))
run_engine pack --path "$project" --export-pack 'Android CI Debug' "$scratch/review.pck"
(cd "$scratch" && run_engine grant-fixture --main-pack "$scratch/review.pck" --script "$support/grant_pack_probe.gd" -- --tagged)
# Launch the pack's configured main scene. The external timer emits the same
# window close signal as a player after 5 seconds at a fixed 60 FPS.
cp "$support/smoke_close.tscn" "$scratch/smoke_close.tscn"
printf '%s\n' '[autoload]' 'SmokeClose="res://smoke_close.tscn"' > "$scratch/override.cfg"
(cd "$scratch" && run_engine boot --main-pack "$scratch/review.pck" --fixed-fps 60)
python3 "$support/verify_level1_apk.py" "$out/level1.apk" --project "$project" \
  --tools "$ANDROID_HOME/build-tools/35.0.1" --cert "$scratch/debug.der" --sha "$sha" --build-date "$build_date" --code "$GITHUB_RUN_NUMBER" \
  --report "$out/reports/apk-report.json" | tee "$out/reports/verify.log"
python3 - "$out/reports/apk-report.json" "$elapsed" "$scratch/review.pck" <<'PY'
import json, subprocess, sys
from pathlib import Path
path = Path(sys.argv[1])
report = json.loads(path.read_text())
report.update(export_seconds=int(sys.argv[2]), pack_bytes=Path(sys.argv[3]).stat().st_size,
              boot_frames=300, godot=subprocess.check_output(["godot","--version"],text=True).strip(),
              build_tools="35.0.1", java=subprocess.check_output(["java","--version"],text=True).splitlines()[0])
path.write_text(json.dumps(report, indent=2) + "\n")
PY
