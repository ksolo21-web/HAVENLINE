#!/usr/bin/env python3
"""Trace cap ownership and real branch splits before changing a hand field.

Read-only diagnosis. The fixed endpoint ablations isolate physical causes;
they are not replacement motion ranges or approval poses.
"""
from pathlib import Path
import json
import numpy as np
from fit_thumb_motion import ROOT, Trial, C, sha
from classify_thumb_trial_contacts import Context
from fit_source_anatomy import Surface
from analyze_thumb_branch import inside
from fit_functional_thumb_opposition import Endpoint


def main():
    out=ROOT/'evidence/rig_v05/functional_thumb_opposition/root_cap_audit'
    out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    map_path=ROOT/'evidence/hand_weights/thumb_branch_v02d/ownership.npz'
    scope_path=ROOT/'local_rig/hand_repair_scope_v02.json'
    landmark_path=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    endpoint_path=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v01/report.json'
    pad_path=ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification/report.json'
    anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json'
    files=[candidate,weights,semantics,map_path,scope_path,landmark_path,endpoint_path,pad_path,anatomy_path]
    hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    trial=Trial(candidate,weights,semantics);model=trial.model;context=Context(trial)
    surface=object.__new__(Surface)
    surface.vertices=model.pos.astype(float);surface.faces=model.faces.astype(int)
    surface.triangles=surface.vertices[surface.faces]
    landmarks=json.loads(landmark_path.read_text())['hands']
    scopes=json.loads(scope_path.read_text())['slots']
    with np.load(map_path)as z:
        inverse=z['original_to_unique'].copy();owner=z['distal_owner'].copy()
        fractions=z['digit_weights'].copy();digit_names=z['digit_names'].tolist()
    split_rows=[]
    for slot in scopes:
        side,first,second=slot['name'].split('_');sign=1 if side=='L'else-1
        actual_root=float(np.min(np.array(slot['polygon_xz'])[:,0]*sign))
        def section(station,retain=False):
            contours=surface.section(0,station*sign)
            match=[];references=[]
            for digit in [first,second]:
                joints=landmarks[side]['digits'][digit]['joints']
                mcp=np.array(joints['MCP']['position']);tip=np.array(joints['tip']['position'])
                reference=mcp+(tip-mcp)*((station*sign-mcp[0])/(tip[0]-mcp[0]))
                labels=[i for i,row in enumerate(contours)if inside(reference[1:],row['segments'])]
                match.append(labels);references.append(reference.tolist())
            valid=all(len(v)==1 for v in match)
            record={'stationM':station,'valid':valid,'separated':valid and match[0][0]!=match[1][0],
                    'digitContours':match,'centerlineReferencesM':references}
            if retain:record['contours']=[{'id':i,**row}for i,row in enumerate(contours)if any(i in labels for labels in match)]
            return record
        lo,hi=actual_root-.0001,actual_root+.0003
        assert section(lo)['valid']and not section(lo)['separated'],(slot['name'],'not connected below root')
        assert section(hi)['separated'],(slot['name'],'not separated above root')
        for _ in range(14):
            mid=(lo+hi)/2;item=section(mid)
            assert item['valid'],(slot['name'],'ambiguous section',mid)
            if item['separated']:hi=mid
            else:lo=mid
        split_rows.append({'slot':slot['name'],'manifestRootMinOutwardXM':actual_root,
             'actualSectionSplitBracketM':[lo,hi],'oldCommonCoreStartM':.75775,
             'coreStartMinusActualSplitM':.75775-hi,
             'before':section(lo-.00005,True),'after':section(hi+.00005,True)})
    endpoints=json.loads(endpoint_path.read_text())['endpoints']
    pads=json.loads(pad_path.read_text())['sourcePadWitnesses']
    anatomy=json.loads(anatomy_path.read_text())
    pairs_by_case={'L_index':[[184282,184305],[184284,184305]],'R_index':[[184808,184937],[184808,184934]],
                   'L_little':[[181243,184748],[181243,184750]],'R_little':[[183210,185263],[183210,185264]]}
    cases=[]
    for case,pairs in pairs_by_case.items():
        side,target=case.split('_')
        selected=next(row for row in endpoints if row['side']==side and row['target']==target)['selected']
        parameters=np.array(selected['parametersRadians']);evaluator=Endpoint(trial,pads,side,target,anatomy)
        rows=[]
        for fi in sorted(set(f for pair in pairs for f in pair)):
            face=context.face(fi,model.pos);vertex_records=[]
            for row in model.faces[fi]:
                i=int(inverse[row]);label=int(owner[i]);f=fractions[i]
                foreign=float(f.sum()-f[label])if label>=0 else None
                vertex_records.append({'vertexId':int(row),'weldedRow':i,'restPositionM':model.pos[row].tolist(),
                    'declaredCoreOwner':digit_names[label]if label>=0 else None,'foreignCoreDigitMass':foreign,
                    'actualTotalDigitFractions':{digit_names[k]:float(v)for k,v in enumerate(f)if v>0}})
            rows.append({**face,'ownerAudit':vertex_records})
        ablations=[]
        for mode in ['unchanged_endpoint','target_mcp_yaw_zero_diagnostic','target_mcp_flex_zero_diagnostic','all_target_curl_zero_diagnostic']:
            parameters_trial=parameters.copy()
            if mode=='target_mcp_yaw_zero_diagnostic':parameters_trial[8]=0
            elif mode=='target_mcp_flex_zero_diagnostic':parameters_trial[5]=0
            elif mode=='all_target_curl_zero_diagnostic':parameters_trial[5:8]=0
            *_,world=evaluator.matrices(parameters_trial)
            p,n=trial.mixer.skin(world)
            events,stats=C.narrow(p,model.faces,np.asarray(pairs,np.int64),trial.affected)
            ablations.append({'mode':mode,'parametersRadians':parameters_trial.tolist(),'events':list(events.values()),
                'physicalContext':[context.event(event,p)for event in events.values()],'statistics':stats})
        cases.append({'case':case,'witnessFaces':rows,'knownPairAblations':ablations})
        print(json.dumps({'case':case,'tests':[{'mode':a['mode'],'events':len(a['events'])}for a in ablations]}),flush=True)
    report={'status':'READ_ONLY_CAUSE_AUDIT_NO_OWNERSHIP_OR_MOTION_CHANGED','inputSha256':hashes,'codeSha256':sha(__file__),
        'splitMethod':'Exact repaired triangle-plane sections, contour membership from each measured digit MCP-to-tip centerline; slot polygon provenance supplies a bracket. No fixed-Z owner classifier.',
        'slotSplits':split_rows,'cases':cases,
        'scopeCaveat':'A correctly owned wall can still hit a neighboring digit through the chosen motion. Before the rounded slot root, the surface remains joined and mixed root-web weights are not automatically erroneous.',
        'inputHashesUnchanged':hashes=={str(p.relative_to(ROOT)):sha(p)for p in files}}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__=='__main__':main()
