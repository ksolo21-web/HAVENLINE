#!/usr/bin/env python3
"""Run declared additional thumb parameter trials on the unchanged full pose set."""
import argparse, json, time
from fit_thumb_motion import ROOT, Trial, C, GLB, sha


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ids', nargs='+', type=int, default=[17, 6])
    args = parser.parse_args()
    base = ROOT/'evidence/rig_v05/thumb_motion_fit'
    candidate = ROOT/'local_rig/character1-slender-rig-v05.glb'
    proposal = ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz'
    semantics = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    inputs = {str(x.relative_to(ROOT)): sha(x) for x in [candidate, proposal, semantics]}
    assert inputs[str(candidate.relative_to(ROOT))] == '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
    assert inputs[str(proposal.relative_to(ROOT))] == 'b98028de02a8deee41ca16fe52790c7a0ef7d57b9371f162a9a5bbd56f1363e3'
    report = json.loads((base/'report.json').read_text())
    screening = {r['id']: r for r in json.loads((base/'known-pair-screen.json').read_text())}
    trial = Trial(candidate, proposal, semantics)
    frozen = GLB(candidate)
    names = [frozen.j['nodes'][n]['name'] for n in frozen.skin['joints']]
    old = json.loads((ROOT/'critic_evidence/rig_v04/collision_quick/frozen-physical-witnesses.json').read_text())['witnesses']
    def selected(model):
        return sorted((w['clip'], w['time'], tuple(w['candidate_face_ids'])) for w in old if w['clip'] == 'HandRanges' and any(
            'thumb' in names[j].lower() for f in w['candidate_face_ids'] for v in model.faces[f]
            for j, weight in zip(model.joints[v], model.weights[v]) if weight > .1))
    audit = {'oldWitnessesFromOriginalWeights': selected(frozen), 'oldWitnessesFromProposedWeights': selected(trial.model)}
    audit['exactSameWitnessSet'] = audit['oldWitnessesFromOriginalWeights'] == audit['oldWitnessesFromProposedWeights']
    (base/'known-pair-selection-audit.json').write_text(json.dumps(audit, indent=2)+'\n')
    assert audit['exactSameWitnessSet'], 'Old witness selection changed with proposal'
    results = []
    for tid in args.ids:
        row = screening[tid]
        parameters = {k: row[k] for k in ['id', 'indexPalmar', 'littlePalmar', 'commonPalmarShift']}
        param = [parameters[k] for k in ['indexPalmar', 'littlePalmar', 'commonPalmarShift']]
        folder = base/f'trial_{tid:02d}'
        folder.mkdir(exist_ok=True)
        target = folder/'complete-hand-diagnostics.json'
        if target.exists(): raise FileExistsError(target)
        records = []
        for clip, t in report['diagnosticPoses']:
            start = time.monotonic()
            positions = trial.pose(clip, t, *param)[0]
            events, stats = C.scan(positions, trial.model.faces, trial.affected)
            strain = trial.strain(positions)
            records.append({'clip': clip, 'time': t, 'events': list(events.values()), 'statistics': stats,
                            'handEdgeStrain': strain, 'elapsedSeconds': time.monotonic()-start})
            print(json.dumps({'trial': tid, 'clip': clip, 'time': t, 'events': len(events), 'edgeMin': strain['minimum']['ratio'], 'edgeMax': strain['maximum']['ratio']}), flush=True)
        result = {'parameters': parameters, 'inputSha256': inputs, 'codeSha256': sha(__file__),
                  'originalFitCodeSha256': sha(ROOT/'local_rig/fit_thumb_motion.py'),
                  'diagnosticPoseCount': len(records), 'posesWithEvents': sum(bool(r['events']) for r in records),
                  'totalEventOccurrences': sum(len(r['events']) for r in records),
                  'unclassifiedDegeneratePairs': sum(r['statistics']['degenerate_pairs_unclassified'] for r in records),
                  'maximumHandEdgeRatio': max(r['handEdgeStrain']['maximum']['ratio'] for r in records),
                  'minimumHandEdgeRatio': min(r['handEdgeStrain']['minimum']['ratio'] for r in records), 'poses': records}
        target.write_text(json.dumps(result, indent=2)+'\n')
        results.append({k: v for k, v in result.items() if k != 'poses'})
    unchanged = inputs == {str(x.relative_to(ROOT)): sha(x) for x in [candidate, proposal, semantics]}
    (base/'extended-trials-report.json').write_text(json.dumps({'status': 'DIAGNOSTICS_ONLY_NOT_APPROVED', 'inputHashesUnchanged': unchanged, 'trials': results}, indent=2)+'\n')
    if not unchanged: raise ValueError('Inputs changed')


if __name__ == '__main__': main()
