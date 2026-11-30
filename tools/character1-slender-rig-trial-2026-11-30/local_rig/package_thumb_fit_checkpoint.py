#!/usr/bin/env python3
"""Freeze reproducible, explicitly unapproved thumb experiments and witnesses."""
import json
from fit_thumb_motion import ROOT, Trial, sha

base = ROOT/'evidence/rig_v05/thumb_motion_fit'
candidate = ROOT/'local_rig/character1-slender-rig-v05.glb'
proposal = ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz'
semantics = ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
trial = Trial(candidate,proposal,semantics)
inventory = json.loads((base/'report.json').read_text())['diagnosticPoses']
audit = json.loads((base/'known-pair-selection-audit.json').read_text())
assert audit['exactSameWitnessSet']
rows = []
for tid in [0,6,17,31,34,43,100,101]:
    path = base/f'trial_{tid:02d}/complete-hand-diagnostics.json'
    r = json.loads(path.read_text())
    opposition = [p for p in r['poses'] if p['clip']=='HandRanges' and 5.2<p['time']<7.4]
    rows.append({'parameters':r['parameters'],'diagnosticReport':str(path.relative_to(ROOT)),
        'sha256':sha(path),'diagnosticPoseCount':r['diagnosticPoseCount'],
        'totalEventOccurrences':r['totalEventOccurrences'],
        'opposition': [{'time':p['time'],'eventCount':len(p['events']), 'minimumHandEdgeRatio':p['handEdgeStrain']['minimum']['ratio'],
                        'maximumHandEdgeRatio':p['handEdgeStrain']['maximum']['ratio']} for p in opposition]})

witnesses=[]
for clip,t,pair in audit['oldWitnessesFromOriginalWeights']:
    witnesses.append({'reason':'original frozen thumb witness; selection audited unchanged by proposed weights','clip':clip,'time':t,'faces':pair})
for t in [5.475,6.025]:
    for a in [182028,182029,182030,182058]:
        witnesses.append({'reason':'new onset-quarter cap fold from trial31/34; preserve independently of future weights','clip':'HandRanges','time':t,'faces':[a,184929]})
best_report=json.loads((base/'trial_101/complete-hand-diagnostics.json').read_text())
for p in best_report['poses']:
    if p['clip']=='HandRanges' and p['time'] in [6.575,6.85,7.125]:
        for e in p['events']:
            witnesses.append({'reason':'residual failed contact in best measured little-opposition peak trial101','clip':p['clip'],'time':p['time'],'faces':[e['face_a'],e['face_b']]})
for witness in witnesses:
    witness['restVertexIds']=trial.model.faces[witness['faces']].tolist()
    witness['restPositionsM']=trial.model.pos[trial.model.faces[witness['faces']]].tolist()
wp=base/'mandatory-thumb-retest-witnesses.json'
wp.write_text(json.dumps({'basisSha256':sha(candidate),'sameGeometryRequiredOrActualCorrespondence':'Vertex/face IDs are valid only for the exact v02 repaired basis; preserve listed rest triangles when remapping.',
    'diagnosticInventory':inventory,'witnesses':witnesses},indent=2)+'\n')

package={'status':'UNAPPROVED_VIRTUAL_CONTROL_ONLY_NO_EXPORTED_CANDIDATE',
    'selectionMeaning':'Trial101 has the fewest little-opposition peak events and smallest maximum two-sided plane excursion among the executed parameter set. It is not a global quality optimum: quarter-phase thumb folds persist and local strain rises. Do not adopt without the new topology field and full retest.',
    'candidate':{'path':str(candidate.relative_to(ROOT)),'sha256':sha(candidate)},
    'weights':{'path':str(proposal.relative_to(ROOT)),'sha256':sha(proposal),'distalFlexGate':[.5,.95],'removeThumbSupport':False},
    'semantics':{'path':str(semantics.relative_to(ROOT)),'sha256':sha(semantics)},
    'motionParameters':{'id':101,'indexPalmarRadians':.85,'littlePalmarRadians':1.40,'commonPalmarShiftMetres':0.,
        'preservedYawRadians':[.64,1.20],'preservedPulseIntervals':[[5.2,6.3],[6.3,7.4]],
        'pulse':'sin(pi*(t-start)/(end-start))**2 inside interval, zero outside',
        'composition':'q_new = yaw * Rot(positive_flexion_axis_world * delta) * inverse(yaw) * q_original; delta=(indexPalmar-.4)*indexPulse+(littlePalmar-.5)*littlePulse. Recalculate existing ThumbSupport world correction exactly as Trial.pose does.',
        'implementation':str((ROOT/'local_rig/fit_thumb_motion.py').relative_to(ROOT)),
        'implementationSha256':sha(ROOT/'local_rig/fit_thumb_motion.py')},
    'mandatoryWitnesses':{'path':str(wp.relative_to(ROOT)),'sha256':sha(wp)},
    'testedScope':'Every hand-influenced/bounded hand face versus all triangles, at the same26 diagnostic poses. Original meshes never mutated. This is not120Hz cycle coverage, an exported animation test, a renderer review or independent quality approval.',
    'currentBlockers':['All tested motion parameter sets retain actual triangle events.',
        'Non-thumb cap-root leakage from the old preserved Thumb ownership field requires a separately frozen full10-owner topology solve.',
        'Local cap refinement alone did not eliminate the Ring top/wall fold.',
        'Retest all old success/failure witnesses after any new field and exported candidate.'],
    'trials':rows}
