#!/usr/bin/env python3
"""Test a measured thumb-branch partition before one bounded pronation control.

No joint pivot, original yaw/flex range, source geometry or frozen GLB changes.
The new thumb partition adds no four-weight truncation. Its input harmonic
field's existing four-weight packing loss is separately and explicitly recorded.
"""
from pathlib import Path
import json,time
import numpy as np
from scipy.spatial.transform import Rotation as R
from fit_thumb_midpoint import ROOT,GLB,field_from_map,make_weights
from fit_thumb_motion import Trial,C,pulse,sha,smooth
from classify_thumb_trial_contacts import Context


def evaluate_pose(trial,clip,t,pronation,anatomy):
    tr,q,scale=trial.mixer.sample_local(clip,t)
    _,before=trial.mixer.matrices(tr,q,scale)
    amount = (pulse(t,5.2,6.3)+pulse(t,6.3,7.4)) if clip=='HandRanges' else 0.
    if pronation and amount>0:
        for entry in anatomy['sides']:
            side=entry['side'];node=trial.names['Thumb1.'+side]
            axis=np.array(entry['measuredMetacarpalAxisCmcToMcp'])
            angle=entry['sourceJustifiedPronation']['boundedDiagnosticAngleRadians']*amount
            q[node]=(R.from_quat(q[node])*R.from_rotvec(axis*angle)).as_quat()
        _,world=trial.mixer.matrices(tr,q,scale)
        for side in ['L','R']:
            h=R.from_matrix(world[trial.names['Hand.'+side],:3,:3])
            thumb=R.from_matrix(world[trial.names['Thumb1.'+side],:3,:3])
            angle=(h.inv()*thumb).magnitude();shift=h.apply([0,-.0045*smooth(angle/.90),0])
            support=trial.names['ThumbSupport.'+side]
            tr[support]=trial.mixer.translation[support]+thumb.inv().apply(shift)
    local,world=trial.mixer.matrices(tr,q,scale)
    positions,normals=trial.mixer.skin(world)
    fixed_error=max(float(np.linalg.norm(world[trial.names[f'Thumb{k}.{s}'],:3,3]-before[trial.names[f'Thumb{k}.{s}'],:3,3]))for s in ['L','R']for k in [1,2])
    return positions,normals,local,world,fixed_error


