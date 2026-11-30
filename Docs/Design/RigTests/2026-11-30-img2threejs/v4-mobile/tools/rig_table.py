import json,sys
names=sys.argv[1].split(','); files=sys.argv[2].split(',')
R=[json.load(open(f)) for f in files]
rows=[]
hdr='| pose | metric | '+' | '.join(names)+' |'; print(hdr); print('|'+'---|'*(len(names)+2))
for p in ['rest','spread','curl','fist','grip','indexcurl','alternate']:
    for lab,fn in [('hand p99 stretch L/R',lambda r,s:r['hand']['p99_stretch']),('hand max stretch L/R',lambda r,s:r['hand']['max_stretch']),('knuckle-band p99 L/R',lambda r,s:r['knuckle_band']['p99_stretch']),('tri self-intersections L/R',lambda r,s:r['tri_intersections'])]:
        print(f'| {p} | {lab} | '+' | '.join(f"{fn(x['poses'][p]['Left'],'L')} / {fn(x['poses'][p]['Right'],'R')}" for x in R)+' |')
    print(f'| {p} | tear mm | '+' | '.join(str(x['poses'][p]['tear_mm']) for x in R)+' |')
print('| grip | handle penetration mm L/R | '+' | '.join(f"{x['poses']['grip']['Left']['handle_pen_max_mm']} / {x['poses']['grip']['Right']['handle_pen_max_mm']}" for x in R)+' |')
print('| isolation | worst neighbour p95 mm | '+' | '.join(str(max(v['worst_neighbour_p95_mm'] for v in x['finger_isolation'].values())) for x in R)+' |')
