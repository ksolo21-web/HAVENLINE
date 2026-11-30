#!/usr/bin/env python3
"""Read-only exported hand-patch topology and inner-wall strip audit.

This complements the strict repair encoder. It does not approve deformation,
intersections, anatomy or appearance, and does not replace outside-region proof.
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


def topology(model):
    referenced = np.unique(model.faces)
    positions, inverse = np.unique(model.pos[referenced], axis=0, return_inverse=True)
    row_map = np.full(len(model.pos), -1, dtype=np.int64)
    row_map[referenced] = inverse
    faces = row_map[model.faces]
    directed = np.concatenate((faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]))
    edges, edge_inverse, counts = np.unique(np.sort(directed, axis=1), axis=0,
                                            return_inverse=True, return_counts=True)
    orientation = np.bincount(edge_inverse,
                             weights=np.where(directed[:, 0] < directed[:, 1], 1, -1))
    collapsed = np.any(np.diff(np.sort(faces, axis=1), axis=1) == 0, axis=1)
    _, face_counts = np.unique(np.sort(faces, axis=1), axis=0, return_counts=True)
    return {'accessorVertices': len(model.pos), 'referencedRows': len(referenced),
            'exactPositionVertices': len(positions), 'edges': len(edges),
            'faces': len(faces), 'boundaryEdges': int(np.count_nonzero(counts == 1)),
            'nonManifoldEdges': int(np.count_nonzero(counts > 2)),
            'twoFaceEdgesWithInconsistentOrientation': int(np.count_nonzero((counts == 2) & (orientation != 0))),
            'collapsedTriangles': int(collapsed.sum()),
            'duplicateGeometricTriangleExcess': int(np.maximum(face_counts - 1, 0).sum()),
            'eulerCharacteristic': len(positions) - len(edges) + len(faces)}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('arrays', type=Path)
    p.add_argument('candidate', type=Path)
    p.add_argument('--out', type=Path, required=True)
    a = p.parse_args()
    before = {str(x): sha(x) for x in (a.source, a.arrays, a.candidate)}
    original, candidate = GLB(a.source), GLB(a.candidate)
    with np.load(a.arrays, allow_pickle=False) as z:
        keep = np.ones(len(original.faces), dtype=bool)
        keep[z['removed_face_ids']] = False
        new_faces = z['new_faces']
        mask = z['new_face_is_inner_wall'].astype(bool)
        if mask.shape != (len(new_faces),):
            raise ValueError('Invalid inner-wall face mask')
        faces_equal = np.array_equal(candidate.faces, np.concatenate((original.faces[keep], new_faces)))
        rows_equal = all(np.array_equal(actual, expected) for actual, expected in (
            (candidate.pos, np.vstack((original.pos, z['new_positions']))),
            (candidate.norm, np.vstack((original.norm, z['new_normals']))),
            (candidate.uv, np.vstack((original.uv, z['new_uvs'])))))
        wall_positions = candidate.pos[new_faces[mask]]
        spans = np.ptp(wall_positions[:, :, 0].astype(np.float64), axis=1)
        wall_ids = np.flatnonzero(mask)
        worst = int(np.argmax(spans))
        cap = {'innerWallTriangles': int(mask.sum()),
               'longitudinalAxis': 'Source X, unchanged coordinate system',
               'maximumLongitudinalSpan': float(spans[worst]),
               'trianglesExceeding6mm': int(np.count_nonzero(spans > 0.006)),
               'maximumSpanNewFaceId': int(wall_ids[worst]),
               'maximumSpanGlobalVertices': new_faces[wall_ids[worst]].tolist(),
               'innerWallMaskEqualsAuthoredFaceProvenance': bool(np.array_equal(mask, z['new_face_source_ids'] < 0))}
    source_topology, repaired_topology = topology(original), topology(candidate)
    zero_metrics = ['boundaryEdges', 'nonManifoldEdges', 'twoFaceEdgesWithInconsistentOrientation',
                    'collapsedTriangles', 'duplicateGeometricTriangleExcess']
    after = {str(x): sha(x) for x in (a.source, a.arrays, a.candidate)}
    checks = {'inputHashesUnchanged': before == after, 'exportedRowsEqualPayload': rows_equal,
              'exportedFacesEqualPayload': faces_equal,
              'exactTopologyClean': all(repaired_topology[k] == 0 for k in zero_metrics),
              'eulerCharacteristicPreserved': source_topology['eulerCharacteristic'] == repaired_topology['eulerCharacteristic'],
              'everyInnerWallTriangleAtMost6mmInSourceX': cap['trianglesExceeding6mm'] == 0,
              'innerWallMaskEqualsAuthoredFaceProvenance': cap['innerWallMaskEqualsAuthoredFaceProvenance']}
    report = {'inputSha256': before, 'toolSha256': sha(__file__),
              'sourceTopology': source_topology, 'repairedTopology': repaired_topology,
              'innerWalls': cap, 'checks': checks, 'pass': all(checks.values()),
              'qualityApproval': 'NOT_APPROVED_BY_STATIC_TOPOLOGY_OR_STRIP_AUDIT',
              'limitations': ['No triangle self-intersection test', 'No deformation test',
                              'No visual/anatomical approval',
                              'Per-slot anatomical station placement is not inferred from the mask']}
    a.out.parent.mkdir(parents=True, exist_ok=True)
    a.out.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')
    print(json.dumps({'pass': report['pass'], 'checks': checks, 'innerWalls': cap,
                      'repairedTopology': repaired_topology}, indent=2))
    raise SystemExit(0 if report['pass'] else 1)


if __name__ == '__main__':
    main()
