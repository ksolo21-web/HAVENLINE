#!/usr/bin/env python3
"""Separate actual isolated-thumb path contact from a deforming web fold.

The rigid-palm counterfactual is a read-only diagnostic, never a proposed skin.
Only fully isolated shaft faces against fully non-shaft faces are classified;
triangles straddling the artificial frozen/posed cut remain reported separately.
Actual contact target witnesses are barycentric points on source pad surfaces.
"""
from pathlib import Path
import json
import numpy as np
from fit_thumb_motion import ROOT, Trial, C, sha
from diagnose_thumb_cmc_spherical import SphericalCmc
from classify_thumb_trial_contacts import Context
from fit_source_anatomy import Surface


def source_pad(surface, joints):
    distal = 'IP' if 'IP' in joints else 'DIP'
    point = np.array(joints[distal]['position'])*.4+np.array(joints['tip']['position'])*.6
    hits = [r for r in surface.ray(point, 1) if .35 < r['position'][1] < .51]
    assert len(hits) >= 2
    pad = hits[0]
    p = surface.vertices[np.asarray(pad['vertex_ids'])]
    n = np.cross(p[1]-p[0], p[2]-p[0]); n /= np.linalg.norm(n)
    assert n[1] < 0, 'Actual source winding must identify the palmar pad'
    return {**pad, 'outward_normal': n.tolist(),
            'selection': 'Exact palmar source-ray hit at 60% of fitted distal-joint-to-surface-tip station; a reproducible pad target, not hidden bone anatomy.'}


def posed_pad(record, positions):
    tri = positions[np.asarray(record['vertex_ids'])]
    n = np.cross(tri[1]-tri[0], tri[2]-tri[0]); n /= np.linalg.norm(n)
    return np.asarray(record['barycentric'])@tri, n


def main():
    out = ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification'
    out.mkdir(parents=True, exist_ok=True)
    if (out/'report.json').exists(): raise FileExistsError(out/'report.json')
    candidate = ROOT/'local_rig/character1-slender-rig-v05.glb'
    source = ROOT/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb'
    weights = ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    coordinates = ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/branch-coordinate-proposal.npz'
    semantics = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    landmarks_path = ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    spherical_report_path = ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/report.json'
    files = [candidate, source, weights, coordinates, semantics, landmarks_path, spherical_report_path]
    hashes = {str(p.relative_to(ROOT)): sha(p) for p in files}
    trial = Trial(candidate, weights, semantics)
    sphere, context, surface = SphericalCmc(trial), Context(trial), Surface(source)
    model = trial.model
    with np.load(coordinates) as data:
        branch_sides = {s: data[s+'_shaft_component_rows'].copy() for s in ['L', 'R']}
    branch = branch_sides['L']|branch_sides['R']
    fully_shaft = branch[model.faces].all(1)
    no_shaft = ~branch[model.faces].any(1)
    straddles = ~fully_shaft & ~no_shaft
    prior = json.loads(spherical_report_path.read_text())['poses']
    landmarks = json.loads(landmarks_path.read_text())['hands']
    pads = {s:{d:source_pad(surface,landmarks[s]['digits'][d]['joints']) for d in ['thumb','index','little']} for s in ['L','R']}
    records = []
    for t in [5.475,5.75,6.025,6.575,6.85,7.125]:
        p, n, local, world, mechanical, baseline = sphere.evaluate('HandRanges',t)
        actual = next(r for r in prior if r['clip']=='HandRanges' and r['time']==t)['events']
        counter = p.copy()
        for side in ['L','R']:
            hand_node = trial.names['Hand.'+side]
            hand_index = model.skin['joints'].index(hand_node)
            mat = world[hand_node]@model.ibm[hand_index]
            sign = 1 if side=='L' else -1
            rows = (model.pos[:,0]*sign > .62)&~branch_sides[side]
            counter[rows] = model.pos[rows]@mat[:3,:3].T+mat[:3,3]
        events, stats = C.scan(counter, model.faces, branch[model.faces].any(1))
        def classify(all_events, positions):
            cross, cut, other = [], [], []
            for e in all_events:
                a,b=e['face_a'],e['face_b']
                if (fully_shaft[a] and no_shaft[b])or(fully_shaft[b]and no_shaft[a]):
                    cross.append(context.event(e,positions))
                elif straddles[a]or straddles[b]:cut.append(e)
                else:other.append(e)
            return {'fullyIsolatedShaftVersusFullyNonShaft':cross,
                    'eventsInvolvingCutStraddlingFaces':cut,'otherEvents':other}
        actual_groups = classify(actual,p)
        counter_groups = classify(list(events.values()),counter)
        target = 'index' if t<6.3 else 'little'
        target_rows=[]
        for side in ['L','R']:
            tp,tn=posed_pad(pads[side]['thumb'],p)
            fp,fn=posed_pad(pads[side][target],p)
            gap=fp-tp;distance=np.linalg.norm(gap);direction=gap/distance
            target_rows.append({'side':side,'targetDigit':target,'thumbPadPositionM':tp.tolist(),'targetPadPositionM':fp.tolist(),
                'padToPadDistanceM':float(distance),'outwardPadNormalDot':float(tn@fn),
                'thumbPadNormalDotTowardTarget':float(tn@direction),'targetPadNormalDotTowardThumb':float(fn@(-direction))})
        row={'time':t,'actualPureSpherical':actual_groups,'rigidPalmCounterfactual':counter_groups,
             'counterfactualStatistics':stats,'targetPadMetrics':target_rows}
        records.append(row)
        print(json.dumps({'time':t,'actualShaftNonShaftEvents':len(actual_groups['fullyIsolatedShaftVersusFullyNonShaft']),
            'rigidPalmShaftNonShaftEvents':len(counter_groups['fullyIsolatedShaftVersusFullyNonShaft']),
            'targetPadDistancesM':[r['padToPadDistanceM']for r in target_rows]}),flush=True)
    report={'status':'READ_ONLY_PATH_CLASSIFICATION_NOT_A_SKIN_OR_MOTION_APPROVAL','inputSha256':hashes,'codeSha256':sha(__file__),
        'classification': 'Shaft membership is the actual connected thumb component beyond the measured source contour split. All other source surfaces are non-shaft; this alone does not claim an internal anatomical boundary.',
        'counterfactual': 'Retain exact posed isolated-shaft vertices; freeze each non-shaft hand surface to its actual Hand transform. This intentionally introduces an artificial cut. Fully shaft vs fully non-shaft events diagnose physical source-surface path interference; cut-straddling events are retained separately and never used as a quality score.',
        'sourcePadWitnesses':pads,'fullyShaftFaceCount':int(fully_shaft.sum()),'cutStraddlingFaceCount':int(straddles.sum()),
        'poses':records,'inputHashesUnchanged':hashes=={str(p.relative_to(ROOT)):sha(p)for p in files}}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__=='__main__':main()
