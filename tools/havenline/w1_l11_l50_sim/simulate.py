"""World 1 design simulation, not device evidence. See README for assumptions."""
import argparse
from collections import Counter
import csv
import json
import math
from pathlib import Path
import random

ROOT = Path(__file__).resolve().parents[3]
DATA = ROOT / 'Data/levels'
PRESSURE = json.loads((ROOT/'HavenlineLevel1/levels/data/camp_pressure.json').read_text())
# T85-world1-economy-model.md, Income and Defence
HAND = dict(coal=10.9, slate=9.3, metal=8.1, crude=5, meat=5.5)
CREW = dict(wood=.45, stone=.35, meat=.20)


class Blocked(Exception):
    """An authored need has no available route."""


def require(condition, field):
    if not condition:
        raise ValueError(field)


def expand(bill, recipes, unavailable=(), stack=()):
    raw = Counter()
    seconds = 0
    for kind, n in bill.items():
        require(n >= 0, kind)
        if not n:
            continue
        if kind not in recipes:
            raw[kind] += n
            continue
        rule = recipes[kind]
        if kind in stack or rule['machine'] in unavailable or not rule['inputs']:
            raise Blocked(kind)
        inputs, wait = expand(rule['inputs'], recipes, unavailable, stack+(kind,))
        for key, units in inputs.items():
            raw[key] += units*n
        seconds += n*(wait+rule['craft_s'])
    return raw, seconds


def repair(price, lost, hp, fraction):
    return Counter({k: math.ceil(v*fraction*min(hp,lost)/hp) for k,v in price.items()})


def tower(tier):
    t = PRESSURE['towers'][tier-1]
    return .6*t['bolt_damage']/t['interval_s']


def offline(minutes, cfg, owned):
    upgrade = cfg['cap_upgrade']
    cap = upgrade['cap_h'] if upgrade['enabled'] and upgrade['item_id'] in owned else cfg['base_cap_h']
    used = min(cap*60, max(0, minutes))
    return used*cfg['active_rate_multiplier'], max(0,minutes-used)


def bank(old, cfg):
    return min(cfg['bank_goals'], old+cfg['goals_per_day'])


def can_exit(level, paid, served, prior):
    goal = level['exit_requires']
    return (goal['prior_level_complete']==prior and set(goal['paid_level_items'])==set(paid)
            and served>=goal['fulfilled_eligible_demands'])


