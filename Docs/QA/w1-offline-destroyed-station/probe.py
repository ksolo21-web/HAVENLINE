import json, math, sys
from pathlib import Path
sys.path.insert(0,sys.argv[1])
from economy_sim import Model, Run
d=Path(sys.argv[1])
m=Model(json.loads((d/'economy_w1.json').read_text()))
assert m.r6['base_stations']['camp_cooker']['meat']==.15
cases={}
for destroyed in (False,True):
    r=Run(m,271811,deterministic=True,persona={'sessions':[(0,20),(12,20)],'dailies':[0]})
    r.level=11
    r.owned={'cooker'}
    r.refresh()
    damage=r.apply_damage(0,destroyed,m.state_at(11))
    assert ('cooker' in r.destroyed)==destroyed
    assert bool(damage['rebuys'])==destroyed
    r.refresh()
    before=r.stock['meat']
    rates=r.st_rates.copy()
    r.go_away()
    cases['destroyed' if destroyed else 'intact']={'rebuy':damage['rebuys'],'meat_rate':rates['meat'],'meat_granted':r.stock['meat']-before}
assert math.isclose(cases['intact']['meat_granted'],79.2)
assert cases['intact']['meat_granted']==cases['destroyed']['meat_granted']
print(json.dumps(cases,indent=2))
print('RESULT: PASS (reproduced model behavior)')
