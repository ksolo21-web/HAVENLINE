#!/bin/bash
set -eu
cd /dev/shm/t09-listen
python load_audio_long.py > server.log 2>&1 &
loader=$!
trap 'server=$(pgrep -P "$loader" || true); if test -n "$server"; then kill "$server" 2>/dev/null || true; fi; kill "$loader" 2>/dev/null || true' EXIT
while ! curl --silent --fail --max-time 1 http://127.0.0.1:18094/health >/dev/null; do
 kill -0 "$loader" || exit 2
 sleep 1
done
python blind.py "$@" > latest-listening.log 2>&1
