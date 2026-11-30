#!/usr/bin/env python3
"""Read retained dense-scan contacts and add finite-footprint hand context.

This is not another surface scan. It replays only the vertices of recorded
hand-contact triangles and retains every recorded event in a frozen receipt
snapshot. A finite excursion is context, not penetration depth or approval.
"""
import os
for key in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS', 'MKL_NUM_THREADS'):
    os.environ[key] = '1'
import argparse
import ast
import gzip
import hashlib
import json
from pathlib import Path
import sys
import time

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE))
from measure_cap_boundary_normals import DataGLB


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def read(path):
    if str(path).endswith('.gz'):
        with gzip.open(path, 'rt') as stream:
            return json.load(stream)
    return json.loads(Path(path).read_text())


def finite_helper():
    path = ROOT / 'critic_evidence/rig_v05/review_pip_volume.py'
    function = [n for n in ast.parse(path.read_text()).body if isinstance(n,ast.FunctionDef) and n.name=='finite']
    assert len(function) == 1
    namespace = {'np':np}
    exec(compile(ast.Module(body=function,type_ignores=[]),'pinned_finite_context','exec'),namespace)
    return namespace['finite'], path


def compact_skin(model, animation, seconds, rows):
    matrices = model.globals(animation, seconds)[model.skin['joints']] @ model.ibm
    blended = np.einsum('vk,vkij->vij', model.weights[rows], matrices[model.joints[rows]])
    return np.einsum('vij,vj->vi', blended[:,:3,:3], model.pos[rows]) + blended[:,:3,3]


