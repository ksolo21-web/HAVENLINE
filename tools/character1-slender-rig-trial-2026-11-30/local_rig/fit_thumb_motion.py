#!/usr/bin/env python3
"""Bounded virtual thumb CMC/opposition trials on immutable v05 and proposed weights.

Preserves all original clip timing/yaw/curl ranges. No core builder or GLB is
changed. Known-pair screening is followed by complete hand-vs-full-mesh scans
at the full declared diagnostic pose inventory; this is not dense-cycle approval.
"""
from pathlib import Path
import argparse, hashlib, itertools, json, sys, time
import numpy as np
from scipy.spatial.transform import Rotation as R

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/'pipeline_tools'))
from offline_transition_mixer import GLB, OfflineMixer
sys.path.insert(0, str(ROOT/'recovered_checkpoint/pipeline_tools'))
import full_surface_delta_scan as C


def sha(path): return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def smooth(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)
def pulse(t, start, end):
    u = (t-start)/(end-start)
    return float(np.sin(np.pi*u)**2) if 0 <= u <= 1 else 0.


class Trial:
    def __init__(self, candidate, proposal, semantics):
        self.model = GLB(candidate)
        self.mixer = OfflineMixer(self.model)
        self.names = {n.get('name'): i for i, n in enumerate(self.model.j['nodes']) if n.get('name')}
        self.frames = json.loads(Path(semantics).read_text())['finger_rest_frames']
        with np.load(proposal, allow_pickle=False) as z:
            self.model.joints = z['joints'].astype(np.int64)
            self.model.weights = z['weights'].copy()
        if self.model.joints.shape != (len(self.model.pos), 4) or np.max(np.abs(self.model.weights.sum(1)-1)) > 2e-6:
            raise ValueError('Invalid proposed weights')
        descendants = set()
        stack = [self.names['Hand.L'], self.names['Hand.R']]
        while stack:
            i = stack.pop()
            if i in descendants: continue
            descendants.add(i); stack.extend(self.model.j['nodes'][i].get('children', []))
        skin_mask = np.array([n in descendants for n in self.model.skin['joints']])
        hand_vertices = (skin_mask[self.model.joints] & (self.model.weights > 0)).any(1)
        p = self.model.pos
        declared = (np.abs(p[:, 0]) >= .63) & (np.abs(p[:, 0]) <= .89) & (p[:, 1] >= .35) & (p[:, 1] <= .51) & (p[:, 2] >= -.13) & (p[:, 2] <= .095)
        self.affected = (hand_vertices | declared)[self.model.faces].any(1)
        self.hand_rows = np.unique(self.model.faces[self.affected])
        faces = self.model.faces[self.affected]
        self.edges = np.unique(np.sort(np.concatenate((faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]])), axis=1), axis=0)
        self.rest, _ = self.model.pose()
        self.rest_lengths = np.linalg.norm(self.rest[self.edges[:, 1]]-self.rest[self.edges[:, 0]], axis=1)
        keep = self.rest_lengths > 1e-8
        self.edges, self.rest_lengths = self.edges[keep], self.rest_lengths[keep]

    def pose(self, clip, t, index_palmar, little_palmar, shift):
        tr, q, scale = self.mixer.sample_local(clip, t)
        oi, ol = pulse(t, 5.2, 6.3), pulse(t, 6.3, 7.4)
        altered = clip == 'HandRanges' and (oi+ol > 0) and (index_palmar != .4 or little_palmar != .5 or shift != 0)
        if altered:
            closure, spread = pulse(t, 1.8, 3.6), pulse(t, 3.8, 5.0)
            delta = (index_palmar-.4)*oi + (little_palmar-.5)*ol
            for side, sign in [('L', 1), ('R', -1)]:
                node = self.names['Thumb1.'+side]
                axis = np.asarray(self.frames['Thumb1.'+side]['positive_flexion_axis_world'])
                yaw = R.from_rotvec([0, sign*(.90*closure+.64*oi+1.20*ol-.25*spread), 0])
                q[node] = (yaw*R.from_rotvec(axis*delta)*yaw.inv()*R.from_quat(q[node])).as_quat()
                tr[node] += [0, -shift*(oi+ol), 0]
            # Same existing corrective formula, recalculated after the new CMC.
            # This is required to represent what build_motion.correctives would do.
            _, worlds = self.mixer.matrices(tr, q, scale)
            for side in ['L', 'R']:
                hand = R.from_matrix(worlds[self.names['Hand.'+side], :3, :3])
                thumb = R.from_matrix(worlds[self.names['Thumb1.'+side], :3, :3])
                angle = (hand.inv()*thumb).magnitude()
                world_shift = hand.apply([0, -.0045*smooth(angle/.90), 0])
                node = self.names['ThumbSupport.'+side]
                tr[node] = self.mixer.translation[node] + thumb.inv().apply(world_shift)
        local, worlds = self.mixer.matrices(tr, q, scale)
        positions, normals = self.mixer.skin(worlds)
        return positions, normals, local, worlds

    def strain(self, positions):
        lengths = np.linalg.norm(positions[self.edges[:, 1]]-positions[self.edges[:, 0]], axis=1)
        ratio = lengths/self.rest_lengths
        out = {}
        for name, index in [('minimum', int(np.argmin(ratio))), ('maximum', int(np.argmax(ratio)))]:
            edge = self.edges[index]
            out[name] = {'ratio': float(ratio[index]), 'restLength': float(self.rest_lengths[index]),
                         'posedLength': float(lengths[index]), 'vertices': edge.tolist(),
                         'restPositions': self.model.pos[edge].tolist(), 'posedPositions': positions[edge].tolist()}
        return out


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--candidate', type=Path, default=ROOT/'local_rig/character1-slender-rig-v05.glb')
    p.add_argument('--proposal', type=Path, default=ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz')
    p.add_argument('--semantics', type=Path, default=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json')
    p.add_argument('--out', type=Path, default=ROOT/'evidence/rig_v05/thumb_motion_fit')
    p.add_argument('--top-n', type=int, default=3)
    args = p.parse_args()
    inputs = {str(p): sha(p) for p in [args.candidate, args.proposal, args.semantics]}
    if inputs[str(args.candidate)] != '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838':
        raise ValueError('This experiment is locked to frozen v05')
    args.out.mkdir(parents=True, exist_ok=True)
    trial = Trial(args.candidate, args.proposal, args.semantics)
    names = [trial.model.j['nodes'][n].get('name', '') for n in trial.model.skin['joints']]
    witnesses_path = ROOT/'critic_evidence/rig_v04/collision_quick/frozen-physical-witnesses.json'
    witnesses = json.loads(witnesses_path.read_text())['witnesses']
    old = [w for w in witnesses if w['clip'] == 'HandRanges' and any(
        'thumb' in names[j].lower() for f in w['candidate_face_ids'] for v in trial.model.faces[f]
        for j, weight in zip(trial.model.joints[v], trial.model.weights[v]) if weight > .1)]
    keys = sorted({(w['clip'], w['time']) for w in old})
    inventory = sorted(set([('HandRanges', t) for t in
        [0., .9, 2.7, 4.4, 5.2, 5.475, 5.75, 6.025, 6.3, 6.575, 6.85, 7.125, 7.4, 8.4, 9.4]]
        + [('FingerProbe', .5+.6*i) for i in range(10)] + [('FingerProbe', 7.1)]
        + [(w['clip'], w['time']) for w in witnesses if w['clip'] in ['HandRanges', 'FingerProbe']]))
    params = [(.4, .5, 0.)] + list(itertools.product([.55, .70, .85, 1.0], [.65, .80, .95, 1.10], [0., .003, .006]))
    screening = []
    all_mask = np.ones(len(trial.model.faces), bool)
    for index, param in enumerate(params):
        positions = {k: trial.pose(*k, *param)[0] for k in keys}
        events = []
        for w in old:
            pair = np.array(w['candidate_face_ids'], np.int64).reshape(1, 2)
            hit, stats = C.narrow(positions[(w['clip'], w['time'])], trial.model.faces, pair, all_mask)
            if hit:
                events.append({'clip': w['clip'], 'time': w['time'], 'events': list(hit.values())})
        row = {'id': index, 'indexPalmar': param[0], 'littlePalmar': param[1], 'commonPalmarShift': param[2],
               'knownPairsTested': len(old), 'knownPairsRemaining': len(events), 'events': events,
               'maximumKnownIntersectionLength': max([e['intersection_length_m'] for x in events for e in x['events']], default=0.)}
        screening.append(row)
        print(json.dumps({k: v for k, v in row.items() if k != 'events'}), flush=True)
    (args.out/'known-pair-screen.json').write_text(json.dumps(screening, indent=2)+'\n')
    ranked = sorted(screening, key=lambda x: (x['knownPairsRemaining'], x['maximumKnownIntersectionLength'],
                                             x['commonPalmarShift'], x['indexPalmar']+x['littlePalmar']))
    report = {'status': 'VIRTUAL_TRIALS_IN_PROGRESS', 'inputSha256': inputs, 'codeSha256': sha(__file__),
              'collisionModuleSha256': sha(Path(C.__file__)), 'conservativeAabbSha256': sha(Path(C.conservative_aabb.__file__)),
              'scope': 'Complete hand-influenced/bounded hand faces versus every triangle in the entire mesh at the declared diagnostic inventory. No blind adjacency exclusions; existing conservative broadphase/narrowphase used unchanged.',
              'handAffectedFaces': int(trial.affected.sum()), 'handReferencedRows': len(trial.hand_rows),
              'totalMeshFaces': len(trial.model.faces), 'diagnosticPoses': inventory,
              'preserved': ['Source rest geometry', 'Yaw coefficients0.64/1.20 and all original pulse intervals',
                            'All original non-opposition motion ranges', 'Proposed per-digit total support weights'],
              'qualityApproval': 'NO_DENSE_CYCLE_RENDERED_OR_INDEPENDENT_APPROVAL', 'trials': []}
    # Baseline remains in the full scan even if a new parameter screens better.
    selected = [screening[0]] + [r for r in ranked if r['id'] != 0][:args.top_n]
    for row in selected:
        param = (row['indexPalmar'], row['littlePalmar'], row['commonPalmarShift'])
        folder = args.out/f"trial_{row['id']:02d}"
        folder.mkdir(exist_ok=True)
        records = []
        for clip, t in inventory:
            start = time.monotonic()
            positions, normals, local, worlds = trial.pose(clip, t, *param)
            events, stats = C.scan(positions, trial.model.faces, trial.affected)
            strain = trial.strain(positions)
            records.append({'clip': clip, 'time': t, 'events': list(events.values()), 'statistics': stats,
                            'handEdgeStrain': strain, 'elapsedSeconds': time.monotonic()-start})
            print(json.dumps({'fullHandTrial': row['id'], 'clip': clip, 'time': t, 'events': len(events),
                              'unclassifiedDegeneratePairs': stats['degenerate_pairs_unclassified'],
                              'edgeMin': strain['minimum']['ratio'], 'edgeMax': strain['maximum']['ratio']}), flush=True)
        result = {'parameters': {k: row[k] for k in ['id', 'indexPalmar', 'littlePalmar', 'commonPalmarShift']},
                  'diagnosticPoseCount': len(records), 'posesWithEvents': sum(bool(r['events']) for r in records),
                  'totalEventOccurrences': sum(len(r['events']) for r in records),
                  'unclassifiedDegeneratePairs': sum(r['statistics']['degenerate_pairs_unclassified'] for r in records),
                  'maximumHandEdgeRatio': max(r['handEdgeStrain']['maximum']['ratio'] for r in records),
                  'minimumHandEdgeRatio': min(r['handEdgeStrain']['minimum']['ratio'] for r in records),
                  'poses': records}
        (folder/'complete-hand-diagnostics.json').write_text(json.dumps(result, indent=2)+'\n')
        report['trials'].append({k: v for k, v in result.items() if k != 'poses'})
        (args.out/'report.partial.json').write_text(json.dumps(report, indent=2)+'\n')
        if row['id'] != 0 and result['totalEventOccurrences'] == 0 and result['unclassifiedDegeneratePairs'] == 0:
            report['diagnosticCollisionClearTrial'] = row['id']
            break
    report['inputHashesUnchanged'] = inputs == {str(p): sha(p) for p in [args.candidate, args.proposal, args.semantics]}
    report['status'] = 'BOUNDED_VIRTUAL_DIAGNOSTICS_COMPLETE_NOT_APPROVED'
    (args.out/'report.json').write_text(json.dumps(report, indent=2)+'\n')
    if not report['inputHashesUnchanged']:
        raise ValueError('Frozen trial input changed')


if __name__ == '__main__': main()
