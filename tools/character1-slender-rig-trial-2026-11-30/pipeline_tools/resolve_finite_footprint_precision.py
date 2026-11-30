#!/usr/bin/env python3
"""Resolve only retained finite-projection arithmetic gaps at 70 decimal digits.

Input triangles are the exact float64 posed coordinates recorded in the prior
read-only annotation. Collision events/core tolerances remain untouched.
"""
import argparse
import hashlib
import json
from pathlib import Path

import mpmath as mp


def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def add(a,b):return [x+y for x,y in zip(a,b)]
def sub(a,b):return [x-y for x,y in zip(a,b)]
def scale(a,s):return [x*s for x in a]
def dot(a,b):return sum((x*y for x,y in zip(a,b)),mp.mpf(0))
def cross(a,b):return [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]


def finite(a,b):
    a=[[mp.mpf(x) for x in row] for row in a]
    b=[[mp.mpf(x) for x in row] for row in b]
    e0,e1=sub(b[1],b[0]),sub(b[2],b[0])
    n=cross(e0,e1);length=mp.sqrt(dot(n,n));assert length>0
    n=scale(n,1/length)
    g00,g01,g11=dot(e0,e0),dot(e0,e1),dot(e1,e1)
    determinant=g00*g11-g01*g01;assert determinant>0
    polygon=[]
    for i,p in enumerate(a):
        distance=dot(sub(p,b[0]),n)
        projected=sub(sub(p,b[0]),scale(n,distance))
        d0,d1=dot(projected,e0),dot(projected,e1)
        u=(g11*d0-g01*d1)/determinant
        v=(g00*d1-g01*d0)/determinant
        polygon.append([mp.mpf(int(i==j)) for j in range(3)]+[1-u-v,u,v,distance])
    for component in range(3,6):
        if not polygon:break
        result=[];previous=polygon[-1]
        for current in polygon:
            u,v=previous[component],current[component]
            if (u>=0)!=(v>=0):result.append(add(previous,scale(sub(current,previous),u/(u-v))))
            if v>=0:result.append(current)
            previous=current
        polygon=result
    if not polygon:return {'overlap':False}
    error=mp.mpf(0)
    for point in polygon:
        pa=[sum(point[k]*a[k][j] for k in range(3)) for j in range(3)]
        pb=[sum(point[k+3]*b[k][j] for k in range(3)) for j in range(3)]
        residual=sub(sub(pa,pb),scale(n,point[6]))
        error=max(error,*[abs(x) for x in residual])
    assert error<mp.mpf('1e-40')
    lo=min(p[6] for p in polygon);hi=max(p[6] for p in polygon)
    return {'overlap':True,'minimum_m':float(lo),'maximum_m':float(hi),
        'minority_side_m':float(min(abs(lo),abs(hi))) if lo<0<hi else 0.,
        'reconstruction_error_m':float(error),'reconstruction_error_decimal':mp.nstr(error,12)}


def main(args):
    mp.mp.dps=70
    digest=sha(args.report);supplied=json.loads(args.report.read_text())
    records=[]
    for item in supplied['finite_reconstruction_unclassified_events']:
        a,b=item['posed_face_positions_m']
        contexts={'a_to_b':finite(a,b),'b_to_a':finite(b,a)}
        records.append({'clip':item['clip'],'time_s':item['time_s'],'pair':item['pair'],
            'posed_face_positions_m':[a,b], 'finite_projected_footprint_70dps':contexts,
            'maximum_minority_side_m':max(c.get('minority_side_m',0.) for c in contexts.values()),
            'old_float64_context':item['finite_projected_footprint']})
    comparisons=[]
    for item in [r for r in supplied['strongest_per_clip_pair'] if r['both_directions_classified']][:40]:
        a,b=item['posed_face_positions_m']
        for direction,first,second in [('a_to_b',a,b),('b_to_a',b,a)]:
            old=item['finite_projected_footprint'][direction];new=finite(first,second)
            assert old['overlap']==new['overlap']
            delta=max((abs(old[k]-new[k]) for k in ['minimum_m','maximum_m','minority_side_m']),default=0.) if old['overlap'] else 0.
            assert delta<1e-10
            comparisons.append({'clip':item['clip'],'time_s':item['time_s'],'pair':item['pair'],
                'direction':direction,'maximum_signed_range_difference_m':delta})
    assert sha(args.report)==digest
    result={'status':'FINITE_PROJECTION_ARITHMETIC_GAPS_RESOLVED_NOT_QUALITY_APPROVAL',
        'candidate_sha256':supplied['candidate_sha256'],'input_report_sha256':digest,
        'script_sha256':sha(__file__),'mpmath_version':mp.__version__,'decimal_precision':70,
        'resolved_occurrences':len(records),'required_occurrences':supplied['finite_reconstruction_unclassified_occurrences'],
        'same_method_independent_precision_comparisons':comparisons,
        'maximum_signed_range_difference_on_80_classified_directions_m':max(c['maximum_signed_range_difference_m'] for c in comparisons),
        'maximum_resolved_minority_side_m':max(r['maximum_minority_side_m'] for r in records),
        'resolved_events':records,
        'method':'Same projected finite-triangle clipping, using 70-digit cross/dot/Gram arithmetic and exact conversions of the stored binary float64 coordinates. Reconstruction residual must be below1e-40m; no tolerance is relaxed.',
        'limits':['The original float64 report and its119 explicit reconstruction gaps remain frozen.',
            'This addendum supplies finite-footprint geometric context only; it neither removes nor adds collision events.',
            'Signed finite-footprint excursion is not volumetric penetration depth or a visible-defect verdict.',
            'No changes to collision core, source GLB, candidate, materials or animation.'],
        'quality_approval':'NOT_PROVIDED'}
    assert len(records)==result['required_occurrences']
    if args.out.exists():raise FileExistsError(args.out)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({'report':str(args.out),'sha256':sha(args.out),'resolved':len(records),
        'maximum_resolved_minority_mm':result['maximum_resolved_minority_side_m']*1000,
        'comparison_error_max_m':result['maximum_signed_range_difference_on_80_classified_directions_m']},indent=2))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('report',type=Path);parser.add_argument('--out',type=Path,required=True)
    main(parser.parse_args())
