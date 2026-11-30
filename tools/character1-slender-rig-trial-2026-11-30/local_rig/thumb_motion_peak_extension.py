#!/usr/bin/env python3
"""Two explicitly bounded stronger-palmar diagnostic trials; no rig mutation."""
import json, time
from fit_thumb_motion import ROOT, Trial, C, sha

candidate = ROOT/'local_rig/character1-slender-rig-v05.glb'
proposal = ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz'
semantics = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
base = ROOT/'evidence/rig_v05/thumb_motion_fit'
inputs = {str(x.relative_to(ROOT)): sha(x) for x in [candidate, proposal, semantics]}
assert inputs[str(candidate.relative_to(ROOT))] == '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
assert inputs[str(proposal.relative_to(ROOT))] == 'b98028de02a8deee41ca16fe52790c7a0ef7d57b9371f162a9a5bbd56f1363e3'
trial = Trial(candidate, proposal, semantics)
inventory = json.loads((base/'report.json').read_text())['diagnosticPoses']
for tid, little in [(100, 1.25), (101, 1.40)]:
    folder = base/f'trial_{tid:02d}'
    folder.mkdir(exist_ok=True)
    target = folder/'complete-hand-diagnostics.json'
    if target.exists(): raise FileExistsError(target)
    records = []
    for clip, t in inventory:
        start = time.monotonic()
        positions = trial.pose(clip, t, .85, little, 0.)[0]
        events, stats = C.scan(positions, trial.model.faces, trial.affected)
        strain = trial.strain(positions)
        records.append({'clip': clip, 'time': t, 'events': list(events.values()), 'statistics': stats,
                        'handEdgeStrain': strain, 'elapsedSeconds': time.monotonic()-start})
        print(json.dumps({'id': tid, 'clip': clip, 'time': t, 'events': len(events),
                          'edgeMin': strain['minimum']['ratio'], 'edgeMax': strain['maximum']['ratio']}), flush=True)
    result = {'parameters': {'id': tid, 'indexPalmar': .85, 'littlePalmar': little, 'commonPalmarShift': 0.},
              'status': 'DIAGNOSTICS_ONLY_NOT_APPROVED', 'inputSha256': inputs, 'codeSha256': sha(__file__),
              'originalFitCodeSha256': sha(ROOT/'local_rig/fit_thumb_motion.py'),
              'diagnosticPoseCount': len(records), 'posesWithEvents': sum(bool(r['events']) for r in records),
              'totalEventOccurrences': sum(len(r['events']) for r in records),
              'unclassifiedDegeneratePairs': sum(r['statistics']['degenerate_pairs_unclassified'] for r in records),
              'maximumHandEdgeRatio': max(r['handEdgeStrain']['maximum']['ratio'] for r in records),
              'minimumHandEdgeRatio': min(r['handEdgeStrain']['minimum']['ratio'] for r in records), 'poses': records}
    result['inputHashesUnchanged'] = inputs == {str(x.relative_to(ROOT)): sha(x) for x in [candidate, proposal, semantics]}
    target.write_text(json.dumps(result, indent=2)+'\n')
    if not result['inputHashesUnchanged']: raise ValueError('Input changed')
