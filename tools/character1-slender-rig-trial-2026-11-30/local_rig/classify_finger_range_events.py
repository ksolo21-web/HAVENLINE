#!/usr/bin/env python3
"""Retain finite-surface and topology context for current hand-range events."""
from pathlib import Path
import argparse
import gzip
import json
import numpy as np
from fit_finger_pip_volume import ROOT, HandSkin, skin, sha, write, finite_face_normal_witness


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--proposal', type=Path, required=True)
    p.add_argument('--screen', type=Path, required=True)
    p.add_argument('--out', type=Path, required=True)
    p.add_argument('--cases', nargs='+', default=[f'FingerProbe-{(.5+.6*i):.6f}' for i in [0,1,2,3,5,6,7,8]]+
                   ['HandRanges-8.400000', 'functional_index_L', 'functional_index_R'])
    a = p.parse_args(); out = a.out.resolve(); out.mkdir(parents=True, exist_ok=True)
    if (out/'summary.json').exists(): raise FileExistsError(out)
    study = HandSkin(a.proposal.resolve()); report_path = a.screen.resolve()/'report.json'
    report = json.loads(report_path.read_text())
    assert report['status'] == 'PIP_RANGE_REGRESSION_COMPLETE_REQUIRES_SURFACE_REVIEW'
    expected = report['input_sha256'][str(study.weight_path.relative_to(ROOT))]
    assert sha(study.weight_path) == expected
    cases = {x['case']: x for x in report['cases']}; summaries = []
    for label in a.cases:
        row = cases[label]
        path = ROOT/row['proposal']['events']; assert sha(path) == row['proposal']['event_sha256']
        with gzip.open(path, 'rt') as f: events = json.load(f)
        with np.load(a.screen/(label+'-world.npz')) as z: world = z['global_matrices'].copy()
        pos, normals = skin(study.model, study.ji, study.ww, study.matrices(world))
        contexts = []; brief = []
        new_pairs = {tuple(x) for x in row['new_pairs']}
        for event in events:
            item = study.context.event(event, pos)
            t1, t2 = pos[study.model.faces[[event['face_a'], event['face_b']]]].astype(float)
            finite = {'a_to_b': finite_face_normal_witness(t1, t2), 'b_to_a': finite_face_normal_witness(t2, t1)}
            item['finite_projection_context'] = finite
            excursions = [max(0., min(-x['minimum']['signed_normal_distance_m'], x['maximum']['signed_normal_distance_m']))
                          for x in finite.values() if x.get('finite_projection_overlap')]
            value = max(excursions, default=0.)
            item['maximum_finite_minority_side_excursion_m'] = value
            pair = [event['face_a'], event['face_b']]
            item['new_pair_vs_pre_pip_input'] = tuple(pair) in new_pairs
            labels = sorted({k for f in ['faceA', 'faceB'] for weights in item[f]['weightsPerVertex']
                             for k, w in weights.items() if w > .1})
            brief.append({'pair': pair, 'finite_minority_excursion_m': value,
                          'new_pair_vs_pre_pip': item['new_pair_vs_pre_pip_input'], 'joints_over_point_one': labels,
                          'source_types': [item[f]['provenance']['type'] for f in ['faceA', 'faceB']],
                          'rest_edge_hops_at_most_8': item['restEdgeAdjacencyStepsAtMost8']})
            contexts.append(item)
        cp = out/(label+'-physical-context.json.gz')
        with gzip.open(cp, 'wt') as f: json.dump({'case': label, 'events': contexts}, f, separators=(',', ':'))
        brief.sort(key=lambda x: x['finite_minority_excursion_m'], reverse=True)
        result = {'case': label, 'events': len(events), 'new_pairs': len(new_pairs),
                  'top_events': brief[:20], 'context_path': str(cp.relative_to(ROOT)), 'context_sha256': sha(cp)}
        summaries.append(result)
        print(json.dumps({'case': label, 'events': len(events), 'worst': brief[:1]}), flush=True)
    write(out/'summary.json', {'status': 'PHYSICAL_CONTEXT_ONLY_NOT_SURFACE_APPROVAL',
                              'input_screen_sha256': sha(report_path), 'weight_sha256': expected,
                              'code_sha256': sha(__file__), 'cases': summaries,
                              'interpretation': 'Finite minority-side excursion and intersection segment lengths are geometric context, not volumetric penetration depth or quality scores. All events are retained.'})


if __name__ == '__main__': main()
