#!/usr/bin/env bash
set -euo pipefail
d=$(cd "$(dirname "$0")" && pwd)
game=${1:?pass imported candidate}
logs=${2:?pass a directory for run logs}
mkdir -p "$logs"
for n in 1 2 3; do
  for mode in normal heavy locked; do
    args=()
    if [[ $mode == heavy || $mode == locked ]]; then args+=(--heavy); fi
    if [[ $mode == locked ]]; then args+=(--fault); fi
    timeout 55 bash "$d/run.sh" "$game" "${args[@]}" > "$logs/$mode-$n.log" 2>&1
  done
done