bp=base/'best_measured_peak_trial.json'
bp.write_text(json.dumps(package,indent=2)+'\n')
(base/'THUMB_FIT_CHECKPOINT.md').write_text('''# Thumb motion fitting checkpoint — no approval

The frozen v05 model and the `.5–.95` thumb-web weight proposal were evaluated without editing either input. The seven original thumb witnesses were selected from the original frozen weights; their set is exactly unchanged by the proposed weights. Every executed full trial uses the same 26 poses and complete hand-vs-entire-mesh collision scope.

The original proposal leaves 97 events at the little-opposition peak. Trial34 (.85/1.10 rad palmar composition, no root shift) reduces that count to46; trial100 (.85/1.25) has31; trial101 (.85/1.40) has21. These are triangle-event counts, not a penetration score. Trial101 still has root folds, up to2.715 mm smaller-side plane excursion, and five events at each little-opposition quarter. Its maximum hand-edge ratio at the peak is3.792. It is a reproducible experimental control, not an approved motion or recommendation to increase rotation further.

The four introduced index-opposition-quarter pairs are182028/184929,182029/184929,182030/184929 and182058/184929 at5.475 and6.025 s. They are local cap/top folds2–3 edge-adjacency steps apart, with .34–.82% remote Thumb1.R weight. The larger plane excursion is only.01749 mm and the opposite cap-plane excursion is.000370 mm. They remain events and are mandatory retest witnesses. Do not remove them by filtering on new weights.

The separate Ring pair183271/185389 is local top-versus-wall, shares a corner, and is two edge steps apart. Its wall spans23.849 mm inY. The 5.225 mm intersection segment at FingerProbe4.7 is not penetration depth: opposite plane crossings are about.0000479 mm and.003861 mm. A conforming3 mm local refinement preserves topology and outside geometry but does not clear the posed fold. Its evidence remains under `../local_cap_refinement_proof` and must not be generalized as a repair.

Next dependency: a separate v02c full ten-digit topology field, with distal start.75775 and without preserving the previous Thumb activation map. Preserve v02b and every prior success/failure witness. The old field's remote thumb motion should be corrected before increasing amplitudes to compensate for non-thumb surfaces. No source geometry, source materials, model binary, active builder, or installed skill was modified by these trials.

## Replay

Run `python local_rig/fit_thumb_motion.py --top-n3` for the initial grid and selected trials, `python local_rig/extend_thumb_motion_trials.py --ids17 6` for the two translation alternatives, and `python local_rig/thumb_motion_peak_extension.py` for trials100/101. Replay these commands in a separate copy of the task work tree with the generated trial output directories absent; frozen trial files must not be overwritten. `Trial.pose()` in `local_rig/fit_thumb_motion.py` is the exact virtual pose definition. Run `python local_rig/classify_thumb_trial_contacts.py --trials0 31 34 17 6 100 101` to reproduce plane and rest-topology context. Separate flags and their values with a space as shown in each script's `--help`.

`best_measured_peak_trial.json` records every input/code hash, exact parameters, tested scope and blockers. `mandatory-thumb-retest-witnesses.json` retains original, onset-quarter and residual peak triangles with rest coordinates. No export or runtime-ready claim follows from these virtual results.
'''.replace('--top-n3','--top-n 3').replace('--ids17','--ids 17').replace('--trials0','--trials 0'))
print(json.dumps({'bestPackage':str(bp.relative_to(ROOT)),'sha256':sha(bp),'mandatoryWitnesses':len(witnesses),'witnessSha256':sha(wp)}))
