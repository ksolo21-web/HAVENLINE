#!/usr/bin/env bash
# iterate.sh TAG N CLAMP GRID SIG : N camera-fit steps starting from v9 crowd; logs cvh + transfer per step
set -euo pipefail; cd /home/box/havenline-private/c1-v10-wip-2026-12-02; unset VK_ICD_FILENAMES
S=/workspace/warden-c1v4m/v6-prestage; PY=/workspace/c1-rig-test/handfix-loom/venv/bin/python; SC=scripts
G9=/home/box/havenline-private/c1-cleanup-2026-12-01/glb; HERO=$G9/c1_coatA_mobile_rigged_v9.glb; CROWD0=$G9/c1_coatA_mobile_rigged_crowd_v9.glb
TAG=$1; N=$2; CL=$3; GR=$4; SG=$5; D=runs/$TAG; mkdir -p $D; cp ${START_ATLAS:-atlas_v9_base.png} $D/atlas_0.png; prev=${START_PREV:-v9_base}
for i in $(seq 1 $N); do
  $PY $SC/fit_atlas.py $prev/hero_default.png $prev/crowd_default.png uvmap_crowd.npz $D/atlas_$((i-1)).png atlas_v9_base.png $D/atlas_$i.png $CL $GR $SG
  $PY $SC/swap_img.py $CROWD0 1 $D/atlas_$i.png $D/crowd_$i.glb
  $S/render_check.sh $HERO $D/crowd_$i.glb $PWD/$D/r$i > $D/rc$i.log 2>&1
  cvh=$($PY $S/pixdiff.py $D/r$i | $PY -c 'import json,sys; d=json.load(sys.stdin); print(d["crowd_vs_hero_default"]["bad_pct"], d["blotch_hero_default_vs_lossless"]["bad_pct"], d["crowd_default_vs_lossless_INFO"]["bad_pct"])')
  tr=$($PY $S/crowd_check.py $HERO $D/crowd_$i.glb $D/r$i/crowd.json | $PY -c 'import json,sys; d=json.load(sys.stdin); print(d["texture_transfer_bad_area_pct"])')
  echo "STEP $i cvh/blotch/crowdblotch: $cvh transfer: $tr" | tee -a $D/summary.txt; prev=$D/r$i
done
