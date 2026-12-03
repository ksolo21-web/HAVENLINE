from pathlib import Path
import json
import sys
from hashlib import sha256
prior=Path('/dev/shm/t09-c4-contact/route/e5c35e7016299fb186a90b8b63fde63acfd25a30/east')
next_dir=Path(sys.argv[1])
a=json.loads((prior/'Route.json').read_text())
b=json.loads((next_dir/'Route.json').read_text())
checks={
 'no_local_bar_in_any_playback_interval':all(not row['local_warnings'] for row in b['samples']),
 'reference_has_zero_living_wolves_at_all_intervals':all(row['living_wolf_count']==0 for row in a['samples']),
 'replayed_at_same_native_ticks':[(r['tick'],r['movie_process']) for r in a['samples']]==[(r['tick'],r['movie_process']) for r in b['samples']],
 'all_game_event_payloads':a['events']==b['events'],
 'all_physical_landing_events':a['physical_landings']==b['physical_landings'],
 'all_active_sound_tags':a['voices']==b['voices'],
 'all_user_control_steps':[(r['step'],r['tick']) for r in a['labels']]==[(r['step'],r['tick']) for r in b['labels']],
 'all_compass_and_inventory_hud_state':all(all(x.get(k)==y.get(k) for k in ('objective','damage','warning','gate_open','cargo','store','inside','area_cue','objective_bearing_drawn','shown_quantities','feedback_header','music_state')) for x,y in zip(a['samples'],b['samples'])),
 }
out={'prior_committed_take':'e5c35e7016299fb186a90b8b63fde63acfd25a30','native_replay_intervals':len(b['samples']),'checks':checks,'direct_sample_comparison':'This ledger verifies executed game state and event identity. It does not compare newly rendered audio or video samples.'}
(next_dir/'East-scope.json').write_text(json.dumps(out,indent=2)+'\n')
print(checks)
