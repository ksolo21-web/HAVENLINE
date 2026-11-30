#!/usr/bin/env python3
"""Compare a pure spherical CMC pair field before adding support joints.

This is a virtual nonlinear skinning diagnostic, not a glTF export or a rig
approval. For each side, merge the old support mass into Thumb1 and replace
only the Hand/Thumb1 pair by a rotation at its normalized CMC fraction. All
Thumb2/3 and other contributions remain unchanged. A 5/7-sample support rig
would approximate this pair field; it is not authored unless this control
actually clears the physical path. No source shape, pivot, or clip is edited.
"""
from pathlib import Path
import argparse
import json
import time
import numpy as np
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT, Trial, C, sha
from classify_thumb_trial_contacts import Context


class SphericalCmc:
    def __init__(self, trial):
        self.trial = trial
        model = trial.model
        names = [model.j['nodes'][n]['name'] for n in model.skin['joints']]
        ids = {name: i for i, name in enumerate(names)}
        self.dense = np.zeros((len(model.pos), len(names)), np.float64)
        np.add.at(self.dense, (np.arange(len(model.pos))[:, None], model.joints), model.weights)
        self.sides = []
        for side in ['L', 'R']:
            h, t, s = [ids[name+'.'+side] for name in ['Hand', 'Thumb1', 'ThumbSupport']]
            mass = self.dense[:, h]+self.dense[:, t]+self.dense[:, s]
            active = mass > 0
            fraction = np.zeros(len(mass))
            fraction[active] = (self.dense[active, t]+self.dense[active, s])/mass[active]
            center = np.linalg.inv(model.ibm[t])[:3, 3]
            self.sides.append({'side': side, 'hand': h, 'thumb': t, 'helper': s,
                               'mass': mass, 'active': active, 'fraction': fraction, 'center': center})

    def evaluate(self, clip, t):
        model = self.trial.model
        local, world = self.trial.mixer.matrices(*self.trial.mixer.sample_local(clip, t))
        mats = world[model.skin['joints']] @ model.ibm
        blended = np.einsum('vk,vkij->vij', model.weights, mats[model.joints])
        positions = np.einsum('vij,vj->vi', blended[:, :3, :3], model.pos)+blended[:, :3, 3]
        normal_vectors = np.einsum('vij,vj->vi', blended[:, :3, :3], model.norm)
        original_positions = positions.copy()
        pure_thumb_rows = np.ones(len(model.pos), bool)
        report = []
        for side in self.sides:
            h, thumb, helper = [side[k] for k in ['hand', 'thumb', 'helper']]
            rows = np.flatnonzero(side['active'])
            fraction, mass = side['fraction'][rows], side['mass'][rows]
            p, n, center = model.pos[rows].astype(float), model.norm[rows].astype(float), side['center']
            for index in [h, thumb]:
                assert np.max(np.abs(mats[index, :3, :3].T@mats[index, :3, :3]-np.eye(3))) < 1e-8
                assert np.linalg.det(mats[index, :3, :3]) > .99999999
            hand_q = Rotation.from_matrix(mats[h, :3, :3])
            thumb_q = Rotation.from_matrix(mats[thumb, :3, :3])
            rotvec = (hand_q.inv()*thumb_q).as_rotvec()
            rotation = hand_q*Rotation.from_rotvec(fraction[:, None]*rotvec)
            ch = mats[h, :3, :3]@center+mats[h, :3, 3]
            ct = mats[thumb, :3, :3]@center+mats[thumb, :3, 3]
            # The declared pivot is shared. Interpolate only the observed
            # float32 inverse-bind residual so both endpoint maps stay exact.
            centers = ch[None, :]*(1-fraction[:, None])+ct[None, :]*fraction[:, None]
            pp = mass[:, None]*(centers+rotation.apply(p-center))
            nn = mass[:, None]*rotation.apply(n)
            old_p, old_n = np.zeros_like(pp), np.zeros_like(nn)
            for index in [h, thumb, helper]:
                old_p += self.dense[rows, index, None]*(p@mats[index, :3, :3].T+mats[index, :3, 3])
                old_n += self.dense[rows, index, None]*(n@mats[index, :3, :3].T)
            positions[rows] += pp-old_p
            normal_vectors[rows] += nn-old_n
            pure = side['active'] & (self.dense[:, h] == 0) & (self.dense[:, helper] == 0)
            pure_thumb_rows[side['active']] &= pure[side['active']]
            report.append({'side': side['side'], 'cmcPairAngleRadians': float(np.linalg.norm(rotvec)),
                           'observedSamePivotInverseBindResidualM': float(np.linalg.norm(ch-ct)),
                           'activeRows': len(rows), 'mixedHandCmcRows': int(np.sum((fraction > 0)&(fraction < 1))),
                           'pureThumbRowsWithoutOldTranslatedHelper': int(pure.sum()),
                           'pureThumbPathMaximumChangeM': float(np.max(np.linalg.norm(positions[pure]-original_positions[pure], axis=1), initial=0.))})
        normals = normal_vectors/np.maximum(np.linalg.norm(normal_vectors, axis=1, keepdims=True), 1e-15)
        paired = np.logical_or.reduce([s['active'] for s in self.sides])
        assert np.array_equal(positions[~paired], original_positions[~paired])
        return positions, normals, local, world, report, original_positions

    def event_field(self, event):
        rows = self.trial.model.faces[[event['face_a'], event['face_b']]]
        return [{'side': s['side'], 'faceVertexPairMass': s['mass'][rows].tolist(),
                 'faceVertexCmcFractionWithinHandThumb1Pair': s['fraction'][rows].tolist()}
                for s in self.sides if s['mass'][rows].max() > 0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis')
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
    with np.load(weights, allow_pickle=False) as z:
        trial.model.joints, trial.model.weights = z['joints'].astype(np.int64), z['weights'].copy()
    spherical = SphericalCmc(trial)
    context = Context(trial)
    mandatory = json.loads(mandatory_path.read_text())['witnesses']
    records, retests = [], []
    for clip, t in json.loads(inventory_path.read_text())['diagnosticPoses']:
        started = time.monotonic()
        positions, normals, local, world, mechanical, original = spherical.evaluate(clip, t)
        events, stats = C.scan(positions, trial.model.faces, trial.affected)
        strain = trial.strain(positions)
        row = {'clip': clip, 'time': t, 'events': list(events.values()), 'statistics': stats,
               'handEdgeStrain': strain, 'mechanicalChecks': mechanical,
               'maximumSurfaceChangeFromBranchLegacyHelperM': float(np.linalg.norm(positions-original, axis=1).max()),
               'elapsedSeconds': time.monotonic()-started}
        if clip == 'HandRanges' and 5.2 < t < 7.4:
            row['physicalEventContext'] = [{**context.event(e, positions), 'virtualSphericalField': spherical.event_field(e)} for e in events.values()]
        pairs = np.asarray(sorted(set(tuple(w['faces']) for w in mandatory if w['clip'] == clip and w['time'] == t)), np.int64)
        if len(pairs):
            fixed, fixed_stats = C.narrow(positions, trial.model.faces, pairs, trial.affected)
            retests.append({'clip': clip, 'time': t, 'testedPairs': pairs.tolist(), 'events': list(fixed.values()), 'statistics': fixed_stats})
        records.append(row)
        print(json.dumps({'clip': clip, 'time': t, 'events': len(events), 'minimumEdgeRatio': strain['minimum']['ratio'], 'maximumEdgeRatio': strain['maximum']['ratio']}), flush=True)
    summaries = []
    for row in records:
        if 'physicalEventContext' in row:
            summaries.append({'time': row['time'], 'events': len(row['events']),
                              'maximumTwoSidedPlaneExcursionM': max((v.get('twoSidedExcursionM', 0.) for e in row['physicalEventContext'] for v in e['posedPlaneDiagnostics'].values()), default=0.)})
    report = {'status': 'VIRTUAL_NONLINEAR_CMC_DIAGNOSTIC_NOT_AN_EXPORT_OR_APPROVAL',
              'inputSha256': inputs, 'codeSha256': sha(__file__),
              'fieldFormula': 'm=h+t+s; f=(t+s)/m; replace Hand/Thumb1/oldSupport contribution with m*(c + [Rhand*SLERP(I,Rhand^-1*Rthumb1,f)]*(p-c0)); retain Thumb2/3 and all other contributions exactly.',
              'fractionMeaning': 'Normalized CMC fraction within the Hand/Thumb1 pair after separately retaining distal Thumb2/3; the total anatomical thumb fraction also includes those unchanged distal contributions.',
              'sharedPivotTreatment': 'CMC is fixed. The <=floating-point inverse-bind discrepancy between its Hand and Thumb1 endpoint maps is linearly interpolated solely to preserve exact endpoints.',
              'originalAuthoredMotionAndAllPivotsUnchanged': True,
              'scope': 'All 26 unchanged diagnostic poses; complete hand versus entire mesh; all 46 mandatory witnesses. No additional support chain was authored.',
              'diagnosticPoseCount': len(records), 'poses': records, 'mandatoryWitnessRetests': retests,
              'oppositionSummary': summaries,
              'inputHashesUnchanged': inputs == {str(p.relative_to(ROOT)): sha(p) for p in [candidate, weights, semantics, mandatory_path, inventory_path]}}
    (args.out/'report.json').write_text(json.dumps(report, indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__ == '__main__':
    main()
