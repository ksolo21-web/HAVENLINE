#!/usr/bin/env python3
"""Combine two previously tested paths with the v02c gated CMC midpoint.

Every diagnostic pose is retained. A prior collision result is reused only
after exact equality of all positions to a freshly evaluated baseline pose.
"""
import copy,json,time
import numpy as np
from scipy.spatial.transform import Rotation as R
from fit_thumb_midpoint import ROOT,Trial,pose,sha
from fit_thumb_motion import C,pulse
from classify_thumb_trial_contacts import Context


def combined_pose(trial,clip,t,index_palmar,little_palmar):
    if clip!='HandRanges' or pulse(t,5.2,6.3)+pulse(t,6.3,7.4)==0:
        return pose(trial,clip,t,True)[0]
    _,_,_,world=trial.pose(clip,t,index_palmar,little_palmar,0.)
    for side in ['L','R']:
        hand=trial.names['Hand.'+side];thumb=trial.names['Thumb1.'+side];support=trial.names['ThumbSupport.'+side]
        assert not trial.model.j['nodes'][support].get('children')
        h=R.from_matrix(world[hand,:3,:3]);q=R.from_matrix(world[thumb,:3,:3])
        world[support,:3,:3]=(h*R.from_rotvec((h.inv()*q).as_rotvec()*.5)).as_matrix()
        world[support,:3,3]=world[thumb,:3,3]
    return trial.mixer.skin(world)[0]


def main():
    base=ROOT/'evidence/rig_v05/thumb_midpoint_fit'
    weights=base/'v02c_midpoint_gate/weights.npz'
    original=base/'v02c_midpoint_gate/complete-hand-diagnostics.json'
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    trial=Trial(candidate,ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz',ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json')
    with np.load(weights)as z:
        trial.model.joints=z['joints'].astype(np.int64);trial.model.weights=z['weights'].copy()
    context=Context(trial)
    baseline=json.loads(original.read_text())
    baseline_positions={(r['clip'],r['time']):pose(trial,r['clip'],r['time'],True)[0]for r in baseline['poses']}
    summary=[]
    for tag,little in [('combined_125',1.25),('combined_140',1.4)]:
        out=base/tag;out.mkdir(exist_ok=True)
        if(out/'report.json').exists():raise FileExistsError(out/'report.json')
        rows=[]
        for b in baseline['poses']:
            clip,t=b['clip'],b['time'];start=time.monotonic()
            positions=combined_pose(trial,clip,t,.85,little)
            equal=np.array_equal(positions,baseline_positions[(clip,t)])
            if equal:
                events=copy.deepcopy(b['events']);stats=copy.deepcopy(b['statistics'])
            else:
                ev,stats=C.scan(positions,trial.model.faces,trial.affected);events=list(ev.values())
            strain=trial.strain(positions)
            row={'clip':clip,'time':t,'collisionResultReusedAfterExactAllPositionsEquality':equal,
                 'events':events,'statistics':stats,'handEdgeStrain':strain,'elapsedSeconds':time.monotonic()-start}
            if clip=='HandRanges' and 5.2<t<7.4:
                row['physicalEventContext']=[context.event(e,positions)for e in events]
            rows.append(row)
            print(json.dumps({'tag':tag,'clip':clip,'time':t,'reuseAfterExactEquality':equal,'events':len(events)}),flush=True)
        report={'status':'VIRTUAL_COMBINATION_DIAGNOSTICS_NOT_APPROVED',
            'candidateSha256':sha(candidate),'weightsSha256':sha(weights),'codeSha256':sha(__file__),
            'baselineReportSha256':sha(original),'indexPalmarRadians':.85,'littlePalmarRadians':little,
            'commonRootShiftM':0.,'halfAngleSupportAtCmc':True,'distalWebGate':[.5,.95],
            'preservedYawRadians':[.64,1.20],'diagnosticPoseCount':len(rows),
            'collisionPosesReusedAfterExactEquality':sum(r['collisionResultReusedAfterExactAllPositionsEquality']for r in rows),
            'poses':rows}
        (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
        item={'tag':tag,'reportSha256':sha(out/'report.json'),'opposition':[]}
        for row in rows:
            if'physicalEventContext'in row:
                item['opposition'].append({'time':row['time'],'events':len(row['events']),
                    'maxTwoSidedPlaneExcursionM':max((v.get('twoSidedExcursionM',0.)for e in row['physicalEventContext']for v in e['posedPlaneDiagnostics'].values()),default=0.)})
        summary.append(item)
    (base/'combined-summary.json').write_text(json.dumps({'status':'NOT_APPROVED','trials':summary},indent=2)+'\n')


if __name__=='__main__':main()
