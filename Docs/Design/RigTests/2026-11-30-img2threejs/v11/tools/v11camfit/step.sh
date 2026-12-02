#!/usr/bin/env bash
# step.sh ATLAS TAG : build crowd glb from atlas, render 4 cells (Warden render_cam.sh), score + transfer
set -euo pipefail; cd /home/box/havenline-private/c1-v11-wip-2026-12-02; unset VK_ICD_FILENAMES
PY=/workspace/c1-rig-test/handfix-loom/venv/bin/python; G=/home/box/havenline-private/c1-cleanup-2026-12-02/glb
HERO=$G/c1_coatA_mobile_rigged_v10.glb; CROWD0=$G/c1_coatA_mobile_rigged_crowd_v10.glb; A=$1; T=$2
mkdir -p runs/$T; $PY /home/box/havenline-private/c1-v10-wip-2026-12-02/scripts/swap_img.py $CROWD0 1 $A runs/$T/crowd.glb
for c in etc2_65 etc2_130 astc_65 astc_130; do m=${c%_*}; o=$(echo ${c#*_} | sed 's/^65$/6.5/;s/^130$/13.0/')
  ./render_cam.sh $HERO runs/$T/crowd.glb runs/$T/$c $m $o > runs/$T/$c.log 2>&1; cp runs/$T/$c/crowd_default.png ref/$c/$T.png; done
for c in etc2_65 etc2_130 astc_65 astc_130; do echo -n "$c "; $PY score.py ref/CELL/$T.png $c | cut -d' ' -f2-; done | tee runs/$T/cells.txt
for d in 60 58; do $PY crowd_check_exact.py $HERO runs/$T/crowd.glb runs/$T/crowd_$d.json --delta $d > /dev/null; $PY -c "import json;d=json.load(open('runs/$T/crowd_$d.json'));print('transfer d>$d',d['bad_samples'],d['samples'],round(d['texture_transfer_bad_area_pct'],4))"; done | tee -a runs/$T/cells.txt
