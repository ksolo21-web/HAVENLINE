import json,sys
b=json.load(open(sys.argv[1])); a=json.load(open(sys.argv[2]))
for p in b['poses']:
    for s in ['Left','Right']:
        B=b['poses'][p][s]; A=a['poses'][p][s]
        print(f"{p:9s}{s[0]} hand p99 {B['hand']['p99_stretch']:.2f}->{A['hand']['p99_stretch']:.2f} max {B['hand']['max_stretch']:.1f}->{A['hand']['max_stretch']:.1f} >1.5 {B['hand']['edges_gt1p5']}->{A['hand']['edges_gt1p5']} | kb p99 {B['knuckle_band']['p99_stretch']:.2f}->{A['knuckle_band']['p99_stretch']:.2f} max {B['knuckle_band']['max_stretch']:.1f}->{A['knuckle_band']['max_stretch']:.1f} | tri {B['tri_intersections']}->{A['tri_intersections']} pen {B.get('handle_pen_max_mm','')}->{A.get('handle_pen_max_mm','')}")
    print('   tear',b['poses'][p]['tear_mm'],a['poses'][p]['tear_mm'])
print('iso worst', max(v['worst_neighbour_p95_mm'] for v in b['finger_isolation'].values()), max(v['worst_neighbour_p95_mm'] for v in a['finger_isolation'].values()))