def main(args):
    output = args.out.resolve()
    if output.exists():
        raise FileExistsError(output)
    finite, helper_path = finite_helper()
    model = DataGLB(args.glb)
    overlay = np.load(args.overlay, allow_pickle=False)
    hand_rows = overlay['accessor_row_mask'].astype(bool)
    assert hand_rows.shape == (len(model.pos),)
    hand_faces = hand_rows[model.faces].any(axis=1)
    clip_names = {a['name']:i for i,a in enumerate(model.j['animations'])}
    inputs = {str(p.resolve()):sha(p) for p in [args.glb,args.overlay,helper_path,Path(__file__),HERE/'deps/render_glb.py']}
    plan = read(args.scan/'plan.json')
    receipts = [(p,read(p)) for p in sorted((args.scan/'poses').glob('clip_*/*.receipt.json'))]
    snapshot = []
    events_out = []
    strongest = {}
    unclassified = []
    count_by_clip = {}
    start = time.monotonic()
    max_reconstruction = 0.0
    full_pose_crosschecks = []
    witness_reconstruction_observations = []
    skin_names = [model.j['nodes'][n]['name'] for n in model.skin['joints']]
    source_events = read(args.scan/'poses/rest_source.contacts.json.gz')['events']
    source_pairs = {(e['face_a'],e['face_b']) for e in source_events}
    for serial,(path,receipt) in enumerate(receipts):
        task = receipt['task']; clip = task['clip']; seconds = task['time_s']
        assert task['animation_index'] == clip_names[clip]
        contact_path = path.with_name(path.name.replace('.receipt.json','.contacts.json.gz'))
        assert sha(contact_path) == receipt['files']['contacts']
        contacts = read(contact_path)['events']
        selected = [e for e in contacts if hand_faces[e['face_a']] or hand_faces[e['face_b']]]
        count_by_clip.setdefault(clip,{'receipt_count':0,'event_occurrences':0})
        count_by_clip[clip]['receipt_count'] += 1
        count_by_clip[clip]['event_occurrences'] += len(selected)
        snapshot.append({'path':str(path.relative_to(args.scan)), 'sha256':sha(path),
                         'task':task,'contacts_sha256':receipt['files']['contacts']})
        if not selected:
            continue
        used_faces = np.unique([[e['face_a'],e['face_b']] for e in selected])
        rows = np.unique(model.faces[used_faces])
        posed = compact_skin(model, clip_names[clip], seconds, rows)
        full_pose_crosschecked = False
        local_index = np.full(len(model.pos),-1,np.int32); local_index[rows] = np.arange(len(rows))
        for event in selected:
            pair = (event['face_a'],event['face_b'])
            face_rows = model.faces[list(pair)]
            a,b = posed[local_index[face_rows]]
            error = 0.0
            for witness in event['witnesses']:
                point = np.asarray(witness['position_m'])
                error = max(error,float(np.max(np.abs(np.asarray(witness['barycentric_a'])@a-point))),
                                  float(np.max(np.abs(np.asarray(witness['barycentric_b'])@b-point))))
            if error >= 1e-10:
                # Core coplanar/point tolerances and poorly conditioned tiny
                # triangles can produce barycentric witnesses that are not
                # exact finite-face points. Keep that observation separate
                # from pose evaluation. Verify this compact evaluator directly
                # against the full pinned pose before retaining such a case.
                if not full_pose_crosschecked:
                    full = model.pose(clip_names[clip],seconds)[0]
                    delta = float(np.max(np.abs(full[rows]-posed)))
                    assert delta < 1e-12, 'Compact evaluator differs from pinned full pose'
                    full_pose_crosschecks.append({'clip':clip,'time_s':seconds,'maximum_difference_m':delta})
                    full_pose_crosschecked = True
                witness_reconstruction_observations.append({'clip':clip,'time_s':seconds,
                    'pair':list(pair),'kind':event['kind'],'maximum_barycentric_witness_error_m':error})
            max_reconstruction = max(max_reconstruction,error)
            context = {}
            for direction,first,second in [('a_to_b',a,b),('b_to_a',b,a)]:
                try:
                    context[direction] = finite(first,second)
                except AssertionError:
                    # Retain ill-conditioned finite-footprint cases explicitly.
                    # The original collision event is still classified by the
                    # unchanged narrowphase; no helper tolerance is weakened.
                    sides = np.stack([second[1]-second[0],second[2]-second[0]],axis=1)
                    context[direction] = {'status':'UNCLASSIFIED_FINITE_RECONSTRUCTION_ASSERTION',
                        'projected_basis_condition_number':float(np.linalg.cond(sides)),
                        'face_area_m2':float(np.linalg.norm(np.cross(sides[:,0],sides[:,1]))/2)}
            extent = max(c.get('minority_side_m',0.) for c in context.values())
            complete = not any(c.get('status','').startswith('UNCLASSIFIED') for c in context.values())
            record = {'clip':clip,'time_s':seconds,'sample_index':task['sample_index'],
                'pair':list(pair),'kind':event['kind'],
                'intersection_length_m':event['intersection_length_m'],
                'coplanar_overlap_area_m2':event['coplanar_overlap_area_m2'],
                'maximum_minority_side_m':extent,'finite_projected_footprint':context,
                'both_directions_classified':complete,
                'same_pair_in_source_rest':pair in source_pairs,
                'both_faces_touch_hand_mask':bool(hand_faces[pair[0]] and hand_faces[pair[1]]),
                'barycentric_replay_error_m':error}
            events_out.append(record)
            if not complete:
                unclassified.append(dict(record,posed_face_positions_m=[a.tolist(),b.tolist()],
                    rest_face_positions_m=model.pos[face_rows].astype(float).tolist()))
            key = (clip,*pair)
            previous = strongest.get(key)
            if previous is None or (extent,event['intersection_length_m']) > (previous['maximum_minority_side_m'],previous['intersection_length_m']):
                record = dict(record)
                record['event'] = event
                record['rest_face_positions_m'] = model.pos[face_rows].astype(float).tolist()
                record['posed_face_positions_m'] = [a.tolist(),b.tolist()]
                record['skin'] = [{'face':int(face),'vertices':[{'row':int(row),'weights':{
                    skin_names[int(j)]:float(w) for j,w in zip(model.joints[row],model.weights[row]) if w>0}}
                    for row in model.faces[face]]} for face in pair]
                strongest[key] = record
        if serial % 250 == 0:
            print(json.dumps({'processed_receipts':serial+1,'snapshot_receipts':len(receipts),'hand_event_occurrences':len(events_out),'elapsed_s':time.monotonic()-start}),flush=True)
    assert all(sha(path)==digest for path,digest in inputs.items())
    for path,receipt in receipts:
        assert read(path) == receipt
    ranked = sorted(strongest.values(),key=lambda r:(r['maximum_minority_side_m'],r['intersection_length_m']),reverse=True)
    complete_summary = args.scan/'summary.json'
    report = {'status':'RECORDED_HAND_CONTACT_FINITE_CONTEXT_NOT_QUALITY_APPROVAL',
        'candidate_sha256':sha(args.glb),'input_sha256':inputs,
        'scan_identity':receipts[0][1]['identity'] if receipts else None,
        'snapshot_receipt_count':len(receipts),'complete_scan_summary_present':complete_summary.exists(),
        'receipt_counts_and_hand_events':count_by_clip,'hand_accessor_rows':int(hand_rows.sum()),
        'triangles_touching_hand_mask':int(hand_faces.sum()),'hand_event_occurrences':len(events_out),
        'unique_clip_pair_count':len(strongest),'barycentric_replay_error_max_m':max_reconstruction,
        'compact_vs_full_pose_crosschecks':full_pose_crosschecks,
        'stored_witness_reconstruction_over_0_1nm':witness_reconstruction_observations,
        'maximum_minority_side_m':max((r['maximum_minority_side_m'] for r in ranked),default=0.0),
        'finite_reconstruction_unclassified_occurrences':len(unclassified),
        'finite_reconstruction_unclassified_events':unclassified,
        'strongest_per_clip_pair':ranked,
        'limits':['Every retained hand-contact occurrence in this immutable receipt snapshot is annotated; no new broadphase or collision scan is run.',
                  'The signed range over each orthogonally projected finite triangular footprint is not volumetric penetration depth.',
                  'The minority-side extent is geometric context, not a visible-defect or severity score.',
                  'Source-rest pair membership is attribution, not a harmless-contact classification.',
                  'Any finite-helper reconstruction assertion is retained as unclassified; the largest classified extent is not an upper bound on those unresolved directions.',
                  'Only a completed full-scan summary establishes final all-clips sampling coverage.'],
        'quality_approval':'NOT_PROVIDED'}
    output.mkdir(parents=True)
    for name,data in [('all-hand-event-contexts.json.gz',events_out),('receipt-snapshot.json.gz',snapshot)]:
        with gzip.GzipFile(filename=str(output/name),mode='wb',mtime=0) as stream:
            stream.write(json.dumps(data,separators=(',',':'),allow_nan=False).encode())
    report['output_sha256'] = {n:sha(output/n) for n in ['all-hand-event-contexts.json.gz','receipt-snapshot.json.gz']}
    (output/'report.json').write_text(json.dumps(report,indent=2,allow_nan=False)+'\n')
    print(json.dumps({'report':str(output/'report.json'),'sha256':sha(output/'report.json'),
        'receipt_count':len(receipts),'event_count':len(events_out),
        'top10':[{'clip':r['clip'],'time_s':r['time_s'],'pair':r['pair'],'minority_mm':r['maximum_minority_side_m']*1000} for r in ranked[:10]]},indent=2),flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--glb',type=Path,required=True)
    parser.add_argument('--scan',type=Path,required=True)
    parser.add_argument('--overlay',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    main(parser.parse_args())
