#!/usr/bin/env python3
"""Retest frozen edge witnesses using verified new surface correspondence.

New vertices are matched by exact rest position, then required to form actual
new triangle edges. All duplicate matched edges are evaluated. Unresolved
matches remain explicit; this tool never reuses changed row IDs by assumption.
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


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('previous', type=Path)
    p.add_argument('witnesses', type=Path)
    p.add_argument('candidate', type=Path)
    p.add_argument('--clips', nargs='+', default=['Walk', 'Run', 'FingerProbe', 'HandRanges'])
    p.add_argument('--out', required=True, type=Path)
    a = p.parse_args()
    before = {str(x): sha(x) for x in [a.previous, a.witnesses, a.candidate]}
    prior = json.loads(a.witnesses.read_text())
    if prior['candidateSha256'] != before[str(a.previous)]:
        raise ValueError('Previous model does not match its witness report')
    old, model = GLB(a.previous), GLB(a.candidate)
    edges = np.unique(np.sort(np.concatenate((model.faces[:, [0, 1]],
                                              model.faces[:, [1, 2]],
                                              model.faces[:, [2, 0]])), axis=1), axis=0)
    edge_set = {tuple(map(int, e)) for e in edges}
    animations = {x['name']: i for i, x in enumerate(model.j['animations'])}
    rows = []
    for r in prior['rows']:
        if r['clip'] not in a.clips:
            continue
        ids = r['vertices']
        hits = [np.flatnonzero(np.all(model.pos == old.pos[v], axis=1)).tolist()
                for v in ids]
        direct = [sorted((u, v)) for u in hits[0] for v in hits[1]
                  if tuple(sorted((u, v))) in edge_set]
        posed, _ = model.pose(animations[r['clip']], r['time'])
        row = {'clip': r['clip'], 'kind': r['kind'], 'time': r['time'],
               'oldVertices': ids, 'oldSourcePositions': old.pos[ids].tolist(),
               'newExactPositionRows': hits, 'directNewEdges': direct,
               'oldRestLength': r['restLength'], 'oldPosedLength': r['posedLength'],
               'matchedEdges': []}
        for edge in direct:
            length = float(np.linalg.norm(posed[edge[1]] - posed[edge[0]]))
            rest = float(np.linalg.norm(model.pos[edge[1]].astype(float) -
                                        model.pos[edge[0]].astype(float)))
            if rest == 0:
                raise ValueError('Zero-rest-length matched edge')
            row['matchedEdges'].append({
                'vertices': edge, 'restLength': rest, 'posedLength': length,
                'ratio': length / rest, 'posedPositions': posed[edge].tolist(),
                'weights': [[{'name': model.j['nodes'][model.skin['joints'][int(j)]]['name'],
                              'weight': float(w)} for j, w in
                             zip(model.joints[v], model.weights[v]) if w > 0]
                            for v in edge]})
        if direct:
            row.update(mapping='EXACT_POSITION_MATCH_AND_ACTUAL_NEW_EDGE',
                       minimumNewRatio=min(x['ratio'] for x in row['matchedEdges']),
                       maximumNewRatio=max(x['ratio'] for x in row['matchedEdges']),
                       matchedPositionGroupSeparationMax=max(
                           float(np.linalg.norm(posed[vertices] - posed[vertices[0]], axis=1).max())
                           for vertices in hits))
        else:
            row['mapping'] = 'UNRESOLVED_REQUIRES_SUBDIVISION_OR_SURFACE_CORRESPONDENCE'
        rows.append(row)
        print(json.dumps({k: row[k] for k in ['clip', 'kind', 'time', 'mapping', 'oldVertices']} |
                         {'newEdges': direct,
                          'newLengths': [x['posedLength'] for x in row['matchedEdges']]}), flush=True)
    after = {str(x): sha(x) for x in [a.previous, a.witnesses, a.candidate]}
    if before != after:
        raise ValueError('An input changed during the targeted retest')
    report = {'candidateSha256': before[str(a.candidate)],
              'previousSha256': before[str(a.previous)], 'inputSha256': before,
              'inputHashesUnchanged': True, 'toolSha256': sha(__file__),
              'scope': 'Exact prior witness times only, not full-cycle extrema or approval.',
              'qualityApproval': 'NOT_APPROVED_BY_TARGETED_DIAGNOSTIC',
              'unresolvedWitnessCount': sum(not r['matchedEdges'] for r in rows),
              'rows': rows}
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')


if __name__ == '__main__':
    main()
