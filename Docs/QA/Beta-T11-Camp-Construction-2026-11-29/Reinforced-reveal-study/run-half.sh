#!/bin/bash
set -eu
d=$(dirname "$(readlink -f "$0")")
if [ "$#" -eq 0 ]; then set -- base gable; fi
for shot; do
    T11_REVEAL_RASTER=half T11_REVEAL_OUT_SUFFIX="${T11_REVEAL_OUT_SUFFIX:--half}" bash "$d/run-reveal.sh" "$shot"
done