def main():
    out=ROOT/'evidence/rig_v05/thumb_branch_field_fit';out.mkdir(parents=True,exist_ok=True)
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    topology=ROOT/'evidence/hand_weights/thumb_branch_v02d/ownership.npz'
    anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json'
    coordinates_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/branch-coordinate-proposal.npz'
    landmarks=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    files=[candidate,topology,anatomy_path,coordinates_path,landmarks,semantics]
    hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    assert sha(candidate)=='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
    assert sha(topology)=='dce3762d8305c090e07f80b7c33694062029bba51e9b05a4b5618f569b5ef7e1'
    anatomy=json.loads(anatomy_path.read_text())
    with np.load(coordinates_path)as z:coordinates={k:z[k].copy()for k in z.files}
    frozen=GLB(candidate);names=[frozen.j['nodes'][n]['name']for n in frozen.skin['joints']]
    dense,original,domain,ids=field_from_map(frozen,topology,landmarks)
    ji,ww,initial_metrics=make_weights(dense,original,domain,ids,False,False)
    ji[~domain]=frozen.joints[~domain];ww[~domain]=frozen.weights[~domain]
    np.savez_compressed(out/'ownership_legacy_weights.npz',joints=ji,weights=ww)
    packed=np.zeros_like(dense);np.add.at(packed,(np.arange(len(ji))[:,None],ji),ww)
    revised=packed.copy();profiles=[]
    thumb_cols=[]
    for entry in anatomy['sides']:
        side=entry['side'];columns=[ids[f'Thumb{k}.{side}']for k in [1,2,3]];thumb_cols.extend(columns)
        station=coordinates[f'{side}_longitudinal_station_m'];branch=coordinates[f'{side}_shaft_component_rows']
        start=entry['branchCutStationM'];ip=entry['ipProjectionStationM'];end=float(station[branch].max())
        b=np.where(branch,np.clip((station-start)/(ip-start),0,1),0.)
        c=np.where(branch,np.clip((station-ip)/(end-ip),0,1),0.)
        mass=packed[:,columns].sum(1)
        revised[:,columns[0]]=mass*(1-b)
        revised[:,columns[1]]=mass*b*(1-c)
        revised[:,columns[2]]=mass*b*c
        profiles.append({'side':side,'mcpTransitionStartM':start,'mcpTransitionEndM':ip,
            'ipTransitionStartM':ip,'ipTransitionEndM':end,'componentRows':int(branch.sum()),
            'maximumThumbMassPartitionError':float(np.max(np.abs(revised[:,columns].sum(1)-mass)))})
    active=(revised>0).sum(1)
    if active.max()>4:raise ValueError(f'Branch proposal needs {active.max()} weights; no truncation permitted')
    new_ji=np.argsort(revised,axis=1)[:,-4:][:,::-1].astype(np.uint16)
    new_ww=np.take_along_axis(revised,new_ji,axis=1).astype(np.float32)
    changed=np.any(revised!=packed,axis=1)
    new_ji[~changed]=ji[~changed];new_ww[~changed]=ww[~changed]
    new_dense=np.zeros_like(revised);np.add.at(new_dense,(np.arange(len(new_ji))[:,None],new_ji),new_ww)
    other=[i for i in range(len(names))if i not in thumb_cols]
    checks={'maximumInfluencesAtMostFour':int(active.max())<=4,'noNewWeightDiscard':bool(np.all(np.sort(revised,axis=1)[:,:-4].sum(1)==0)),
        'allNonThumbColumnsExactToPackedNewTopologyControl':bool(np.array_equal(new_dense[:,other],packed[:,other])),
        'outsideHandStoredJointAndWeightEntriesExact':bool(np.array_equal(new_ji[~domain],frozen.joints[~domain])and np.array_equal(new_ww[~domain],frozen.weights[~domain])),
        'normalizedWithinFloat32Gate':float(np.max(np.abs(new_ww.sum(1)-1)))<=2e-6}
    assert all(checks.values()),checks
    np.savez_compressed(out/'branch_partition_weights.npz',joints=new_ji,weights=new_ww)
    trial=Trial(candidate,ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz',semantics)
    inventory=json.loads((ROOT/'evidence/rig_v05/thumb_motion_fit/report.json').read_text())['diagnosticPoses']
    mandatory=json.loads((ROOT/'evidence/rig_v05/thumb_motion_fit/mandatory-thumb-retest-witnesses.json').read_text())['witnesses']
    context=Context(trial)
    report={'status':'MEASURED_BRANCH_FIELD_EXPERIMENT_NOT_APPROVED','inputSha256':hashes,'codeSha256':sha(__file__),
        'initialHarmonicFieldPacking':initial_metrics,'branchPartitionChecks':checks,'branchProfiles':profiles,
        'changedRowsAfterPackedOwnershipControl':int(changed.sum()),'trials':[]}
    run_pronation=True
    for name,branch_variant,pronation in [('new_boundary_old_mcp',False,False),('branch_partition',True,False),('branch_plus_pronation25',True,True)]:
        if pronation and not run_pronation:continue
        folder=out/name;folder.mkdir(exist_ok=True)
        if(folder/'report.json').exists():raise FileExistsError(folder/'report.json')
        trial.model.joints=(new_ji if branch_variant else ji).astype(np.int64)
        trial.model.weights=(new_ww if branch_variant else ww).copy()
        records=[];fixed_retests=[]
        for clip,t in inventory:
            started=time.monotonic();positions,normals,local,world,pivot_error=evaluate_pose(trial,clip,t,pronation,anatomy)
            events,stats=C.scan(positions,trial.model.faces,trial.affected)
            strain=trial.strain(positions)
            row={'clip':clip,'time':t,'events':list(events.values()),'statistics':stats,'handEdgeStrain':strain,
                 'metacarpalCmcMcpMaximumWorldPivotDisplacementM':pivot_error,'elapsedSeconds':time.monotonic()-started}
            if clip=='HandRanges' and is_opposition(t):row['physicalEventContext']=[context.event(e,positions)for e in events.values()]
            records.append(row)
            pairs=np.asarray(sorted(set(tuple(w['faces'])for w in mandatory if w['clip']==clip and w['time']==t)),np.int64)
            if len(pairs):
                ev,st=C.narrow(positions,trial.model.faces,pairs,trial.affected)
                fixed_retests.append({'clip':clip,'time':t,'testedPairs':pairs.tolist(),'events':list(ev.values()),'statistics':st})
            print(json.dumps({'trial':name,'clip':clip,'time':t,'events':len(events),'edgeMin':strain['minimum']['ratio'],'edgeMax':strain['maximum']['ratio']}),flush=True)
        # Old introduced-quarter transforms remain fixed evidence even though
        # these experiments keep the original .4/.5 authored palmar amplitudes.
        onset=[]
        for t in [5.475,6.025]:
            positions=trial.pose('HandRanges',t,.85,1.10,0.)[0]
            pairs=np.array([[f,184929]for f in [182028,182029,182030,182058]],np.int64)
            ev,st=C.narrow(positions,trial.model.faces,pairs,trial.affected)
            onset.append({'time':t,'legacyHelperAndPriorFixedPalmarParameters':[.85,1.10,0.],
                'samePriorPoseWeightOnlyRetest':True,'events':list(ev.values()),'statistics':st})
        result={'name':name,'branchPartition':branch_variant,'pronation25':pronation,'poses':records,
            'mandatoryWitnessRetests':fixed_retests,'oldIntroducedOnsetWeightOnlyRetests':onset,
            'diagnosticPoseCount':len(records),'totalEventOccurrences':sum(len(r['events'])for r in records)}
        (folder/'report.json').write_text(json.dumps(result,indent=2)+'\n')
        summary={'name':name,'reportSha256':sha(folder/'report.json'),'opposition':[]}
        for row in records:
            if'physicalEventContext'in row:summary['opposition'].append({'time':row['time'],'events':len(row['events']),
                'maximumTwoSidedPlaneExcursionM':max((v.get('twoSidedExcursionM',0.)for e in row['physicalEventContext']for v in e['posedPlaneDiagnostics'].values()),default=0.)})
        report['trials'].append(summary)
        (out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n')
        if branch_variant and not pronation:
            run_pronation=any(r['events']for r in records if r['clip']=='HandRanges' and is_opposition(r['time']))
    report['inputHashesUnchanged']=hashes=={str(x.relative_to(ROOT)):sha(x)for x in files}
    report['pronationWasConditionalOnBranchOppositionFailure']=True
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    if not report['inputHashesUnchanged']:raise ValueError('Input changed')


def is_opposition(t):return 5.2<t<7.4


if __name__=='__main__':main()
