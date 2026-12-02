import json, sys
from pathlib import Path
from math import ceil
d = Path(sys.argv[1])
a, b = (json.loads((d / ('world1_l'+p+'.json')).read_text()) for p in ('01_l10','11_l50'))
levels = a['levels'] + b['levels']
assert [r['local_level'] for r in levels] == list(range(1,51))
assert all(src['rules']['raid_timer_spans_levels'] for src in (a,b))
assert all(src['rules']['raid_warning_s'] == 300 for src in (a,b))
changes = [(old['local_level'], new['local_level'], old['raid']['gate_hp'], new['raid']['gate_hp'])
           for old,new in zip(levels,levels[1:]) if old['raid']['gate_hp'] != new['raid']['gate_hp']]
assert changes == [(10,11,26,50),(20,21,50,52),(30,31,52,54),(40,41,54,56)]
old, new = changes[0][2:]
for hp in (0,13,26):
    # Two explicit candidate examples. Neither policy is selected here.
    missing = 0 if hp == 0 else new-(old-hp)
    ratio = ceil(hp*new/old)
    print(f'old={hp}/{old}, preserve missing (broken stays broken)={missing}/{new}, preserve fraction={ratio}/{new}')
assert new-(old-13) == 37 and ceil(13*new/old) == 25
print('RESULT: PASS (source characterization only)')
