#!/usr/bin/env python3
"""Virtual v02c topology field and CMC half-angle support experiments.

All original motion tracks are retained except the explicitly repurposed
ThumbSupport helper. Geometry, original input files and outside-hand weights
are immutable. Dense field construction and four-weight truncation are reported.
"""
from pathlib import Path
import argparse, json, time
import numpy as np
from scipy.spatial.transform import Rotation as R
from fit_thumb_motion import ROOT, Trial, GLB, C, sha, smooth


def field_from_map(model, map_path, landmarks_path):
    names = [model.j['nodes'][n]['name'] for n in model.skin['joints']]
    ids = {n:i for i,n in enumerate(names)}
    original = np.zeros((len(model.pos),len(names)),float)
    np.add.at(original,(np.arange(len(model.pos))[:,None],model.joints),model.weights)
    dense = original.copy()
    with np.load(map_path,allow_pickle=False) as data:
        inv=data['original_to_unique'];safe=np.maximum(inv,0)
        assert len(inv)==len(model.pos)
        used=inv>=0
        assert np.array_equal(data['positions'][inv[used]],model.pos[used])
        domain=data['hand_domain_mask'][safe]&used
        sides=data['domain_side'][safe]
        fractions=data['digit_weights'][safe].astype(float)
        remaining=data['remaining_hand_weight'][safe].astype(float)
        digit_names=data['digit_names'].tolist()
    p=model.pos.astype(float)
    hands=json.loads(Path(landmarks_path).read_text())['hands']
    field=np.zeros_like(dense)
    for col,label in enumerate(digit_names):
        word,digit=label.split('.');side='L' if word=='left' else 'R';sg=1 if side=='L' else -1
        chain=hands[side]['digits'][digit]['joints'];support=fractions[:,col]
        if digit=='thumb':
            tc=np.array(chain['CMC']['position']);axis=np.array(chain['tip']['position'])-tc;axis/=np.linalg.norm(axis)
            u=(p-tc)@axis;mt=(np.array(chain['MCP']['position'])-tc)@axis;ip=(np.array(chain['IP']['position'])-tc)@axis
            b=smooth((u-mt+.014)/.028);c=smooth((u-ip+.011)/.022)
        else:
            xx=sg*p[:,0];pip=sg*chain['PIP']['position'][0];dip=sg*chain['DIP']['position'][0]
            b=smooth((xx-pip+.014)/.028);c=smooth((xx-dip+.012)/.024)
        for k,values in enumerate([1-b,b*(1-c),b*c],1):
            field[:,ids[digit.capitalize()+str(k)+'.'+side]]+=support*values
    for side,sg in [('L',1),('R',-1)]:
        mask=domain&(sides==sg)
        ix=np.flatnonzero(mask)
        # The frozen wrist ratio already contains the authored wrist fade.
        # Reuse that ratio; never apply its envelope for a second time.
        wrist=original[np.ix_(ix,[ids['Forearm.'+side],ids['Hand.'+side]])].copy()
        zero=wrist.sum(1)<=1e-15
        wrist/=np.maximum(wrist.sum(1,keepdims=True),1e-15)
        wrist[zero]=[0,1]
        field[ix,ids['Forearm.'+side]]+=remaining[ix]*wrist[:,0]
        field[ix,ids['Hand.'+side]]+=remaining[ix]*wrist[:,1]
        # Reproduce the previous helper's weight allocation for the legacy
        # control. Half-angle variants subsequently merge this mass into T1.
        origin=np.array(hands[side]['digits']['thumb']['joints']['CMC']['position'])
        axis=np.array(hands[side]['digits']['thumb']['joints']['MCP']['position'])-origin;axis/=np.linalg.norm(axis)
        u=(p-origin)@axis
        support=smooth((u+.005)/.02)*(1-smooth((u-.035)/.035))*(1-smooth((p[:,1]-.422)/.025))
        mass=field[:,ids['Thumb1.'+side]]*support
        field[:,ids['Thumb1.'+side]]-=mass
        field[:,ids['ThumbSupport.'+side]]+=mass
        dense[ix]=field[ix]
    dense[domain]/=dense[domain].sum(1,keepdims=True)
    return dense,original,domain,ids


def make_weights(dense,original,domain,ids,midpoint,gate):
    result=dense.copy();pair_error=0.
    for side in ['L','R']:
        chain=[ids[f'Thumb{k}.{side}'] for k in [1,2,3]];helper=ids['ThumbSupport.'+side]
        if gate:
            total=result[:,chain].sum(1)+result[:,helper]
            amount=1-smooth((total-.5)/.45)
            moved=result[:,chain[1:]]*amount[:,None]
            result[:,chain[1:]]-=moved;result[:,chain[0]]+=moved.sum(1)
        if midpoint:
            result[:,chain[0]]+=result[:,helper];result[:,helper]=0
            hand=ids['Hand.'+side]
            h=result[:,hand].copy();t=result[:,chain[0]].copy()
            result[:,hand]=np.maximum(h-t,0)
            result[:,chain[0]]=np.maximum(t-h,0)
            result[:,helper]=2*np.minimum(h,t)
            pair_error=max(pair_error,float(np.max(np.abs(result[:,hand]+result[:,chain[0]]+result[:,helper]-h-t))))
    # All outside-domain frozen influences are copied verbatim, including order.
    top=np.argsort(result,axis=1)[:,-4:][:,::-1]
    values=np.take_along_axis(result,top,axis=1)
    discarded=result.sum(1)-values.sum(1)
    values/=values.sum(1,keepdims=True)
    return top.astype(np.uint16),values.astype(np.float32),{
        'denseHandCmcPairSumMaximumError':pair_error,
        'maximumFourWeightDiscardedMassInHand':float(discarded[domain].max()),
        'p99FourWeightDiscardedMassInHand':float(np.quantile(discarded[domain],.99)),
        'denseOutsideHandExact':bool(np.array_equal(result[~domain],original[~domain]))}


