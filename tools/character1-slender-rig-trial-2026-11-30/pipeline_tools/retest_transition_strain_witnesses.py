#!/usr/bin/env python3
"""Retest every prior transition strain witness across every new captured pose.

Selection uses frozen prior rest positions and actual triangle-edge connectivity,
never current weights. All duplicate matching edges and all raw cases are retained.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT/'deps'))
from render_glb import GLB


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('previous_model', type=Path)
    p.add_argument('previous_witnesses', type=Path)
    p.add_argument('candidate', type=Path)
    p.add_argument('raw_manifest', type=Path)
    p.add_argument('--out', required=True, type=Path)
    a = p.parse_args()
    previous = json.loads(a.previous_witnesses.read_text())
    current = json.loads(a.raw_manifest.read_text())
    old_hash, new_hash = sha(a.previous_model), sha(a.candidate)
    if old_hash != previous['candidateSha256'] or new_hash != current['candidateSha256']:
        raise ValueError('Model hashes do not match the frozen reports')
    old, model = GLB(a.previous_model), GLB(a.candidate)
    edges = np.unique(np.sort(np.concatenate((model.faces[:, [0, 1]], model.faces[:, [1, 2]],
                                              model.faces[:, [2, 0]])), axis=1), axis=0)
    edge_set = {tuple(map(int, x)) for x in edges}
    groups = {}
    for row in previous['rows']:
        ids = row['vertices']
        key = tuple(sorted(ids))
        if key not in groups:
            old_positions = old.pos[ids]
            if not np.array_equal(old_positions, np.asarray(row['sourcePositions'], old_positions.dtype)):
                raise ValueError('Prior witness rest coordinates differ from the previous model')
            matches = [np.flatnonzero(np.all(model.pos == point, axis=1)).tolist() for point in old_positions]
            direct = sorted({tuple(sorted((u, v))) for u in matches[0] for v in matches[1]
                             if tuple(sorted((u, v))) in edge_set})
            if not direct:
                raise ValueError(f'Unresolved prior edge correspondence: {ids}; do not silently omit it')
            groups[key] = {'priorVertices': ids, 'frozenPriorRestCoordinates': old_positions.tolist(),
                           'candidatePositionMatches': matches, 'actualCandidateEdges': [list(x) for x in direct],
                           'priorRecords': []}
        groups[key]['priorRecords'].append(row)
    result = {'candidateSha256': new_hash, 'previousCandidateSha256': old_hash,
              'priorWitnessReportSha256': sha(a.previous_witnesses),
              'rawManifestSha256': sha(a.raw_manifest), 'toolSha256': sha(__file__),
              'selection': 'Every prior minimum/maximum record; frozen rest coordinates and real edge connectivity; no weight-based selection',
              'priorRecordCount': len(previous['rows']), 'uniquePriorEdges': len(groups),
              'edgeCorrespondence': list(groups.values()), 'cases': [],
              'qualityApproval': 'COVERAGE_AND_MEASUREMENTS_ONLY_NOT_A_MOTION_APPROVAL'}
    all_files = {}
    for case in current['cases']:
        archive = a.raw_manifest.parent/case['directory']/case['arrayFile']
        if sha(archive) != case['arraySha256']:
            raise ValueError('Raw case archive hash mismatch')
        all_files[str(archive)] = case['arraySha256']
        with np.load(archive, allow_pickle=False) as z:
            times, positions = z['elapsed_times'], z['positions']
        if positions.shape != (len(times), len(model.pos), 3):
            raise ValueError('Raw position-array inventory mismatch')
        record = {'case': case['directory'], 'sampleCount': len(times), 'elapsedTimes': times.tolist(),
                  'rawArchiveSha256': case['arraySha256'], 'priorEdges': [],
                  'currentWholeSurfaceMaximumStrain': case['rawMaximumStrainWitness'],
                  'currentWholeSurfaceMinimumStrain': case['rawMinimumStrainWitness']}
        for group in groups.values():
            mapped = []
            for edge in group['actualCandidateEdges']:
                rest = float(np.linalg.norm(model.pos[edge[1]].astype(float)-model.pos[edge[0]].astype(float)))
                lengths = np.linalg.norm(positions[:, edge[1]]-positions[:, edge[0]], axis=1)
                ratios = lengths/rest
                lo, hi = int(np.argmin(ratios)), int(np.argmax(ratios))
                mapped.append({'vertices': edge, 'restLength': rest, 'posedLengthsEverySample': lengths.tolist(),
                               'ratiosEverySample': ratios.tolist(),
                               'minimum': {'time': float(times[lo]), 'ratio': float(ratios[lo]),
                                           'posedLength': float(lengths[lo]), 'posedPositions': positions[lo, edge].tolist()},
                               'maximum': {'time': float(times[hi]), 'ratio': float(ratios[hi]),
                                           'posedLength': float(lengths[hi]), 'posedPositions': positions[hi, edge].tolist()},
                               'currentWeightsForDiagnosisOnly': [
                                   [{'name': model.j['nodes'][model.skin['joints'][int(j)]]['name'], 'weight': float(w)}
                                    for j, w in zip(model.joints[v], model.weights[v]) if w > 0] for v in edge]})
            record['priorEdges'].append({'priorVertices': group['priorVertices'],
                                          'frozenPriorRestCoordinates': group['frozenPriorRestCoordinates'],
                                          'allMatchedEdges': mapped,
                                          'minimumRatioAcrossAllSamplesAndMatches': min(x['minimum']['ratio'] for x in mapped),
                                          'maximumRatioAcrossAllSamplesAndMatches': max(x['maximum']['ratio'] for x in mapped)})
        result['cases'].append(record)
        print(json.dumps({'case': case['directory'], 'samples': len(times),
                          'priorEdgeRanges': [{'vertices': x['priorVertices'],
                                               'minimum': x['minimumRatioAcrossAllSamplesAndMatches'],
                                               'maximum': x['maximumRatioAcrossAllSamplesAndMatches']}
                                              for x in record['priorEdges']]}), flush=True)
    result['inputModelHashesUnchanged'] = sha(a.previous_model) == old_hash and sha(a.candidate) == new_hash
    result['rawArchiveHashesUnchanged'] = all(sha(Path(k)) == v for k, v in all_files.items())
    result['casesCovered'] = len(result['cases'])
    result['totalCapturedPosesCovered'] = sum(c['sampleCount'] for c in result['cases'])
    result['coveragePass'] = result['inputModelHashesUnchanged'] and result['rawArchiveHashesUnchanged'] and len(result['cases']) == 4
    a.out.mkdir(parents=True, exist_ok=True)
    (a.out/'prior-transition-edge-retest.json').write_text(json.dumps(result, indent=2, allow_nan=False)+'\n')
    raise SystemExit(0 if result['coveragePass'] else 1)


if __name__ == '__main__':
    main()
