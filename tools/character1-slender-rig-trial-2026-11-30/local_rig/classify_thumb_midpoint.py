#!/usr/bin/env python3
"""Physical context and fixed-witness retests for the v02c midpoint trials."""
import json
import numpy as np
from scipy.spatial.transform import Rotation as R
from fit_thumb_midpoint import ROOT,Trial,pose,sha
from classify_thumb_trial_contacts import Context
from fit_thumb_motion import C

base=ROOT/'evidence/rig_v05/thumb_midpoint_fit'
candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
trial=Trial(candidate,base/'v02c_legacy/weights.npz',semantics)
context=Context(trial)
mandatory=json.loads((ROOT/'evidence/rig_v05/thumb_motion_fit/mandatory-thumb-retest-witnesses.json').read_text())
summaries=[]
for name,half in [('v02c_legacy',False),('v02c_midpoint',True),('v02c_midpoint_gate',True)]:
    with np.load(base/name/'weights.npz')as z:
        trial.model.joints=z['joints'].astype(np.int64);trial.model.weights=z['weights'].copy()
    report=json.loads((base/name/'complete-hand-diagnostics.json').read_text())
    records=[];retets=[]
    for record in report['poses']:
        if record['clip']!='HandRanges' or not(5.2<record['time']<7.4):continue
        positions=pose(trial,record['clip'],record['time'],half)[0]
        rows=[context.event(e,positions)for e in record['events']]
        records.append({'clip':record['clip'],'time':record['time'],'events':rows})
    # Fixed old witnesses are tested regardless of current influence values.
    keys=sorted(set((w['clip'],w['time'])for w in mandatory['witnesses']))
    for clip,t in keys:
        positions=pose(trial,clip,t,half)[0]
        ws=[w for w in mandatory['witnesses']if(w['clip'],w['time'])==(clip,t)]
        pairs=np.array(sorted(set(tuple(w['faces'])for w in ws)),np.int64)
        events,stats=C.narrow(positions,trial.model.faces,pairs,trial.affected)
        retets.append({'clip':clip,'time':t,'fixedPairs':pairs.tolist(),'events':list(events.values()),'statistics':stats})
    # The introduced cap events originally appeared with palmar .85/1.10.
    # Re-evaluate those identical transforms with v02c to isolate leakage.
    onset=[]
    for t in [5.475,6.025]:
        _,_,_,world=trial.pose('HandRanges',t,.85,1.10,0.)
        if half:
            for side in ['L','R']:
                hn=trial.names['Hand.'+side];tn=trial.names['Thumb1.'+side];sn=trial.names['ThumbSupport.'+side]
                h=R.from_matrix(world[hn,:3,:3]);q=R.from_matrix(world[tn,:3,:3])
                world[sn,:3,:3]=(h*R.from_rotvec((h.inv()*q).as_rotvec()*.5)).as_matrix()
                world[sn,:3,3]=world[tn,:3,3]
        positions=trial.mixer.skin(world)[0]
        pairs=np.array([[a,184929]for a in [182028,182029,182030,182058]],np.int64)
        events,stats=C.narrow(positions,trial.model.faces,pairs,trial.affected)
        onset.append({'clip':'HandRanges','time':t,'samePriorIntroducedPalmarParameters':[.85,1.10,0.],
                      'fixedPairs':pairs.tolist(),'events':list(events.values()),'statistics':stats})
    out=base/name/'physical-context-and-fixed-witnesses.json'
    out.write_text(json.dumps({'weightSha256':sha(base/name/'weights.npz'),'classificationCodeSha256':sha(__file__),
         'eventsRemainEvents':'Plane excursions and segment lengths are not penetration depth or quality scores.',
         'oppositionContext':records,'fixedMandatoryWitnessRetests':retets,'sameTransformOnsetRetests':onset},indent=2)+'\n')
    summary={'name':name,'contextSha256':sha(out),'sameTransformOnsetEvents':sum(len(r['events'])for r in onset),
        'opposition':[{'time':r['time'],'events':len(r['events']),
             'maxTwoSidedPlaneExcursionM':max((v.get('twoSidedExcursionM',0.)for e in r['events']for v in e['posedPlaneDiagnostics'].values()),default=0.)}
            for r in records]}
    summaries.append(summary);print(json.dumps(summary),flush=True)
(base/'physical-context-summary.json').write_text(json.dumps({'status':'DIAGNOSTICS_NOT_APPROVED','trials':summaries},indent=2)+'\n')
