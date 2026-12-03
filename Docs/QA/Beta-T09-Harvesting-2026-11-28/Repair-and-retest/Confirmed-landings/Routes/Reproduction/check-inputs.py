import json,sys,hashlib
from pathlib import Path
from collections import Counter
p=Path(sys.argv[1]);e=json.loads((p/'Native-inputs.json').read_text())['events'];r=json.loads((p/'Route.json').read_text());s=r['samples'];t=[x for x in e if x['class'] in ('InputEventScreenTouch','InputEventScreenDrag')]
seq={};gestures=[]
for x in t:
 n=x['pointer']
 if x['class']=='InputEventScreenTouch':
  if x['pressed']:
   assert n not in seq;seq[n]=x
  else:
   assert n in seq;down=seq.pop(n);gestures.append({'pointer':n,'down_tick':down['local_tick'],'up_tick':x['local_tick'],'phase':down['phase'],'menu_at_down':down['menu_before_dispatch'],'menu_at_up':x['menu_before_dispatch'],'down_physical_frame':down['engine_physics_frame'],'up_physical_frame':x['engine_physics_frame'],'down_position':down['position'],'up_position':x['position']})
 else:assert n in seq
assert not seq
details=[x for x in gestures if x['pointer']==2];npack=2 if r['route']=='south' else 1
for target,expected in [('Pack',npack),('Storage',1)]:
 assert sum(x['menu_at_down']=='' and x['menu_at_up']==target for x in details)==expected
 assert sum(x['menu_at_down']==target and x['menu_at_up']=='' for x in details)==expected
assert any(x['class']=='InputEventScreenDrag' and x['pointer']==0 for x in t)
old=json.loads((Path('/dev/shm/t09-earned-c4/43bb3ba45977c79d8ef5c45f04ae8574529125ba')/r['route']/'Route.json').read_text())
out={'route':r['route'],'all_pointers_paired_and_released':True,'all_drags_belong_to_held_pointer':True,'correct_Pack_and_Storage_open_close_transitions':True,'events_by_class':dict(Counter(x['class'] for x in e)),'events_by_pointer':dict(Counter(x.get('pointer') for x in t)),'native_events':len(e),'touch_gestures':len(gestures),'menu_operations':details,'same_field_events_and_transfers_as_43bb':r['events']==old['events'] and r['physical_landings']==old['physical_landings'],'raw_ledger_sha256':hashlib.sha256((p/'Native-inputs.json').read_bytes()).hexdigest()}
(p/'Control-verification.json').write_text(json.dumps(out,indent=2)+'\n');print(out['route'],out['native_events'],out['touch_gestures'],out['same_field_events_and_transfers_as_43bb'])
