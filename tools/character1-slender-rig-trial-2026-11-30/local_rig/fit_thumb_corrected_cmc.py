#!/usr/bin/env python3
"""Isolate CMC skinning on the measured, corrected thumb branch field.

This experiment retains the original v05 transforms and all distal tracks.
Only the existing ThumbSupport helper is repurposed to half the Hand-to-CMC
rotation at the same CMC pivot. It neither changes geometry nor exports a rig.
The packed branch input is transformed directly, with no discarded influence.
"""
from pathlib import Path
import argparse
import json
import time
import numpy as np
from fit_thumb_motion import ROOT, Trial, C, sha
from fit_thumb_midpoint import pose
from classify_thumb_trial_contacts import Context


def build_weights(model, source):
    with np.load(source, allow_pickle=False) as z:
        old_ji, old_ww = z['joints'].copy(), z['weights'].copy()
    names = [model.j['nodes'][i]['name'] for i in model.skin['joints']]
    ids = {name: i for i, name in enumerate(names)}
    old = np.zeros((len(model.pos), len(names)), np.float64)
    np.add.at(old, (np.arange(len(old))[:, None], old_ji), old_ww)
    new = old.copy()
    changed_columns = []
    pair_errors = {}
    for side in ['L', 'R']:
        hand, thumb, helper = [ids[name+'.'+side] for name in ['Hand', 'Thumb1', 'ThumbSupport']]
        changed_columns.extend([hand, thumb, helper])
        h = old[:, hand]
        t = old[:, thumb] + old[:, helper]
        new[:, hand] = np.maximum(h-t, 0.)
        new[:, thumb] = np.maximum(t-h, 0.)
        new[:, helper] = 2*np.minimum(h, t)
        pair_errors[side] = float(np.max(np.abs(new[:, [hand, thumb, helper]].sum(1)-h-t)))
    changed = np.any(old != new, axis=1)
    active = (new > 0).sum(1)
    assert int(active.max()) <= 4, 'No influence truncation is permitted'
    ji = np.argsort(new, axis=1)[:, -4:][:, ::-1].astype(np.uint16)
    ww = np.take_along_axis(new, ji, axis=1).astype(np.float32)
    ji[~changed], ww[~changed] = old_ji[~changed], old_ww[~changed]
    packed = np.zeros_like(new)
    np.add.at(packed, (np.arange(len(new))[:, None], ji), ww)
    other_columns = sorted(set(range(len(names)))-set(changed_columns))
    checks = {
        'atMostFourInfluences': int(active.max()) <= 4,
        'zeroDiscardedMass': bool(np.all(np.sort(new, axis=1)[:, :-4].sum(1) == 0)),
        'allOtherColumnsByteExactAfterPacking': bool(np.array_equal(packed[:, other_columns], old[:, other_columns])),
        'allUnchangedRowsKeepOriginalStoredJointWeightEntries': bool(np.array_equal(ji[~changed], old_ji[~changed]) and np.array_equal(ww[~changed], old_ww[~changed])),
        'normalizationWithinFloat32Gate': float(np.max(np.abs(ww.sum(1)-1))) <= 2e-6,
        'denseHandCmcMassPreserved': max(pair_errors.values()) < 1e-14,
    }
    assert all(checks.values()), checks
    metrics = {'checks': checks, 'changedRows': int(changed.sum()),
               'maximumInfluences': int(active.max()), 'denseHandCmcPairSumErrors': pair_errors,
               'maximumFloat32PairMassError': float(np.max(np.abs(packed[:, changed_columns].sum(1)-old[:, changed_columns].sum(1))))}
    return ji, ww, metrics


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT/'evidence/rig_v05/thumb_corrected_cmc_halfangle')
    args = parser.parse_args()
    candidate = ROOT/'local_rig/character1-slender-rig-v05.glb'
    weights = ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    mandatory_path = ROOT/'evidence/rig_v05/thumb_motion_fit/mandatory-thumb-retest-witnesses.json'
    inventory_path = ROOT/'evidence/rig_v05/thumb_motion_fit/report.json'
    inputs = {str(p.relative_to(ROOT)): sha(p) for p in [candidate, weights, semantics, mandatory_path, inventory_path]}
    assert sha(candidate) == '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
    assert sha(weights) == '65bed4e8b9c0a901a050af38381d1e51c9687b7bee67dd0ec2e4b767bbedaabe'
    args.out.mkdir(parents=True, exist_ok=True)
    if (args.out/'report.json').exists():
        raise FileExistsError(args.out/'report.json')
    trial = Trial(candidate, ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz', semantics)
    ji, ww, metrics = build_weights(trial.model, weights)
    np.savez_compressed(args.out/'weights.npz', joints=ji, weights=ww)
    trial.model.joints, trial.model.weights = ji.astype(np.int64), ww
    inventory = json.loads(inventory_path.read_text())['diagnosticPoses']
    mandatory = json.loads(mandatory_path.read_text())['witnesses']
    context = Context(trial)
    records, retests = [], []
    for clip, t in inventory:
        started = time.monotonic()
        positions, normals, local, world, pivot_error = pose(trial, clip, t, True)
        events, stats = C.scan(positions, trial.model.faces, trial.affected)
        strain = trial.strain(positions)
        row = {'clip': clip, 'time': t, 'events': list(events.values()), 'statistics': stats,
               'handEdgeStrain': strain, 'supportCmcPivotErrorM': pivot_error,
               'elapsedSeconds': time.monotonic()-started}
        if clip == 'HandRanges' and 5.2 < t < 7.4:
            row['physicalEventContext'] = [context.event(e, positions) for e in events.values()]
        records.append(row)
        pairs = np.asarray(sorted(set(tuple(w['faces']) for w in mandatory if w['clip'] == clip and w['time'] == t)), np.int64)
        if len(pairs):
            fixed, fixed_stats = C.narrow(positions, trial.model.faces, pairs, trial.affected)
            retests.append({'clip': clip, 'time': t, 'testedPairs': pairs.tolist(), 'events': list(fixed.values()), 'statistics': fixed_stats})
        print(json.dumps({'clip': clip, 'time': t, 'events': len(events), 'minimumEdgeRatio': strain['minimum']['ratio'], 'maximumEdgeRatio': strain['maximum']['ratio']}), flush=True)
    # Retain the exact original introduced-onset transforms as a weight-only
    # comparison. This is additional evidence, not a replacement pose inventory.
    onset = []
    for t in [5.475, 6.025]:
        positions = trial.pose('HandRanges', t, .85, 1.10, 0.)[0]
        pairs = np.array([[f, 184929] for f in [182028, 182029, 182030, 182058]], np.int64)
        events, stats = C.narrow(positions, trial.model.faces, pairs, trial.affected)
        onset.append({'time': t, 'mode': 'Legacy helper, fixed earlier .85/1.10 palmar parameters, weight-only retest', 'events': list(events.values()), 'statistics': stats})
    summary = []
    for row in records:
        if 'physicalEventContext' in row:
            summary.append({'time': row['time'], 'events': len(row['events']),
                            'maximumTwoSidedPlaneExcursionM': max((v.get('twoSidedExcursionM', 0.) for e in row['physicalEventContext'] for v in e['posedPlaneDiagnostics'].values()), default=0.)})
    report = {'status': 'CORRECTED_BRANCH_CMC_HALF_ANGLE_CONTROL_NOT_APPROVED',
              'inputSha256': inputs, 'codeSha256': sha(__file__), 'weightsSha256': sha(args.out/'weights.npz'),
              'weightMetrics': metrics,
              'scope': 'All 26 unchanged diagnostic poses; complete hand-versus-entire-mesh surface scan; all 46 fixed witnesses; original authored motion except the explicitly repurposed ThumbSupport helper.',
              'formula': 'Merge old support into Thumb1; H=max(h-t,0), M=2*min(h,t), T=max(t-h,0); support at same CMC with Hand*SLERP(I, Hand^-1*Thumb1, .5).',
              'diagnosticPoseCount': len(records), 'poses': records, 'mandatoryWitnessRetests': retests,
              'oldIntroducedOnsetWeightOnlyRetests': onset, 'oppositionSummary': summary,
              'inputHashesUnchanged': inputs == {str(p.relative_to(ROOT)): sha(p) for p in [candidate, weights, semantics, mandatory_path, inventory_path]}}
    (args.out/'report.json').write_text(json.dumps(report, indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__ == '__main__':
    main()
