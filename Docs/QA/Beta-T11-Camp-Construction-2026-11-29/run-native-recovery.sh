#!/usr/bin/env bash
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
project="${T11_RECOVERY_PROJECT:-$here/project}"
fixture="${T11_PAID_FIXTURE:-$here/../t11-render-evidence/cold-render/paid-fixture.json}"
expected=dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e
[[ "$(sha256sum "$fixture" | cut -d ' ' -f1)" == "$expected" ]] || { echo "fixture checksum mismatch" >&2; exit 2; }
profile=$(mktemp -d /tmp/havenline-l1-v3-t11-native-recovery-XXXXXXXX)
writer=
clean() {
  if [[ -n "$writer" ]]; then kill -KILL "$writer" 2>/dev/null || :; wait "$writer" 2>/dev/null || :; fi
  rm -rf -- "$profile"
}
trap clean EXIT
printf 'HAVENLINE-ALFRED-V3-DISPOSABLE\n' > "$profile/L1-DISPOSABLE"
cp -- "$fixture" "$profile/field-inventory-v1.json"
export XDG_DATA_HOME="$profile/xdg/data" XDG_CONFIG_HOME="$profile/xdg/config" XDG_CACHE_HOME="$profile/xdg/cache"
mkdir -p -- "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
run=(godot4 --headless --audio-driver Dummy --path "$project" --script res://qa_t11_recovery/native_recovery.gd -- "--l1-disposable-profile=$profile")
"${run[@]}" --t11-native-writer > "$here/writer.log" 2>&1 &
writer=$!
for _ in {1..300}; do
  [[ -s "$profile/qa-postcommit-ready.json" ]] && break
  if ! kill -0 "$writer" 2>/dev/null; then cat "$here/writer.log"; exit 1; fi
  sleep .1
done
python - "$profile" "$writer" <<'PY'
import hashlib, json, sys
from pathlib import Path
p=Path(sys.argv[1])
marker=json.loads((p/'qa-postcommit-ready.json').read_text())
assert marker['pid']==int(sys.argv[2])
assert marker['stage']=='after-commit-return-before-presentation'
assert hashlib.sha256((p/'field-inventory-v1.json').read_bytes()).hexdigest()==marker['primary_sha256']
assert not (p/'field-inventory-v1.lock').exists()
PY
kill -KILL "$writer"
status=0
wait "$writer" 2>/dev/null || status=$?
[[ "$status" == 137 ]] || { echo "writer was not stopped by SIGKILL" >&2; exit 1; }
writer=
cp "$profile/qa-postcommit-ready.json" "$here/after-return-stop-marker.json"
printf '%s\n' "$status" > "$here/writer-exit.txt"
timeout 60 "${run[@]}" --t11-native-reopen > "$here/reopen.log" 2>&1 || { cat "$here/reopen.log"; exit 1; }
timeout 60 "${run[@]}" --t11-native-audit > "$here/audit.log" 2>&1 || { cat "$here/audit.log"; exit 1; }
cat "$here/writer.log" "$here/reopen.log" "$here/audit.log"
[[ "$(sha256sum "$fixture" | cut -d ' ' -f1)" == "$expected" ]]
