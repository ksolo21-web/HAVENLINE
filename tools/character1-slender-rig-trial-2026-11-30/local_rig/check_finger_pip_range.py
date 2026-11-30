#!/usr/bin/env python3
"""Bounded regression screen for named PIP helpers with preserved finger TRS.

This does not replace dense final-GLB motion review. It compares the same
original non-opposition poses and new functional endpoints on two frozen skins.
"""
from pathlib import Path
import argparse
import gzip
import json
import time
import numpy as np
from fit_finger_pip_volume import ROOT, HandSkin, skin, sha, write, C, FIST


def inventory(study):
    keys = set()
    for i in range(10):
        keys.update(('FingerProbe', round(.2+.6*i+.6*u, 6)) for u in [.25, .5, .75])
    keys.update(('FingerProbe', t) for t in [0., 6.75, 7.1, 7.45, 8.])
    for start, end in [(.2, 1.6), (1.8, 3.6), (3.8, 5.), (7.6, 9.2)]:
        keys.update(('HandRanges', round(start+(end-start)*u, 6)) for u in [0., .25, .5, .75, 1.])
    keys.update(('HandRanges', t) for t in [0., 9.4])
    rows = []
    for clip, t in sorted(keys):
        world = study.trial.mixer.matrices(*study.trial.mixer.sample_local(clip, t))[1]
        rows.append((f'{clip}-{t:.6f}', world, {'clip': clip, 'time_s': t}))
    b = ROOT/'evidence/rig_v05/functional_thumb_opposition'
    for name, path in [('functional_index_L', b/'endpoints_v02/L_index/virtual_endpoint.npz'),
                       ('functional_index_R', b/'endpoints_v02/R_index/virtual_endpoint.npz'),
                       ('functional_thumb_over_fist', FIST)]:
        with np.load(path) as z: world = z['global_matrices'].copy()
        rows.append((name, world, {'pose_input': str(path.relative_to(ROOT)), 'pose_sha256': sha(path)}))
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--baseline', type=Path, required=True)
    parser.add_argument('--proposal', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    out = args.out.resolve(); out.mkdir(parents=True, exist_ok=True)
    if (out/'report.json').exists() or (out/'report.partial.json').exists(): raise FileExistsError(out)
    base = HandSkin(args.baseline.resolve()); prop = HandSkin(args.proposal.resolve())
    all_names = prop.names
    prior = np.pad(base.dense, ((0, 0), (0, len(all_names)-len(base.names))))
    changed = np.any(prop.dense != prior, axis=1)
    selected_faces = changed[prop.model.faces].any(1)
    assert np.array_equal(base.model.pos, prop.model.pos) and np.array_equal(base.model.faces, prop.model.faces)
    files = [base.weight_path, base.contract_path, prop.weight_path, prop.contract_path]
    hashes = {str(p.relative_to(ROOT)): sha(p) for p in files}
    cases = inventory(base)
    report = {'status': 'PIP_RANGE_REGRESSION_IN_PROGRESS_NOT_APPROVED', 'input_sha256': hashes,
              'code_sha256': sha(__file__), 'total_cases': len(cases),
              'affected_face_count': int(base.trial.affected.sum()), 'whole_mesh_faces': len(base.model.faces),
              'scope': 'Full hand surfaces against the entire mesh at preserved isolated/closure/spread/wrist diagnostic phases, plus exact functional endpoints. Replaced arbitrary opposition paths are not presented as functional evidence.',
              'cases': []}
    for index, (label, world, source) in enumerate(cases):
        start = time.monotonic(); comparison = {}
        for key, study in [('baseline', base), ('proposal', prop)]:
            p, n = skin(study.model, study.ji, study.ww, study.matrices(world))
            events, stats = C.scan(p, study.model.faces, study.trial.affected)
            es = list(events.values())
            path = out/f'{label}-{key}-events.json.gz'
            with gzip.open(path, 'wt') as stream: json.dump(es, stream, separators=(',', ':'))
            comparison[key] = {'event_count': len(events), 'changed_pip_events': int(sum(
                selected_faces[e['face_a']] or selected_faces[e['face_b']] for e in es)),
                'statistics': stats, 'hand_edge_strain': study.trial.strain(p),
                'events': str(path.relative_to(ROOT)), 'event_sha256': sha(path),
                'pairs': set(events)}
        old, new = comparison['baseline'].pop('pairs'), comparison['proposal'].pop('pairs')
        row = {'case': label, **source, **comparison, 'new_pairs': [list(map(int, x)) for x in sorted(new-old)],
               'removed_pairs': [list(map(int, x)) for x in sorted(old-new)], 'elapsed_seconds': time.monotonic()-start}
        np.savez_compressed(out/f'{label}-world.npz', global_matrices=world)
        report['cases'].append(row)
        write(out/'report.partial.json', report)
        print(json.dumps({'checked': index+1, 'required': len(cases), 'case': label,
                          'old': len(old), 'new': len(new), 'new_pairs': len(new-old)}), flush=True)
    report['status'] = 'PIP_RANGE_REGRESSION_COMPLETE_REQUIRES_SURFACE_REVIEW'
    report['all_inputs_unchanged'] = hashes == {p: sha(ROOT/p) for p in hashes}
    report['unclassified_degenerate_pairs'] = sum(r[k]['statistics'].get('degenerate_pairs_unclassified', 0)
                                                  for r in report['cases'] for k in ['baseline', 'proposal'])
    assert report['all_inputs_unchanged']
    write(out/'report.json', report)


if __name__ == '__main__': main()