class Run:
    def __init__(self, data, persona, seed):
        self.persona = persona
        self.plan = data['personas'][persona]
        self.rules = data['rules']
        self.off = self.rules['offline_production']
        self.daily = self.rules['daily_goals']
        self.rng = random.Random(seed)
        self.owned = {'saw_bench','quarry_drill','refinery'}
        self.stock = Counter()
        self.passive = Counter()
        for station in self.off['base_stations_bundles_per_min'].values():
            self.passive.update(station)
        self.n = self.goals = self.credit = self.left = self.time = 0
        self.gap = self.quiet()
        self.prior = 'W1-L10'
        self.prices = {}
        self.previous = None
        self.away = Counter()
        self.jumps = []

    def quiet(self):
        return self.rng.uniform(*self.rules['raid_quiet_gap_s'])

    def flag(self, field, actual, reference):
        self.row['flags'].append(dict(field=field,actual=actual,reference=reference))

    def produce(self, minutes, away):
        income = Counter({k:v*minutes*self.off['station_rate_multiplier']
                          for k,v in self.passive.items() if not away or k in self.off['kinds']})
        if not away:
            for k,part in CREW.items():
                income[k] += minutes*2.2*part*self.state['survivors']
        self.stock.update(income)
        self.row['gathered'].update(income)
        if away:
            self.away.update(income)
            self.row['offline_produced'].update(income)

    def start_session(self):
        day, i = divmod(self.n,len(self.plan['sessions']))
        hour, self.left = self.plan['sessions'][i]
        require(self.left>0,'session duration')
        start = 1440*day+60*hour
        if self.n:
            credit, excess = offline(start-self.time,self.off,self.owned)
            self.row['offline_over_cap_min'] += excess
            self.produce(credit,True)
        if i==0:
            self.goals = bank(self.goals,self.daily)
            cycle = self.plan['dailies']
            count = min(self.goals,cycle[day%len(cycle)])
            self.goals -= count
            self.credit = count*self.daily['reward_hands_on_min']
        self.n += 1
        self.time = start

    def wave(self):
        raid = self.level['raid']
        types = PRESSURE['enemy_types']
        pool = [k for k,v in types.items() if k!='alpha_wolf' and v['unlock']<=self.row['level']]
        wave = self.rng.choices(pool,[types[k]['weight'] for k in pool],
                                k=raid['raiders_incl_alphas']-raid['alphas'])
        wave += ['alpha_wolf']*raid['alphas']
        power = (tower(self.state['tower_level'])+.1*self.state['axes']+
                 .3*self.state['survivors']+1.5*self.state['truck'])
        seconds = 0
        damage = Counter()
        for k in wave:
            seconds += types[k]['hp']/power
            bite = 2.5
            while bite<seconds:
                damage['gate' if self.rng.random()<.7 else 'fence'] += types[k]['site_dmg']
                bite += self.rng.uniform(1.5,2.5)
        failed = False
        for site, limit in [('gate',raid['gate_hp']),('fence',PRESSURE['fence_hp'])]:
            lost = min(limit,damage[site])
            failed |= lost==limit
            self.row['damage'][site] += lost
            if lost==limit:
                # Probe each remaining machine chain during a hypothetical outage.
                for machine in sorted(self.owned & {v['machine'] for v in self.rules['recipes'].values()}):
                    try:
                        expand(self.level['bill_bundles'],self.rules['recipes'],{machine})
                    except Blocked as blocked:
                        self.row['outage_routes'][machine] = str(blocked)

            if site in self.prices:
                cost = repair(self.prices[site],lost,limit,self.rules['repair']['fraction'])
            else:
                # T85 repair-only gate / fence fallback, director §3.
                cost = Counter(wood=math.ceil(lost/4),stone=math.ceil(lost/12))
            self.repairs.update(cost)
            self.row['repair_cost'].update(cost)
        self.row['waves'].append(dict(enemies=wave,failed=failed,damage=damage,
                                      warning_s=self.rules['raid_warning_s']))
        self.row['failed'] += int(failed)

    def tick(self, minutes, action, kind=None):
        if self.left<=0:
            self.start_session()
        dt = min(1,minutes,self.left)
        self.time += dt
        self.left -= dt
        self.produce(dt,False)
        self.row['labor'][action] += dt
        if kind:
            gain = dt*self.rates[kind]
            self.stock[kind] += gain
            self.row['gathered'][kind] += gain
        self.gap -= dt*60
        if self.gap<=-self.rules['raid_warning_s']:
            self.wave()
            self.gap += self.quiet()+self.rules['raid_warning_s']
        return dt

    def pay(self, bill, label, service=0):
        missing = {v['machine'] for v in self.rules['recipes'].values()}-self.owned
        raw, craft = expand(bill,self.rules['recipes'],missing)
        for k,n in raw.items():
            if self.rates.get(k,0)<=0:
                raise Blocked(k)
            while n-self.stock[k]>1e-8:
                if self.left<=0:
                    self.start_session()
                    continue
                minutes = (n-self.stock[k])/self.rates[k]
                if self.credit:
                    used = min(self.credit,minutes)
                    self.credit -= used
                    self.row['daily_min'] += used
                    self.stock[k] += used*self.rates[k]
                    self.row['gathered'][k] += used*self.rates[k]
                else:
                    self.tick(minutes,k,k)
            used = min(self.away[k],n)
            self.away[k] -= used
            self.row['offline_used'][k] += used
            self.stock[k] = max(0,self.stock[k]-n)
            self.row['spent'][k] += n
        wait = (service+craft)/60
        while wait>0:
            wait -= self.tick(wait,label)

    def play(self, level):
        self.level = level
        self.state = level['start_state'].copy()
        number = level['local_level']
        self.rates = dict(level['hand_bundles_per_min'])
        for k,v in HAND.items():
            if k in ('crude','meat') or k in self.owned or k in level['unlocks']:
                self.rates[k] = v*level['truck_gather_multiplier']
        self.repairs = Counter()
        start = self.stock.copy()
        sessions = self.n-int(self.left>0)
        row = self.row = dict(persona=self.persona,level=number,served=0,
            waves=[],outage_routes={},failed=0,paid=[],flags=[],daily_min=0,offline_over_cap_min=0,
            target=level['pacing']['typical_active_min_p50'],minutes=level['minutes'],
            pacing=level['pacing'],exit=False,skips=0)
        for k in ('spent','gathered','labor','damage','repair_cost','offline_used','offline_produced'):
            row[k] = Counter()
        policy = self.rules['demand_policy']
        items = level['items']
        demands = level['customer_demands']
        require(sum((Counter(i['bill']) for i in items),Counter())==Counter(level['bill_bundles']), 'bill total')
        due = 0
        effects = {x['id']:x['effect'] for x in level['new_content']}
        try:
            for index,item in enumerate(items,1):
                key = item['id']
                require(key not in row['paid'],'duplicate receipt '+key)
                self.pay(item['bill'],'craft')
                row['paid'].append(key)
                self.owned.add(key)
                self.passive.update(effects.get(key,{}).get('station',{}))
                if key.startswith('fence_segment'):
                    self.prices['fence'] = item['bill']
                if key=='snow_truck':
                    self.state['truck'] = True
                if key=='survivor_recruit':
                    self.state['survivors'] += 1
                if key.startswith('tower_L'):
                    self.state['tower_level'] = level['end_state']['tower_level']
                if key.startswith('orbit_upgrade'):
                    self.state['axes'] = level['end_state']['axes']
                while row['served']<index*demands//len(items):
                    eligible = [k for k in level['demand_types'] if
                        policy['types'][k]['machine'] in {'saw','drill','cooker'}|self.owned
                        and (k not in ('contract','caravan') or
                             {'contract':'contract_board','caravan':'caravan_post'}[k] in self.owned)]
                    if not eligible:
                        raise Blocked('demands')
                    kind = policy['types'][eligible[row['served']%len(eligible)]]
                    size = level['order_sizes_frozen'][row['served']]
                    due += policy['arrival_s']*(policy['lane_arrival_multiplier']
                            if policy['lane_item_id'] in self.owned else 1)/60
                    while due>sum(row['labor'].values())+1e-8:
                        self.tick(due-sum(row['labor'].values()),'arrival')
                    self.pay({kind['raw']:math.ceil(size*kind['mult'])},'service',
                             policy['service_base_s']+size*policy['service_per_good_s'])
                    row['served'] += 1
                while self.repairs:
                    repair_bill,self.repairs = +self.repairs,Counter()
                    self.pay(repair_bill,'repair')
            row['exit'] = can_exit(level,row['paid'],row['served'],self.prior)
            require(row['exit'], level['level_key']+' exit')
            self.prior = level['level_key']
            self.owned.update(level['unlocks'])
        except Blocked as error:
            self.flag('stall',str(error),'reachable producer')
        for k,v in self.stock.items():
            require(v>=0 and abs(start[k]+row['gathered'][k]-row['spent'][k]-v)<1e-6,'stock '+k)
        active = sum(row['labor'].values())
        raids = len(row['waves'])
        row.update(active=active,calendar_day=self.time/1440,sessions=self.n-sessions,
                   missed=demands-row['served'],raids=raids,repelled=raids-row['failed'],
                   stock=self.stock.copy(),bottleneck=max(row['labor'],key=row['labor'].get,default='blocked'),
                   raid_remaining_s=self.gap,delta=active-row['target'])
        if abs(row['delta'])>2:
            self.flag('active vs typical',active,row['target'])
        if self.previous:
            prev = self.previous
            self.jumps.append(active/prev['active']-1)
            if len(self.jumps)>=5 and sum(self.jumps[-5:])/5>.071:
                self.flag('rolling five changes',sum(self.jumps[-5:])/5,.071)
            if active>prev['active']*1.12 or active<prev['active']-max(5,.03*prev['active']):
                self.flag('active jump',active,prev['active'])
            if row['failed']/max(1,raids)>prev['failed']/max(1,prev['raids']):
                self.flag('failure share increase',row['failed']/raids,prev['failed']/max(1,prev['raids']))
        if row['offline_over_cap_min']:
            self.flag('idle minutes past cap',row['offline_over_cap_min'],0)
        burden = sum(row['repair_cost'].values())/level['bill_total_bundles']
        if burden>.15:
            self.flag('repair share',burden,.15)
        self.previous = row
        return row


