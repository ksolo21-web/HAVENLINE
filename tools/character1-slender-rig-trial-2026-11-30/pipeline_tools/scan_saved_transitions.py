#!/usr/bin/env python3
"""Scan frozen actual-GLB transition captures with the unchanged collision core.

The optional presentation lift is verified as one common translation, so the
raw relative-surface contact scan applies to it geometrically. Each case's
maximum-lift pose is additionally rescanned directly as a numerical control.
No contact count, existing pair identity or mechanical result grants approval.
"""
from pathlib import Path
import argparse
import hashlib
import json
import time
import numpy as np
import final_candidate_scan as S


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--scan-plan', required=True, type=Path)
    p.add_argument('--raw-manifest', required=True, type=Path)
    p.add_argument('--grounded-manifest', required=True, type=Path)
    p.add_argument('--out', required=True, type=Path)
    args = p.parse_args()
    plan = S.verify_plan(args.scan_plan)
    raw = S.read_json(args.raw_manifest)
    grounded = S.read_json(args.grounded_manifest)
    candidate_hash = plan['candidate']['sha256']
    if raw['candidateSha256'] != candidate_hash or grounded['candidateSha256'] != candidate_hash:
        raise ValueError('Transition captures do not bind the current exported GLB')
    if grounded['rawManifestSha256'] != S.digest(args.raw_manifest):
        raise ValueError('Grounded capture does not bind this exact raw manifest')
    if not grounded['mechanicalPass'] or not raw['inputHashesUnchanged']:
        raise ValueError('Incomplete mechanical capture')
    descriptors = [S.descriptor(args.scan_plan), S.descriptor(args.raw_manifest), S.descriptor(args.grounded_manifest),
                   S.descriptor(__file__), *plan['algorithms'].values()]
    ground_cases = {c['directory']: c for c in grounded['cases']}
    for case in raw['cases']:
        name = case['directory']; other = ground_cases[name]
        descriptors.append(S.descriptor(args.raw_manifest.parent / name / case['arrayFile'], case['arraySha256']))
        descriptors.append(S.descriptor(args.grounded_manifest.parent / name / other['correctedArchive'], other['correctedArchiveSha256']))
    identity = hashlib.sha256(S.encoded({'inputs': descriptors, 'candidate_sha256': candidate_hash})).hexdigest()
    args.out.mkdir(parents=True, exist_ok=True)
    identity_path = args.out / 'identity.json'
    if identity_path.exists() and S.read_json(identity_path)['identity'] != identity:
        raise ValueError('Output belongs to different transition captures or code')
    S.atomic_json(identity_path, {'identity': identity, 'inputs': descriptors, 'candidate_sha256': candidate_hash})
    with np.load(args.scan_plan.parent / 'geometry-basis.npz', allow_pickle=False) as z:
        basis = {k: z[k] for k in z.files}
    source_events = S.event_map(S.read_json(S.bundle_paths(args.scan_plan.parent, 'rest_source')['contacts']))
    bind_events = S.event_map(S.read_json(S.bundle_paths(args.scan_plan.parent, 'rest_candidate')['contacts']))
    rows = []
    for case in raw['cases']:
        name = case['directory']; other = ground_cases[name]
        with np.load(args.raw_manifest.parent / name / case['arrayFile'], allow_pickle=False) as z:
            positions, normals, times = z['positions'], z['normals'], z['elapsed_times']
        with np.load(args.grounded_manifest.parent / name / other['correctedArchive'], allow_pickle=False) as z:
            ground_positions, ground_normals, lift = z['positions'], z['normals'], z['ground_lift_y']
            if not np.array_equal(times, z['elapsed_times']):
                raise ValueError('Presentation lift changed the time grid')
        if positions.shape != (len(times), len(basis['rest']), 3) or not np.isfinite(positions).all():
            raise ValueError('Incomplete transition surface')
        if not np.array_equal(normals, ground_normals):
            raise ValueError('Presentation lift changed surface normals')
        if not np.array_equal(positions[:, :, [0, 2]], ground_positions[:, :, [0, 2]]):
            raise ValueError('Presentation lift changed horizontal coordinates')
        residual = ground_positions - positions
        residual[:, :, 1] -= lift[:, None]
        translation_residual = float(np.abs(residual).max())
        if translation_residual > 1e-14:
            raise ValueError('Presentation positions are not one uniform translation')
        del residual, ground_normals
        case_rows = []
        for index, t in enumerate(times):
            key = f'{name}_{index:04d}'
            task = {'kind': 'frozen_raw_transition', 'case': name, 'index': index, 'elapsed_s': float(t)}
            receipt = S.receipt_valid(args.out, key, identity, task)
            if receipt is None:
                began = time.monotonic()
                events, stats = S.whole_surface_scan(positions[index], basis['faces'], plan['narrowphase_pair_batch'])
                observations = S.numeric_observations(positions[index], normals[index], basis, raw['floorY'])
                if stats['degenerate_pairs_unclassified']:
                    observations['coverage_gaps'].append('Degenerate proposed pairs remain unclassified')
                attribution = S.attribution(events, positions[index], basis, source_events, bind_events)
                receipt = S.commit_bundle(args.out, key, identity, task, {'events': [events[k] for k in sorted(events)], 'stats': stats}, attribution, observations, time.monotonic() - began)
            case_rows.append({'index': index, 'elapsed_s': float(t), 'key': key, 'events': receipt['event_count'], 'coverage_gaps': receipt['coverage_gaps']})
            if index % 8 == 0:
                print(json.dumps({'case': name, 'completed_samples': index + 1, 'required_samples': len(times)}), flush=True)
        # A direct control on the most translated saved surface guards against
        # misapplied parenting/row order, without rescanning a rigid translation
        # as though it were a different within-pose deformation.
        peak = int(np.argmax(lift))
        ground_events, stats = S.whole_surface_scan(ground_positions[peak], basis['faces'], plan['narrowphase_pair_batch'])
        raw_events = S.event_map(S.read_json(S.bundle_paths(args.out, f'{name}_{peak:04d}')['contacts']))
        same_pairs = set(ground_events) == set(raw_events)
        pair_change = {'raw_only': [list(k) for k in sorted(set(raw_events) - set(ground_events))], 'grounded_only': [list(k) for k in sorted(set(ground_events) - set(raw_events))]}
        control = {'elapsed_s': float(times[peak]), 'index': peak, 'lift_y_m': float(lift[peak]), 'event_pairs_exact': same_pairs, 'pair_changes': pair_change, 'events': [ground_events[k] for k in sorted(ground_events)], 'stats': stats}
        S.atomic_json(args.out / (name + '.grounded-control.json.gz'), control, compressed=True)
        core = times[(times >= 0) & (times <= .2)]
        rows.append({'case': name, 'raw_samples_scanned': len(times), 'maximum_core_gap_s': float(np.diff(core).max()), 'common_translation_residual_max_m': translation_residual, 'raw_floor_min_m': float(positions[:, basis['referenced'], 1].min() - raw['floorY']), 'grounded_floor_min_m': float(ground_positions[:, basis['referenced'], 1].min() - raw['floorY']), 'maximum_lift_y_m': float(lift.max()), 'grounded_peak_direct_scan_pairs_exact': same_pairs, 'grounded_peak_pair_changes': pair_change, 'samples': case_rows})
        S.atomic_json(args.out / 'summary.partial.json', {'identity': identity, 'cases': rows, 'quality_approval': 'NOT_PROVIDED'})
    S.verify_descriptors(descriptors)
    coverage_pass = all(not x['coverage_gaps'] for row in rows for x in row['samples'])
    report = {'status': 'FROZEN_TRANSITION_FULL_SURFACE_SCAN_COMPLETE', 'identity': identity, 'candidate_sha256': candidate_hash, 'case_count': len(rows), 'raw_pose_count': sum(row['raw_samples_scanned'] for row in rows), 'direct_grounded_control_count': len(rows), 'all_surface_coverage_complete': coverage_pass, 'source_rest_event_count': len(source_events), 'candidate_bind_event_count': len(bind_events), 'inputs_unchanged': True, 'cases': rows, 'scope': 'Four declared smoothstep local-TRS Walk/Run transitions at phases0 and0.5,0.20 seconds; raw full surfaces plus a separately declared common-Y lift.', 'grounded_transfer_basis': 'Every saved grounded coordinate equals the corresponding raw coordinate plus one common world-Y translation within1e-14m; normals and horizontal coordinates are byte-exact. Relative surface geometry is rigidly preserved; each maximum-lift pose was also rescanned directly.', 'limits': ['No arbitrary blend or game runtime claim.', 'Discrete contact samples do not prove all intermediate instants.', 'Contact event counts and source pair identity are not visual quality approval.', 'Finite difference/plane metrics do not replace rendered whole-cycle review.'], 'quality_approval': 'NOT_PROVIDED'}
    S.atomic_json(args.out / 'summary.json', report)
    print(json.dumps({k: v for k, v in report.items() if k not in ('cases', 'limits', 'grounded_transfer_basis')}, indent=2), flush=True)


if __name__ == '__main__':
    main()
