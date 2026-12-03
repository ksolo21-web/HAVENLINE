#!/bin/bash
# usage: run_t06.sh GLB LABEL  -> copies GLB into the dd4b1a17 test worktree (swap edits already applied), reimports, runs qa_t06_character_motion
set -e
P=/workspace/c1-tall-swap/m1/HavenlineLevel1; G=/home/box/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64
cp "$1" $P/assets/characters/Character1CoatA190.glb
cd $P && timeout 600 $G --headless --path . --import > /workspace/c1-tall-swap/import_$2.log 2>&1 || true
timeout 600 $G --headless --fixed-fps 60 --path . --script res://tests/qa_t06_character_motion.gd > /workspace/c1-tall-swap/t06_$2.log 2>&1 || true
grep -E '^\{"checks' /workspace/c1-tall-swap/t06_$2.log | python3 -c "
import json,sys; d=json.loads(sys.stdin.read()); m=d['metrics']
print('FAILED',[k for k,v in d['checks'].items() if not v], 'of', len(d['checks']))
for k in ['walk_level','walk_grade','run_grade']: print(k, [round(x,4) for x in m[k]['min_m']], m[k]['supported_samples'], [round(x,3) for x in m[k]['swing_m']])
for k in ['chop','mine','deposit','build','rescue','attack_contact']: print(k, 'boot', round(m[k]['max_boot_error_m'],4), 'reach', round(m[k]['max_hand_motion_m'],3), 'gap', round(m[k]['min_palm_gap_m'],3))
"
grep -E "ERROR|SCRIPT ERROR" /workspace/c1-tall-swap/t06_$2.log | sort | uniq -c | head -5