def calibrate(data):
    levels = json.loads((DATA/'world1_l01_l10.json').read_text())['levels']
    policy = data['rules']['demand_policy']
    result = []
    with (DATA/'t85_rev7_w1_l01_l50.csv').open() as stream:
        for ref,l in zip(csv.DictReader(stream),levels):
            raw,sec = expand(l['bill_bundles'],data['rules']['recipes'])
            rates = dict(HAND,wood=float(ref['Hand wood b/min']),stone=float(ref['Hand stone b/min']))
            sec += sum(policy['service_base_s']+size*policy['service_per_good_s']
                       for size in l['order_sizes_frozen'])
            minutes = sum(n/rates[k] for k,n in raw.items())+sec/60
            p50,p90 = float(ref['p50 min']),float(ref['p90 min'])
            result.append(dict(level=l['local_level'],model=minutes,p50=p50,p90=p90,
                               error50=minutes-p50,error90=minutes-p90))
    return result


def simulate(d, names, seed, start=11, end=50):
    levels = d['levels']
    totals = dict(levels=len(levels),items=sum(len(l['items']) for l in levels),
                  new_content=sum(len(l['new_content']) for l in levels),
                  demands=sum(l['customer_demands'] for l in levels),
                  displayed_bundles=sum(l['bill_total_bundles'] for l in levels),
                  p50_sum_min=round(sum(l['minutes']['p50'] for l in levels),1))
    for k,v in totals.items():
        require(v==d['totals_l11_l50'][k],k)
    rows = []
    for name in names:
        run = Run(d,name,seed)
        for l in levels:
            require(l['acceptance_test']['level_key']==l['level_key'],'acceptance key')
            if l['local_level']>end:
                break
            row = run.play(l)
            if row['outage_routes']:
                run.flag('conditional outage dependencies',row['outage_routes'],'repair before use')
            if row['level']>=start or not row['exit']:
                rows.append(row)
            if not row['exit']:
                break
    return dict(scope='Design simulation, not device evidence',seed=seed,totals=totals,
                calibration=calibrate(d),levels=rows)


