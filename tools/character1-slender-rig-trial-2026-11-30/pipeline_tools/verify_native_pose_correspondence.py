#!/usr/bin/env python3
"""Independent whole-position-set check of native Blender pose captures.

Every referenced GLB vertex and every native exported vertex is queried in both
directions. No vertex-order assumption, centering, alignment or best-fit transform
is used. The metric tests pose geometry; image appearance/materials remain separate.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'deps'))
from render_glb import GLB
from offline_transition_mixer import OfflineMixer


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def one_way(query, reference, query_ids=None, reference_ids=None):
    distance, nearest = cKDTree(reference).query(query, workers=1)
    worst = int(np.argmax(distance))
    return {'queryCount': len(query), 'referenceCount': len(reference),
            'maximumDistance': float(distance[worst]),
            'rmsDistance': float(np.sqrt(np.mean(distance**2))),
            'medianDistance': float(np.median(distance)),
            'p95Distance': float(np.quantile(distance, .95)),
            'p99Distance': float(np.quantile(distance, .99)),
            'countAbove1Micrometre': int(np.count_nonzero(distance > 1e-6)),
            'countAbove10Micrometres': int(np.count_nonzero(distance > 1e-5)),
            'worstQueryRow': int(query_ids[worst] if query_ids is not None else worst),
            'nearestReferenceRow': int(reference_ids[nearest[worst]] if reference_ids is not None else nearest[worst]),
            'worstQueryPosition': query[worst].tolist(),
            'nearestReferencePosition': reference[nearest[worst]].tolist()}


def bidirectional(native, expected, referenced):
    a = one_way(native, expected, reference_ids=referenced)
    b = one_way(expected, native, query_ids=referenced)
    return {'nativeToExpectedReferencedVertices': a,
            'expectedReferencedVerticesToNative': b,
            'symmetricMaximumDistance': max(a['maximumDistance'], b['maximumDistance'])}


def stale_hybrid(mixer, clip, t, previous, previous_time):
    """Explicit counterfactual: retain prior gait components absent from new action."""
    translation, rotation, scale = mixer.sample_local(previous, previous_time)
    target = mixer.sample_local(clip, t)
    fields = {'translation': (translation, target[0]), 'rotation': (rotation, target[1]),
              'scale': (scale, target[2])}
    for node, path, *_ in mixer.tracks[clip]:
        fields[path][0][node] = fields[path][1][node]
    _, globals_ = mixer.matrices(translation, rotation, scale)
    return mixer.skin(globals_)[0]


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('candidate', type=Path)
    p.add_argument('manifest', type=Path)
    p.add_argument('--rest-source', required=True, type=Path)
    p.add_argument('--original-source', type=Path)
    p.add_argument('--renderer-script', required=True, type=Path)
    p.add_argument('--out', required=True, type=Path)
    p.add_argument('--tolerance-m', type=float, default=1e-5,
                   help='Explicit floating-point pose correspondence tolerance, default10 micrometres')
    a = p.parse_args()
    candidate_hash = sha(a.candidate)
    manifest_hash = sha(a.manifest)
    native_manifest = json.loads(a.manifest.read_text())
    if native_manifest['candidate_sha256'] != candidate_hash:
        raise ValueError('Native manifest does not identify this frozen candidate')
    if not native_manifest.get('source_unchanged'):
        raise ValueError('Renderer manifest is incomplete or does not assert an unchanged source')
    model, source = GLB(a.candidate), GLB(a.rest_source)
    if not np.array_equal(model.pos, source.pos) or not np.array_equal(model.faces, source.faces):
        raise ValueError('Candidate geometry differs from the supplied immediate rest source')
    referenced = np.unique(model.faces)
    mixer = OfflineMixer(model)
    report = {'status': 'INDEPENDENT_NATIVE_POSE_CHECK_PENDING',
              'candidateSha256': candidate_hash, 'immediateRestSourceSha256': sha(a.rest_source),
              'originalSourceSha256': sha(a.original_source) if a.original_source else None,
              'nativeManifestSha256': manifest_hash, 'rendererScriptSha256AtVerification': sha(a.renderer_script),
              'verifierSha256': sha(__file__), 'pinnedGlbEvaluatorSha256': sha(ROOT/'deps/render_glb.py'),
              'staleCounterfactualSamplerSha256': sha(ROOT/'offline_transition_mixer.py'),
              'rendererScriptHashCaveat': 'Original native manifest records candidate/image hashes, not renderer script hash; the current renderer is hashed here without modifying it.',
              'method': 'Bidirectional Euclidean nearest-position-set distances over all referenced GLB vertices and every native exported vertex; no alignment or bounds-only substitute',
              'nativeAxisConvention': 'Renderer exports (BlenderX,BlenderZ,-BlenderY) after evaluated object world transform',
              'referenceAxisConvention': 'Actual pinned GLB.pose at each manifest clip/time in unchanged GLTF source axes',
              'correspondenceToleranceMetres': a.tolerance_m,
              'candidateAccessorVertices': len(model.pos), 'candidateReferencedVertices': len(referenced),
              'nativeManifestVertices': native_manifest['mesh_vertices'],
              'nativeManifestTriangles': native_manifest['mesh_polygons'],
              'candidateTriangles': len(model.faces), 'views': [],
              'qualityApproval': 'POSE_CORRESPONDENCE_ONLY_NOT_APPEARANCE_OR_RIG_QUALITY',
              'limitations': ['Position sets do not independently prove native face connectivity, UVs or materials.',
                              'Unweighted invisible bone state is not determined from visible vertex geometry.',
                              'Stale comparisons use the documented prior Walk.30/Run.20 poses, not every hypothetical prior action.']}
    cache = {}
    for view in native_manifest['views']:
        image_path = a.manifest.parent/view['file']
        if sha(image_path) != view['sha256']:
            raise ValueError('Image file differs from the native manifest')
        array_path = image_path.with_name(image_path.stem+'-native-positions.npz')
        with np.load(array_path, allow_pickle=False) as z:
            native = np.asarray(z['positions'], np.float64)
        if native.shape != (native_manifest['mesh_vertices'], 3) or not np.isfinite(native).all():
            raise ValueError('Invalid or incomplete native evaluated positions')
        position_digest = hashlib.sha256(native.tobytes()).hexdigest()
        key = (view['clip'], view['seconds'], position_digest)
        if key not in cache:
            expected, _ = model.pose(mixer.animations[view['clip']], view['seconds'])
            correct = bidirectional(native, expected[referenced], referenced)
            stale = []
            for previous, time in [('Walk', .30), ('Run', .20)]:
                hybrid = stale_hybrid(mixer, view['clip'], view['seconds'], previous, time)
                d = bidirectional(native, hybrid[referenced], referenced)
                stale.append({'priorClip': previous, 'priorTime': time,
                              'symmetricMaximumDistance': d['symmetricMaximumDistance'],
                              'nativeToHybridRms': d['nativeToExpectedReferencedVertices']['rmsDistance'],
                              'hybridToNativeRms': d['expectedReferencedVerticesToNative']['rmsDistance']})
            rest, _ = model.pose()
            rest_comparison = bidirectional(native, rest[referenced], referenced)
            cache[key] = {'correctPose': correct, 'staleGaitCounterfactuals': stale,
                          'unanimatedRestSymmetricMaximumDistance': rest_comparison['symmetricMaximumDistance'],
                          'matchesExpectedWithinTolerance': correct['symmetricMaximumDistance'] <= a.tolerance_m,
                          'excludesTestedStaleGaitCounterfactuals': all(x['symmetricMaximumDistance'] > a.tolerance_m for x in stale)}
        row = {'image': view['file'], 'imageSha256': view['sha256'],
               'nativePositionsFile': array_path.name, 'nativePositionsArchiveSha256': sha(array_path),
               'nativePositionValuesSha256': position_digest, 'clip': view['clip'], 'seconds': view['seconds'],
               'nativeVertexCountChecked': len(native), 'referenceVertexCountChecked': len(referenced),
               'poseResetReported': view.get('pose_reset'), 'groundVisibilityReported': view.get('floor_visible'),
               **cache[key]}
        report['views'].append(row)
        print(json.dumps({'view': view['file'], 'maxError': row['correctPose']['symmetricMaximumDistance'],
                          'matches': row['matchesExpectedWithinTolerance'],
                          'staleHybridMaxDistances': [x['symmetricMaximumDistance'] for x in row['staleGaitCounterfactuals']]}), flush=True)
    report['viewCount'] = len(report['views'])
    report['uniquePosePositionSets'] = len(cache)
    report['maximumSymmetricDistance'] = max(v['correctPose']['symmetricMaximumDistance'] for v in report['views'])
    report['inputHashesUnchanged'] = candidate_hash == sha(a.candidate) and manifest_hash == sha(a.manifest)
    report['pass'] = report['inputHashesUnchanged'] and all(v['matchesExpectedWithinTolerance'] and v['excludesTestedStaleGaitCounterfactuals'] for v in report['views'])
    report['status'] = 'PASS_POSE_CORRESPONDENCE_ONLY' if report['pass'] else 'FAIL_NATIVE_POSE_CORRESPONDENCE'
    a.out.mkdir(parents=True, exist_ok=True)
    (a.out/'native-pose-correspondence.json').write_text(json.dumps(report, indent=2, allow_nan=False)+'\n')
    raise SystemExit(0 if report['pass'] else 1)


if __name__ == '__main__':
    main()
