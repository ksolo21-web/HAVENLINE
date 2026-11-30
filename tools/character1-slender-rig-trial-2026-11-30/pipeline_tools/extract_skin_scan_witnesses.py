#!/usr/bin/env python3
"""Expand existing whole-skin scan edge witnesses without rescanning or editing.

Reports actual source/posed positions, absolute lengths, incident triangles and
the four exported joint influences. The result is diagnostic, not an approval.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'deps'))
from render_glb import GLB


def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('candidate', type=Path)
    p.add_argument('scan', type=Path)
    p.add_argument('--out', required=True, type=Path)
    a = p.parse_args()
    candidate_hash = sha256(a.candidate)
    report = json.loads(a.scan.read_text())
    if report['candidateSha256'] != candidate_hash:
        raise ValueError('Candidate does not match the frozen scan hash')
    m = GLB(a.candidate)
    animation_indices = {x['name']: i for i, x in enumerate(m.j['animations'])}
    result = {
        'candidateSha256': candidate_hash,
        'sourceSha256': report['sourceSha256'],
        'scanSha256': sha256(a.scan),
        'toolSha256': sha256(__file__),
        'fromCompleteScan': 'inputHashesUnchanged' in report,
        'qualityApproval': 'NOT_APPROVED_BY_DIAGNOSTIC',
        'rows': [],
    }
    for clip in report['clips']:
        for kind in ['maximumEdgeWitness', 'minimumEdgeWitness']:
            witness = clip[kind]
            positions, _ = m.pose(animation_indices[clip['name']], witness['time'])
            ids = witness['vertices']
            weights = []
            for vertex in ids:
                weights.append([
                    {'name': m.j['nodes'][m.skin['joints'][int(joint)]]['name'],
                     'weight': float(weight)}
                    for joint, weight in zip(m.joints[vertex], m.weights[vertex])
                    if weight > 0
                ])
            incident = np.flatnonzero(
                np.any(m.faces == ids[0], axis=1) &
                np.any(m.faces == ids[1], axis=1)
            )
            row = {
                'clip': clip['name'], 'kind': kind, 'time': witness['time'],
                'vertices': ids, 'restLength': witness['restLength'],
                'posedLength': float(np.linalg.norm(positions[ids[1]]-positions[ids[0]])),
                'ratio': clip['maximumEdgeLengthRatio' if kind.startswith('maximum')
                              else 'minimumEdgeLengthRatio'],
                'sourcePositions': m.pos[ids].tolist(),
                'posedPositions': positions[ids].tolist(), 'weights': weights,
                'incidentFaceIds': incident.tolist(),
                'incidentTriangles': m.faces[incident].tolist(),
            }
            result['rows'].append(row)
            print(json.dumps({k: row[k] for k in ['clip', 'kind', 'time', 'vertices',
                                                 'restLength', 'posedLength', 'ratio']}))
    result['inputHashUnchanged'] = candidate_hash == sha256(a.candidate)
    if not result['inputHashUnchanged']:
        raise ValueError('Candidate changed during witness extraction')
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(json.dumps(result, indent=2, allow_nan=False) + '\n')


if __name__ == '__main__':
    main()
