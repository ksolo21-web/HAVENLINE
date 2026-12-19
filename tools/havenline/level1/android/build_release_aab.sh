#!/usr/bin/env bash
set -euo pipefail
umask 077
if [[ ${1:-} != --isolated ]]; then
  : "${RUNNER_TEMP:?private temporary directory required}" "${JAVA_HOME:?Java 17 required}" "${ANDROID_HOME:?Android SDK required}" "${BUNDLETOOL_JAR:?bundletool jar required}"
  templates=${PAD_TEMPLATE_DIR:-"${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"}
  exec env -i PATH="$PATH" LANG=C.UTF-8 LC_ALL=C.UTF-8 RUNNER_TEMP="$RUNNER_TEMP" JAVA_HOME="$JAVA_HOME" ANDROID_HOME="$ANDROID_HOME" \
    PAD_TEMPLATE_DIR="$templates" BUNDLETOOL_JAR="$BUNDLETOOL_JAR" HTTPS_PROXY="${HTTPS_PROXY:-}" \
    HTTP_PROXY="${HTTP_PROXY:-}" NO_PROXY="${NO_PROXY:-}" \
    HAVENLINE_SUPABASE_URL="${HAVENLINE_SUPABASE_URL:-}" HAVENLINE_ANON_KEY="${HAVENLINE_ANON_KEY:-}" \
    HAVENLINE_REDIRECT_URI="${HAVENLINE_REDIRECT_URI:-}" HAVENLINE_GOOGLE_LINK_ENABLED="${HAVENLINE_GOOGLE_LINK_ENABLED:-}" \
    bash "$0" --isolated
fi
export PATH="$JAVA_HOME/bin:$PATH"
[[ $(java --version) =~ ^(openjdk|java)[[:space:]]17[.] ]] || { echo 'Java 17 is required.' >&2; exit 1; }
root=$(git rev-parse --show-toplevel)
support="$root/tools/havenline/level1/android"
sha=$(git -C "$root" rev-parse HEAD)
work=$(mktemp -d "$RUNNER_TEMP/havenline-pad-private.XXXXXXXX")
reports="$RUNNER_TEMP/havenline-pad/reports"
project="$work/source/HavenlineLevel1"
mkdir -p "$reports" "$project"
trap 'rm -rf -- "$work"' EXIT
rm -f -- "$reports"/{dependencies,pack-boot-offline,pack-boot-retired-owner,pack-boot-saved-owner,aab-size}.json "$reports/aab-size.md"
export HOME="$work/home" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache"
export GRADLE_USER_HOME="$work/gradle"
mkdir -p "$HOME" "$XDG_DATA_HOME/godot/export_templates"
ln -s "$PAD_TEMPLATE_DIR" "$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
# Gradle and the wrapper use JVM proxy settings rather than the curl variables.
# Write them only in the private profile. Never publish this configuration.
python3 - <<'PY'
from pathlib import Path
from urllib.parse import urlparse
import os
p=Path(os.environ['GRADLE_USER_HOME'])/'gradle.properties'
p.parent.mkdir()
lines=['org.gradle.daemon=false','org.gradle.workers.max=2']
uses_proxy = False
for protocol in ['https','http']:
    proxy=urlparse(os.environ.get(protocol.upper()+'_PROXY',''))
    if proxy.hostname and proxy.port and not proxy.username:
        lines.extend((f'systemProp.{protocol}.proxyHost={proxy.hostname}',f'systemProp.{protocol}.proxyPort={proxy.port}'))
        uses_proxy = True
debian_trust = Path('/etc/ssl/certs/java/cacerts')
if uses_proxy and debian_trust.is_file():
    lines.append(f'systemProp.javax.net.ssl.trustStore={debian_trust}')
p.write_text('\n'.join(lines)+'\n')
PY
cd "$root"
git archive "$sha:HavenlineLevel1" | tar -xf - -C "$project"
python3 "$project/tools/hydrate_assets.py"
printf '\n[editor]\nexport/convert_text_resources_to_binary=false\n' >> "$project/project.godot"
python3 "$support/configure_asset_delivery.py" "$project" "$PAD_TEMPLATE_DIR/android_source.zip" "$work"
run_engine() {
  local stage=$1 limit=$2 code=0
  shift 2
  timeout "$limit" godot --headless --audio-driver Dummy "$@" >"$work/engine.log" 2>&1 || code=$?
  if (( code )) || grep -Eq '^(ERROR:|SCRIPT ERROR|Parse Error)' "$work/engine.log"; then
    # Export diagnostics can include environment or keystore data. Only record
    # fixed categories and checked-in resource paths in the public report.
    python3 - "$work/engine.log" <<'PY_ERROR'
from pathlib import Path
import re,sys
log=Path(sys.argv[1]).read_text(errors='replace')
for line in log.splitlines():
    if line.startswith(('ERROR:','SCRIPT ERROR','Parse Error')):
        kind=next((s for s in ('Parse Error','Could not find','Could not load','Failed loading','gradle','asset pack','template','resource') if s in line),'engine error')
        print(kind, *re.findall(r'res://[a-zA-Z0-9_./-]+',line))
for line in log.splitlines():
    for msg in ('Could not resolve','Could not install','Java heap space','License for package','timed out','No space left','Expected the unencrypted','Unexpected sparse pack','Asset pack','Android build-tools','SocketTimeoutException','PKIX path building failed','Connection refused'):
        if msg in line: print(msg)
PY_ERROR
    echo "$stage failed (exit $code or engine diagnostic)."
    return 1
  fi
  echo "$stage passed."
}
run_engine import 12m --path "$project" --editor --import --quit
run_engine dependencies 3m --path "$project" --script "$support/audit_pad_dependencies.gd" -- "$reports/dependencies.json"
aab_status=0
run_engine aab 22m --path "$project" --export-release 'World 1 PAD Release' "$work/world-one.aab" || aab_status=$?
if [[ -f "$work/offline.pck" ]]; then
  python3 "$support/measure_asset_delivery.py" "$work" "$reports" "$sha" --boot-only
fi
(( aab_status == 0 ))
python3 "$support/grant_export.py" --release-preset "$project/export_presets.cfg" --release-artifact "$work/world-one.aab"
(cd "$work" && run_engine release-grant-boundary 90s --main-pack "$work/offline.pck" --script "$support/grant_pack_probe.gd")
# Sign only the private review bundle. Generate and use a disposable signing
# identity in this process. The preset and the reports contain no credentials.
python3 "$support/measure_asset_delivery.py" "$work" "$reports" "$sha"
