import json, sys, tempfile
from pathlib import Path
sys.path.insert(0, str(Path(sys.argv[1]).resolve()))
import run_level_profiles as p
key=p.cell_key(1,'High','cover')
host='a'*64
sample={'ordinal':1,'preset':'High','width':1080,'height':2520,'seed':113001,'renderer':'llvmpipe fixture','rendered_frames':1,
'route':dict.fromkeys(('walk','chop','mine','carry','payment','camera','counter','conveyor'),True)|{'raid':'disabled in L1'},
'metrics':dict.fromkeys(p.METRICS,1)}
doc={'version':1,'registered_levels':[1],'cells':{key:{'ordinal':1,'preset':'High','screen':'cover','host_key':host,'samples':[sample]}}}
def replay(n):
    with tempfile.TemporaryDirectory() as scratch:
        sample['rendered_frames']=n
        f=Path(scratch)/'test-report.json'
        f.write_text(json.dumps(doc))
        return p.replay(f)['cells'][key]
for count in (1, 59, 60, 61):
    assert replay(count)['samples'][0]['rendered_frames']==count
    print(f'PASS replay accepted {count} opening frames')
for count in (0, -1, True):
    try: replay(count)
    except ValueError: print(f'PASS rejects {count!r} frames')
    else: raise AssertionError(count)
cell=replay(1)
budget={'version':1,'device_target':'fixture','cells':{key:{
    'absolute_limits':dict.fromkeys(p.ABSOLUTE,10),'wall_baseline_ms':dict.fromkeys(p.WALL,10),
    'wall_factor':1.5,'host_key':host,'justification':'fixture'}}}
assert all(row['status']=='PASS' for row in p.compare(cell,budget,key).values())
print('PASS one-frame report cleared all numerical comparisons using fixture budgets')
print('RESULT 8/8')