def pose(trial,clip,t,midpoint):
    tr,q,scale=trial.mixer.sample_local(clip,t)
    old_local,old_world=trial.mixer.matrices(tr,q,scale)
    if midpoint:
        for side in ['L','R']:
            hand=trial.names['Hand.'+side];thumb=trial.names['Thumb1.'+side];support=trial.names['ThumbSupport.'+side]
            assert trial.mixer.parents[support]==thumb
            assert np.linalg.norm(trial.mixer.translation[support])<1e-12
            h=R.from_matrix(old_world[hand,:3,:3]);thumb_q=R.from_matrix(old_world[thumb,:3,:3])
            mid=h*R.from_rotvec((h.inv()*thumb_q).as_rotvec()*.5)
            q[support]=(thumb_q.inv()*mid).as_quat()
            tr[support]=trial.mixer.translation[support]
        local,world=trial.mixer.matrices(tr,q,scale)
    else:
        local,world=old_local,old_world
    positions,normals=trial.mixer.skin(world)
    changed=[trial.names['ThumbSupport.'+s] for s in ['L','R']]
    unaffected=np.ones(len(local),bool);unaffected[changed]=False
    assert np.array_equal(local[unaffected],old_local[unaffected])
    pivot_error=max(float(np.linalg.norm(world[trial.names['ThumbSupport.'+s],:3,3]-world[trial.names['Thumb1.'+s],:3,3]))for s in ['L','R']) if midpoint else None
    return positions,normals,local,world,pivot_error


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--map',type=Path,default=ROOT/'evidence/hand_weights/v02c/ownership.npz')
    parser.add_argument('--out',type=Path,default=ROOT/'evidence/rig_v05/thumb_midpoint_fit')
    args=parser.parse_args();args.out.mkdir(parents=True,exist_ok=True)
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    proposal=ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    landmarks=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    files=[candidate,args.map,semantics,landmarks,ROOT/'local_rig/fit_thumb_motion.py']
    inputs={str(x.relative_to(ROOT)):sha(x)for x in files}
    assert inputs[str(candidate.relative_to(ROOT))]=='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
    assert sha(args.map)=='26b1c0059082f2f29ffbcbc26e8f00133a9df45c21f8faa4f5beee093743dfae'
    trial=Trial(candidate,proposal,semantics)
    frozen=GLB(candidate)
    dense,original,domain,ids=field_from_map(frozen,args.map,landmarks)
    inventory=json.loads((ROOT/'evidence/rig_v05/thumb_motion_fit/report.json').read_text())['diagnosticPoses']
    report={'status':'VIRTUAL_EXPERIMENTS_NOT_APPROVED','inputSha256':inputs,'codeSha256':sha(__file__),
            'scope':'Same26 hand diagnostic poses; all hand-influenced/bounded faces against every mesh triangle. Original motion and every non-helper local transform unchanged. No amplitude changes.',
            'handDomainAccessorRows':int(domain.sum()),'trials':[]}
    for name,midpoint,gate in [('v02c_legacy',False,False),('v02c_midpoint',True,False),('v02c_midpoint_gate',True,True)]:
        folder=args.out/name;folder.mkdir(exist_ok=True)
        target=folder/'complete-hand-diagnostics.json'
        if target.exists():raise FileExistsError(target)
        ji,ww,metrics=make_weights(dense,original,domain,ids,midpoint,gate)
        ji[~domain]=frozen.joints[~domain];ww[~domain]=frozen.weights[~domain]
        metrics['exportedOutsideHandExact']=bool(np.array_equal(ji[~domain],frozen.joints[~domain])and np.array_equal(ww[~domain],frozen.weights[~domain]))
        np.savez_compressed(folder/'weights.npz',joints=ji,weights=ww)
        trial.model.joints=ji.astype(np.int64);trial.model.weights=ww
        records=[]
        for clip,t in inventory:
            start=time.monotonic();positions,normals,local,world,pivot_error=pose(trial,clip,t,midpoint)
            events,stats=C.scan(positions,trial.model.faces,trial.affected)
            strain=trial.strain(positions)
            records.append({'clip':clip,'time':t,'events':list(events.values()),'statistics':stats,
                'handEdgeStrain':strain,'helperWorldPivotErrorM':pivot_error,'elapsedSeconds':time.monotonic()-start})
            print(json.dumps({'trial':name,'clip':clip,'time':t,'events':len(events),'minimumEdgeRatio':strain['minimum']['ratio'],'maximumEdgeRatio':strain['maximum']['ratio']}),flush=True)
        result={'name':name,'halfAngleSupport':midpoint,'distalThumbWebGate':gate,'weightsSha256':sha(folder/'weights.npz'),
                'weightMetrics':metrics,'diagnosticPoseCount':len(records),'totalEventOccurrences':sum(len(r['events'])for r in records),
                'posesWithEvents':sum(bool(r['events'])for r in records),'poses':records}
        target.write_text(json.dumps(result,indent=2)+'\n')
        report['trials'].append({k:v for k,v in result.items()if k!='poses'})
        (args.out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n')
    report['inputHashesUnchanged']=inputs=={str(x.relative_to(ROOT)):sha(x)for x in files}
    (args.out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':main()
