#!/usr/bin/env python3
"""Add physical plane/topology context to saved virtual thumb collisions.

All detected events remain events. Plane distances are not penetration depth,
and intersection length is not a severity score. No mesh or scan is changed.
"""
from collections import defaultdict, deque
from pathlib import Path
import argparse, json
import numpy as np
from fit_thumb_motion import ROOT, Trial, sha


class Context:
    def __init__(self, trial):
        self.trial = trial
        self.model = trial.model
        _, inverse = np.unique(self.model.pos, axis=0, return_inverse=True)
        self.welded_faces = inverse[self.model.faces]
        edge_faces = defaultdict(list)
        for fi, face in enumerate(self.welded_faces):
            for a, b in ((face[0], face[1]), (face[1], face[2]), (face[2], face[0])):
                edge_faces[tuple(sorted((int(a), int(b))))].append(fi)
        self.adj = defaultdict(set)
        for fs in edge_faces.values():
            for a in fs:
                self.adj[a].update(b for b in fs if a != b)
        self.distance_cache = {}
        with np.load(ROOT/'local_rig/hand_repair_candidate_v02.repair-face-map.npz') as z:
            self.original_faces = z['retained_source_face_ids'].copy()
        with np.load(ROOT/'local_rig/hand_repair_append_arrays_v02.npz') as z:
            self.source_faces = z['new_face_source_ids'].copy()
            self.cap = z['new_face_is_inner_wall'].copy()
        self.joint_names = [self.model.j['nodes'][n]['name'] for n in self.model.skin['joints']]

    def graph_distance(self, a, b, limit=8):
        key = tuple(sorted((a, b)))
        if key in self.distance_cache:
            return self.distance_cache[key]
        seen = {a}; queue = deque([(a, 0)])
        answer = None
        while queue:
            f, d = queue.popleft()
            if f == b:
                answer = d; break
            if d >= limit: continue
            for n in self.adj[f]:
                if n not in seen:
                    seen.add(n); queue.append((n, d+1))
        self.distance_cache[key] = answer
        return answer

    def face(self, f, positions):
        ids = self.model.faces[f]
        rest = self.model.pos[ids]
        influences = []
        for vertex in ids:
            influences.append({self.joint_names[j]: float(w) for j, w in
                zip(self.model.joints[vertex], self.model.weights[vertex]) if w > 0})
        if f < len(self.original_faces):
            provenance = {'type': 'retained_original_surface', 'sourceFaceId': int(self.original_faces[f])}
        else:
            local = f-len(self.original_faces)
            provenance = {'type': 'authored_inner_wall' if self.cap[local] else 'clipped_original_surface',
                          'newFaceIndex': local, 'sourceFaceId': int(self.source_faces[local])}
        return {'faceId': f, 'vertexIds': ids.tolist(), 'restPositionsM': rest.tolist(),
                'posedPositionsM': positions[ids].tolist(), 'restAxisSpanM': np.ptp(rest, axis=0).tolist(),
                'restEdgeLengthsM': np.linalg.norm(rest-np.roll(rest, 1, axis=0), axis=1).tolist(),
                'weightsPerVertex': influences, 'provenance': provenance}

    @staticmethod
    def planes(a, b):
        a, b = np.asarray(a, dtype=np.float64), np.asarray(b, dtype=np.float64)
        def one(plane, points):
            n = np.cross(plane[1]-plane[0], plane[2]-plane[0])
            length = np.linalg.norm(n)
            if length <= 1e-14:
                return {'degenerate': True, 'twiceAreaM2': float(length)}
            n /= length
            dist = (points-plane[0])@n
            lo, hi = float(dist.min()), float(dist.max())
            return {'unitNormal': n.tolist(), 'signedVertexDistancesM': dist.tolist(),
                    'minimumM': lo, 'maximumM': hi, 'maximumAbsoluteM': float(np.abs(dist).max()),
                    'twoSidedExcursionM': max(0., min(hi, -lo)), 'twiceAreaM2': float(length)}
        return {'verticesBToPlaneA': one(a, b), 'verticesAToPlaneB': one(b, a)}

    def event(self, event, positions):
        a, b = int(event['face_a']), int(event['face_b'])
        shared = sorted(map(int, set(self.welded_faces[a]) & set(self.welded_faces[b])))
        distance = self.graph_distance(a, b)
        if shared:
            relation = 'shares_rest_surface_corner_or_edge; local_fold_event_retained'
        elif distance is not None:
            relation = 'nearby_on_same_rest_surface; crossing_event_retained'
        else:
            relation = 'no_shared_rest_corner_and_more_than_8_edge_steps; contact_event_retained'
        return {'detectedEvent': event, 'restTopologyRelation': relation,
                'sharedRestWeldedCorners': shared, 'restEdgeAdjacencyStepsAtMost8': distance,
                'faceA': self.face(a, positions), 'faceB': self.face(b, positions),
                'restPlaneDiagnostics': self.planes(self.model.pos[self.model.faces[a]], self.model.pos[self.model.faces[b]]),
                'posedPlaneDiagnostics': self.planes(positions[self.model.faces[a]], positions[self.model.faces[b]])}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--trials', type=int, nargs='+', default=[0, 31, 34])
    p.add_argument('--out', type=Path, default=ROOT/'evidence/rig_v05/thumb_motion_fit/contact_context')
    args = p.parse_args()
    args.out = args.out.resolve()
    candidate = ROOT/'local_rig/character1-slender-rig-v05.glb'
    proposal = ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz'
    semantics = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    inputs = {str(x.relative_to(ROOT)): sha(x) for x in [candidate, proposal, semantics]}
    trial = Trial(candidate, proposal, semantics)
    context = Context(trial)
    args.out.mkdir(parents=True, exist_ok=True)
    summary = {'status': 'PHYSICAL_CONTEXT_ONLY_ALL_EVENTS_RETAINED_NOT_APPROVED',
        'inputSha256': inputs, 'codeSha256': sha(__file__),
        'warning': 'Triangle intersection length and signed plane excursions are geometric diagnostics, not solid penetration depth or a character-quality score.',
        'trials': []}
    for tid in args.trials:
        source = ROOT/f'evidence/rig_v05/thumb_motion_fit/trial_{tid:02d}/complete-hand-diagnostics.json'
        report = json.loads(source.read_text())
        params = report['parameters']
        args_tuple = [params[x] for x in ['indexPalmar', 'littlePalmar', 'commonPalmarShift']]
        records = []
        for pose in report['poses']:
            if not pose['events']: continue
            positions = trial.pose(pose['clip'], pose['time'], *args_tuple)[0]
            records.append({'clip': pose['clip'], 'time': pose['time'],
                'events': [context.event(e, positions) for e in pose['events']]})
        out = args.out/f'trial_{tid:02d}-physical-context.json'
        out.write_text(json.dumps({'parameters': params, 'sourceReportSha256': sha(source), 'poses': records}, indent=2)+'\n')
        target = [r for r in records if r['clip'] == 'HandRanges' and 5.2 < r['time'] < 7.4]
        row = {'id': tid, 'output': str(out.relative_to(ROOT)), 'sha256': sha(out),
               'oppositionPoseSummaries': [{'time': r['time'], 'events': len(r['events']),
                    'sharedCornerEvents': sum(bool(e['sharedRestWeldedCorners']) for e in r['events']),
                    'nonlocalBy8StepGraphEvents': sum(e['restEdgeAdjacencyStepsAtMost8'] is None for e in r['events']),
                    'maximumTwoSidedPlaneExcursionM': max((x.get('twoSidedExcursionM', 0) for e in r['events'] for x in e['posedPlaneDiagnostics'].values()), default=0.)}
                   for r in target]}
        summary['trials'].append(row)
        print(json.dumps(row), flush=True)
    summary['inputHashesUnchanged'] = inputs == {str(x.relative_to(ROOT)): sha(x) for x in [candidate, proposal, semantics]}
    (args.out/'summary.json').write_text(json.dumps(summary, indent=2)+'\n')
    if not summary['inputHashesUnchanged']: raise ValueError('Inputs changed')


if __name__ == '__main__': main()
