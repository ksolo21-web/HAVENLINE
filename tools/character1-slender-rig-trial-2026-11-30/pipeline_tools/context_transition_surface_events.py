#!/usr/bin/env python3
"""Read-only finite-footprint comparison of retained transitions vs cycle events."""
import os
for name in ('OMP_NUM_THREADS','OPENBLAS_NUM_THREADS','MKL_NUM_THREADS'):os.environ[name]='1'
import argparse
from collections import Counter
import gzip
import hashlib
import json
from pathlib import Path
import sys

import mpmath as mp
import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
sys.path.insert(0,str(HERE))
from measure_cap_boundary_normals import DataGLB
from annotate_dense_hand_contacts import finite_helper, compact_skin
from resolve_finite_footprint_precision import finite as precise_finite


def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def read(p):
    if str(p).endswith('.gz'):
        with gzip.open(p,'rt') as stream:return json.load(stream)
    return json.loads(Path(p).read_text())


def main(args):
    for field in ['glb','dense','transitions','out']:
        setattr(args,field,getattr(args,field).resolve())
    if args.out.exists():raise FileExistsError(args.out)
    mp.mp.dps=70
    finite,helper=finite_helper()
    model=DataGLB(args.glb)
    scan=args.transitions/'surface_scan'
    identity=read(scan/'identity.json');dense_summary=read(args.dense/'summary.json')
    assert sha(args.glb)==identity['candidate_sha256']==dense_summary['candidate_sha256']
    assert dense_summary['completed_poses']==dense_summary['required_poses']==4239
    source_pairs={(e['face_a'],e['face_b']) for e in read(args.dense/'poses/rest_source.contacts.json.gz')['events']}
    cycle_pair_set={tuple(p) for clip in dense_summary['clips'] for p in clip['distinct_event_pairs']}
    names=[model.j['nodes'][n]['name'] for n in model.skin['joints']]
    inputs={str(p.resolve()):sha(p) for p in [args.glb,scan/'identity.json',scan/'summary.json',args.dense/'summary.json',
        helper,Path(__file__),HERE/'resolve_finite_footprint_precision.py']}
    precise_uses=[]
    def context(a,b,label):
        results={}
        for direction,first,second in [('a_to_b',a,b),('b_to_a',b,a)]:
            try:results[direction]=finite(first,second)
            except AssertionError:
                results[direction]=precise_finite(first.tolist(),second.tolist())
                precise_uses.append(dict(label,direction=direction))
        return results,max(v.get('minority_side_m',0.) for v in results.values())
    def record(event,positions,label):
        pair=(event['face_a'],event['face_b']);a,b=positions
        ctx,extent=context(a,b,label)
        return dict(label,pair=list(pair),kind=event['kind'],
            intersection_length_m=event['intersection_length_m'],coplanar_area_m2=event['coplanar_overlap_area_m2'],
            finite_projected_footprint=ctx,maximum_minority_side_m=extent,
            same_pair_in_source_rest=pair in source_pairs,posed_face_positions_m=[a.tolist(),b.tolist()])
    rawmanifest=read(args.transitions/'raw/manifest.json')
    records=[];trans_max={};trans_max_segment={};trans_max_area={};receipts=[]
    for case in rawmanifest['cases']:
        path=args.transitions/'raw'/case['directory']/case['arrayFile']
        assert sha(path)==case['arraySha256'];inputs[str(path.resolve())]=case['arraySha256']
        with np.load(path,allow_pickle=False) as archive:
            positions=archive['positions'];times=archive['elapsed_times']
        for index,seconds in enumerate(times):
            base=scan/'poses'/f"{case['directory']}_{index:04d}"
            receipt_path=base.with_suffix('.receipt.json');receipt=read(receipt_path)
            assert receipt['identity']==identity['identity']
            assert receipt['task']['index']==index and receipt['task']['elapsed_s']==float(seconds)
            contacts=base.with_suffix('.contacts.json.gz')
            assert sha(contacts)==receipt['files']['contacts']
            receipts.append({'path':str(receipt_path.relative_to(ROOT)),'sha256':sha(receipt_path)})
            for event in read(contacts)['events']:
                pair=(event['face_a'],event['face_b'])
                label={'case':case['directory'],'sample_index':index,'elapsed_s':float(seconds)}
                row=record(event,positions[index,model.faces[list(pair)]],label)
                records.append(row)
                key=(case['directory'],*pair)
                if key not in trans_max or row['maximum_minority_side_m']>trans_max[key]['maximum_minority_side_m']:trans_max[key]=row
                if pair not in trans_max_segment or row['intersection_length_m']>trans_max_segment[pair]['intersection_length_m']:trans_max_segment[pair]=row
                if pair not in trans_max_area or row['coplanar_area_m2']>trans_max_area[pair]['coplanar_area_m2']:trans_max_area[pair]=row
        del positions
    relevant={tuple(r['pair']) for r in records}
    print(json.dumps({'transition_poses':len(receipts),'event_occurrences':len(records),'distinct_pairs':len(relevant),
        'pairs_absent_from_cycles':[list(p) for p in sorted(relevant-cycle_pair_set)]}),flush=True)
    cycle_max={};cycle_max_segment={};cycle_max_area={};cycle_receipt_count=0;cycle_event_count=0
    for receipt_path in sorted((args.dense/'poses').glob('clip_*/*.receipt.json')):
        receipt=read(receipt_path);task=receipt['task']
        assert receipt['identity']==dense_summary['identity']
        contacts=receipt_path.with_name(receipt_path.name.replace('.receipt.json','.contacts.json.gz'))
        assert sha(contacts)==receipt['files']['contacts']
        selected=[e for e in read(contacts)['events'] if (e['face_a'],e['face_b']) in relevant]
        cycle_receipt_count+=1
        if not selected:continue
        used_faces=np.unique([[e['face_a'],e['face_b']] for e in selected])
        rows=np.unique(model.faces[used_faces]);positions=compact_skin(model,task['animation_index'],task['time_s'],rows)
        inverse=np.full(len(model.pos),-1,np.int32);inverse[rows]=np.arange(len(rows))
        for event in selected:
            pair=(event['face_a'],event['face_b']);a,b=positions[inverse[model.faces[list(pair)]]]
            label={'clip':task['clip'],'sample_index':task['sample_index'],'time_s':task['time_s']}
            row=record(event,[a,b],label);cycle_event_count+=1
            if pair not in cycle_max or row['maximum_minority_side_m']>cycle_max[pair]['maximum_minority_side_m']:cycle_max[pair]=row
            if pair not in cycle_max_segment or row['intersection_length_m']>cycle_max_segment[pair]['intersection_length_m']:cycle_max_segment[pair]=row
            if pair not in cycle_max_area or row['coplanar_area_m2']>cycle_max_area[pair]['coplanar_area_m2']:cycle_max_area[pair]=row
        if cycle_receipt_count%500==0:print(json.dumps({'cycle_receipts':cycle_receipt_count,'relevant_cycle_event_occurrences':cycle_event_count}),flush=True)
    comparisons=[]
    for pair in sorted(relevant):
        transitions=[r for key,r in trans_max.items() if tuple(r['pair'])==pair]
        worst=max(transitions,key=lambda r:r['maximum_minority_side_m'])
        mass=Counter()
        for row in model.faces[list(pair)].reshape(-1):
            mass.update({names[int(j)]:float(w) for j,w in zip(model.joints[row],model.weights[row]) if w>0})
        rest=model.pos[model.faces[list(pair)]].astype(float)
        exact_shared=sum(any(np.array_equal(p,q) for q in rest[1]) for p in rest[0])
        comparisons.append({'pair':list(pair),'source_rest_pair':pair in source_pairs,
            'pair_seen_in_dense_cycles':pair in cycle_pair_set,
            'dominant_rest_skin_weights_summed_over_six_corners':mass.most_common(8),
            'rest_face_positions_m':rest.tolist(),'source_shared_exact_corner_count':exact_shared,
            'strongest_transition_by_finite_extent':worst,'strongest_cycle_by_finite_extent':cycle_max.get(pair),
            'transition_minus_cycle_maximum_minority_side_m':worst['maximum_minority_side_m']-cycle_max[pair]['maximum_minority_side_m'] if pair in cycle_max else None,
            'transition_minus_cycle_maximum_intersection_segment_m':trans_max_segment[pair]['intersection_length_m']-cycle_max_segment[pair]['intersection_length_m'] if pair in cycle_max_segment else None,
            'transition_minus_cycle_maximum_coplanar_area_m2':trans_max_area[pair]['coplanar_area_m2']-cycle_max_area[pair]['coplanar_area_m2'] if pair in cycle_max_area else None,
            'all_transition_case_maxima':transitions})
    comparisons.sort(key=lambda r:r['strongest_transition_by_finite_extent']['maximum_minority_side_m'],reverse=True)
    assert cycle_receipt_count==4239 and len(receipts)==156
    assert all(sha(path)==digest for path,digest in inputs.items())
    args.out.mkdir(parents=True)
    with gzip.GzipFile(filename=str(args.out/'all-transition-event-contexts.json.gz'),mode='wb',mtime=0) as stream:
        stream.write(json.dumps(records,separators=(',',':'),allow_nan=False).encode())
    report={'status':'TRANSITION_VS_CYCLE_FINITE_CONTEXT_NOT_QUALITY_APPROVAL',
        'candidate_sha256':sha(args.glb),'inputs_sha256':inputs,'transition_pose_receipts':receipts,
        'transition_pose_count':len(receipts),'transition_event_occurrences':len(records),
        'cycle_pose_count':cycle_receipt_count,'relevant_cycle_event_occurrences':cycle_event_count,
        'pairs_absent_from_every_exported_cycle_record':[list(p) for p in sorted(relevant-cycle_pair_set)],
        'unique_transition_pair_count':len(relevant),'source_rest_pair_count':len(source_pairs),
        'precise_fallback_directions':precise_uses,'pair_comparisons':comparisons,
        'events_sha256':sha(args.out/'all-transition-event-contexts.json.gz'),
        'limits':['Only the four declared saved raw transition cases and their recorded events; no new collision scan or arbitrary-mixer claim.',
            'Grounding is a common world-Y translation with a separate frozen proof, so these relative-surface results apply to the saved grounded counterparts.',
            'Pair identity is not physical-region novelty or a harmless-contact classification.',
            'Finite projected-footprint signed excursion and intersection length are geometric context, not volumetric penetration depth.',
            'Comparison is against each literal pair across all recorded cycle samples, not a universal all-pose geometric bound.',
            'No practical/visual or whole-rig approval is supplied.'],
        'quality_approval':'NOT_PROVIDED'}
    (args.out/'report.json').write_text(json.dumps(report,indent=2,allow_nan=False)+'\n')
    print(json.dumps({'report':str(args.out/'report.json'),'sha256':sha(args.out/'report.json'),
        'missing_pairs':report['pairs_absent_from_every_exported_cycle_record'],
        'top10':[{'pair':r['pair'],'case':r['strongest_transition_by_finite_extent']['case'],
            'elapsed_s':r['strongest_transition_by_finite_extent']['elapsed_s'],
            'extent_mm':r['strongest_transition_by_finite_extent']['maximum_minority_side_m']*1000,
            'cycle_difference_mm':r['transition_minus_cycle_maximum_minority_side_m']*1000 if r['transition_minus_cycle_maximum_minority_side_m'] is not None else None} for r in comparisons[:10]]},indent=2),flush=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--glb',type=Path,required=True);parser.add_argument('--dense',type=Path,required=True)
    parser.add_argument('--transitions',type=Path,required=True);parser.add_argument('--out',type=Path,required=True)
    main(parser.parse_args())