def write(result,folder):
    folder.mkdir(parents=True,exist_ok=True)
    (folder/'report.json').write_text(json.dumps(result,sort_keys=True,indent=2)+'\n')
    for key in ('calibration','levels'):
        with (folder/(key+'.csv')).open('w') as f:
            writer = csv.DictWriter(f,fieldnames=result[key][0].keys())
            writer.writeheader()
            for row in result[key]:
                writer.writerow({k:json.dumps(v,sort_keys=True) if isinstance(v,(dict,list)) else v
                                 for k,v in row.items()})
    lines = ['# '+result['scope'],'','|Level|Model|p50 error|p90 error|','|---|---|---|---|']
    for r in result['calibration']:
        lines.append('|{level}|{model:.2f}|{error50:+.2f}|{error90:+.2f}|'.format(**r))
    lines += ['','|Persona|Level|Active|Typical|Day|Sessions|Served|Missed|Raids|Lost|Limit|',
              '|---|---|---|---|---|---|---|---|---|---|---|']
    flags = ['','|Persona|Level|Field|Observed|Reference|','|---|---|---|---|---|']
    for r in result['levels']:
        lines.append('|{persona}|{level}|{active:.2f}|{target}|{calendar_day:.2f}|{sessions}|{served}|{missed}|{raids}|{failed}|{bottleneck}|'.format(**r))
        for f in r['flags']:
            flags.append('|{persona}|{level}|{field}|{actual}|{reference}|'.format(**r,**f))
    (folder/'summary.md').write_text('\n'.join(lines+flags)+'\n')


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data',type=Path,default=DATA/'world1_l11_l50.json')
    parser.add_argument('--persona')
    parser.add_argument('--start',type=int,default=11)
    parser.add_argument('--end',type=int,default=50)
    parser.add_argument('--seed',type=int)
    parser.add_argument('--out',type=Path,required=True)
    parser.add_argument('--check',action='store_true')
    args = parser.parse_args()
    source = json.loads(args.data.read_text())
    require(11<=args.start<=args.end<=50,'level range')
    seed = source['levels'][0]['raid']['test_fixture']['seed'] if args.seed is None else args.seed
    options = source,[args.persona] if args.persona else source['personas'],seed,args.start,args.end
    result = simulate(*options)
    if args.check:
        require(result==simulate(*options),'seed replay')
    write(result,args.out)
    print(len(result['levels']),'rows')
