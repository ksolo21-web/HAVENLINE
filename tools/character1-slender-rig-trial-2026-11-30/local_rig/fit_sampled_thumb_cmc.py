#!/usr/bin/env python3
"""Sample the validated spherical CMC field with ordinary glTF skin helpers.

Only a virtual, name-mapped skin overlay and helper contract are emitted. The
source GLB and motion stay immutable. Four influence packing is exact apart
from float32 partition rounding; no positive influence is discarded.
"""
from pathlib import Path
import json
import time
import hashlib
import numpy as np
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT,Trial,C,sha
from classify_thumb_trial_contacts import Context


class SampledCmc:
    def __init__(self,trial,samples):
        self.trial,self.samples=trial,samples
        model=trial.model
        self.original_names=[model.j['nodes'][n]['name']for n in model.skin['joints']]
        self.names=list(self.original_names);ids={n:i for i,n in enumerate(self.names)}
        self.ids=ids;self.old_ji=model.joints.copy();self.old_ww=model.weights.copy()
        dense=np.zeros((len(model.pos),len(ids)),float)
        np.add.at(dense,(np.arange(len(dense))[:,None],self.old_ji),self.old_ww)
        self.transforms=[];self.added=[];self.sides=[]
        rig=json.loads((ROOT/'local_rig/repaired_rig_v03_correctives/rig.json').read_text())
        rest={r['name']:r['rest_translation']for r in rig['joints']}
        for side in ['L','R']:
            sample_ids=[]
            for k in range(samples):
                fraction=k/(samples-1)
                if k==0:name='Hand.'+side
                elif k==samples-1:name='Thumb1.'+side
                else:
                    if k*2==samples-1:name='ThumbSupport.'+side
                    elif samples==5:name=f'ThumbCMC{round(fraction*100)}.{side}'
                    else:name=f'ThumbCMC{k}of{samples-1}.{side}'
                    if name not in ids:
                        ids[name]=len(self.names);self.names.append(name)
                        self.added.append({'name':name,'parent':'Thumb1.'+side,'rest_translation':rest['Thumb1.'+side],
                                           'rest_rotation':[0,0,0,1],'rest_scale':[1,1,1]})
                    self.transforms.append({'target':name,'first':'Hand.'+side,'last':'Thumb1.'+side,
                                            'fraction':fraction,'anchor':'Thumb1.'+side})
                sample_ids.append(ids[name])
            self.sides.append({'side':side,'sample_ids':sample_ids})
        result=np.pad(dense,((0,0),(0,len(self.names)-len(self.original_names))))
        for side in self.sides:
            suffix=side['side'];h,t,s=[ids[n+'.'+suffix]for n in ['Hand','Thumb1','ThumbSupport']]
            mass=dense[:,h]+dense[:,t]+dense[:,s]
            fraction=np.divide(dense[:,t]+dense[:,s],mass,out=np.zeros(len(mass)),where=mass>0)
            u=np.clip(fraction*(samples-1),0,samples-1)
            lo=np.minimum(np.floor(u).astype(int),samples-2);alpha=u-lo
            result[:,[h,t,s]]=0
            sample_ids=np.asarray(side['sample_ids'])
            np.add.at(result,(np.arange(len(mass)),sample_ids[lo]),mass*(1-alpha))
            np.add.at(result,(np.arange(len(mass)),sample_ids[lo+1]),mass*alpha)
        positive=(result>0).sum(1)
        assert positive.max()<=4,'Positive influences must not be truncated'
        top=np.argsort(result,axis=1)[:,-4:][:,::-1]
        self.ji=top.astype(np.uint16);self.ww=np.take_along_axis(result,top,axis=1).astype(np.float32)
        before=np.pad(dense,((0,0),(0,len(self.names)-len(self.original_names))))
        changed=np.any(result!=before,axis=1)
        self.ji[~changed]=self.old_ji[~changed];self.ww[~changed]=self.old_ww[~changed]
        actual=np.zeros_like(result);np.add.at(actual,(np.arange(len(actual))[:,None],self.ji),self.ww)
        old_changed=[ids[n+'.'+s]for s in ['L','R']for n in ['Hand','Thumb1','ThumbSupport']]
        unaffected=sorted(set(range(len(self.original_names)))-set(old_changed))
        with np.load(ROOT/'evidence/hand_weights/thumb_branch_v02d/ownership.npz')as z:
            inverse=z['original_to_unique'];used=inverse>=0
            self.mask=np.zeros(len(inverse),bool);self.mask[used]=z['hand_domain_mask'][inverse[used]]
        assert not changed[~self.mask].any()
        self.metrics={'maximumInfluences':int(positive.max()),'discardedPositiveMass':float(np.sort(result,axis=1)[:,:-4].sum(1).max()),
            'unchangedNonCmcColumnsExact':bool(np.array_equal(actual[:,unaffected],dense[:,unaffected])),
            'outsideHandStoredJointWeightEntriesExactToFrozenBranchInput':bool(np.array_equal(self.ji[~self.mask],self.old_ji[~self.mask])and np.array_equal(self.ww[~self.mask],self.old_ww[~self.mask])),
            'changedRows':int(changed.sum()),'overlayHandRows':int(self.mask.sum()),
            'maximumRowSumError':float(np.abs(self.ww.sum(1)-1).max()),
            'maximumCmcPairFloat32PartitionError':float(np.abs(actual.sum(1)-before.sum(1)).max())}
        assert self.metrics['discardedPositiveMass']==0 and self.metrics['unchangedNonCmcColumnsExact']and self.metrics['outsideHandStoredJointWeightEntriesExactToFrozenBranchInput']

    def evaluate(self,world):
        model=self.trial.model
        mats=list(world[model.skin['joints']]@model.ibm)
        mats.extend([None]*(len(self.names)-len(mats)))
        pivot_errors=[]
        for transform in self.transforms:
            h,t=[self.trial.names[transform[k]]for k in ['first','last']]
            hand=Rotation.from_matrix(world[h,:3,:3]);thumb=Rotation.from_matrix(world[t,:3,:3])
            r=hand*Rotation.from_rotvec((hand.inv()*thumb).as_rotvec()*transform['fraction'])
            helper=np.eye(4);helper[:3,:3]=r.as_matrix();helper[:3,3]=world[t,:3,3]
            j=self.ids[transform['target']];last=self.ids[transform['last']]
            mats[j]=helper@model.ibm[last]
            pivot_errors.append(float(np.linalg.norm(helper[:3,3]-world[t,:3,3])))
        mats=np.asarray(mats)
        blended=np.einsum('vk,vkij->vij',self.ww,mats[self.ji])
        p=np.einsum('vij,vj->vi',blended[:,:3,:3],model.pos)+blended[:,:3,3]
        n=np.einsum('vij,vj->vi',blended[:,:3,:3],model.norm)
        n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
        return p,n,max(pivot_errors,default=0.)

    def export_contract(self,folder):
        model=self.trial.model
        np.savez_compressed(folder/'hand_weights_overlay.npz',joints=self.ji,weights=self.ww,
            joint_names=np.array(self.names),accessor_row_mask=self.mask,selected_rows=np.flatnonzero(self.mask),
            selected_joints=self.ji[self.mask],selected_weights=self.ww[self.mask],selected_positions=model.pos[self.mask])
        contract={'status':'VIRTUAL_SUPPORT_PROPOSAL_REQUIRES_MOTION_AND_SURFACE_APPROVAL','samples':self.samples,
            'added_joints':self.added,'transforms':self.transforms,
            'restTranslationConvention':'WORLD source coordinates, matching rig.json; each added helper is parented under Thumb1 with zero local rest translation after hierarchy conversion.',
            'globalTransformRule':'Rotation = Q(first) * exp(fraction * log(inv(Q(first))*Q(last))) on the shortest arc; world translation = world position of anchor; scale=[1,1,1].',
            'existingHelperChange':'ThumbSupport.L/R are reused at fraction .5. Remove their old palmar translation tracks; their rest parent and pivot stay exactly the existing Thumb1 CMC.',
            'weightOverlay':'Use joint_names to remap selected_joints. Apply selected_rows only after exact selected_positions match. Full arrays outside accessor_row_mask are the frozen v05 body baseline for audit only and MUST NOT overwrite a newer body rig.',
            'geometryBasisSha256':'fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929',
            'allSourcePositionRowsSha256':hashlib.sha256(model.pos.tobytes()).hexdigest(),
            'selectedPositionRowsSha256':hashlib.sha256(model.pos[self.mask].tobytes()).hexdigest(),
            'weightsSha256':sha(folder/'hand_weights_overlay.npz'),'weightMetrics':self.metrics}
        (folder/'helper_contract.json').write_text(json.dumps(contract,indent=2)+'\n')
        return contract


def thumb_events(events,model,names):
    ids=np.array([name.startswith('Thumb')for name in names])
    rows=(ids[model.joints]&(model.weights>0)).any(1)
    return [e for e in events if rows[model.faces[[e['face_a'],e['face_b']]]].any()]


def main():
    out=ROOT/'evidence/rig_v05/functional_thumb_opposition/sampled_cmc'
    out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    files=[candidate,weights,semantics]
    hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    report={'status':'SAMPLED_CMC_VIRTUAL_DIAGNOSTICS_IN_PROGRESS','inputSha256':hashes,'codeSha256':sha(__file__),'trials':[]}
    chosen=None
    for count in [5,7]:
        trial=Trial(candidate,weights,semantics);sampled=SampledCmc(trial,count)
        folder=out/f'samples_{count}';folder.mkdir(exist_ok=True)
        contract=sampled.export_contract(folder)
        trial.model.joints,trial.model.weights=sampled.ji.astype(np.int64),sampled.ww
        context=Context(trial);context.joint_names=sampled.names
        rows=[]
        for side in ['L','R']:
            path=ROOT/f'evidence/rig_v05/functional_thumb_opposition/endpoints_v02/{side}_index/virtual_endpoint.npz'
            with np.load(path)as z:world=z['global_matrices'].copy()
            p,n,pivot_error=sampled.evaluate(world)
            events,stats=C.scan(p,trial.model.faces,trial.affected)
            es=list(events.values());te=thumb_events(es,trial.model,sampled.names)
            np.savez_compressed(folder/f'{side}_index_virtual_pose.npz',positions=p,normals=n)
            row={'side':side,'case':'functional_index_endpoint','eventCount':len(es),'thumbInvolvedEvents':len(te),
                'events':es,'thumbPhysicalContext':[context.event(e,p)for e in te],
                'statistics':stats,'helperWorldPivotErrorM':pivot_error,'handEdgeStrain':trial.strain(p)}
            rows.append(row)
            print(json.dumps({'samples':count,'side':side,'events':len(es),'thumbEvents':len(te)}),flush=True)
        result={'samples':count,'contractSha256':sha(folder/'helper_contract.json'),'weightMetrics':sampled.metrics,'functionalIndexEndpoints':rows}
        (folder/'endpoint_report.json').write_text(json.dumps(result,indent=2)+'\n')
        report['trials'].append({'samples':count,'functionalIndexThumbEvents':[r['thumbInvolvedEvents']for r in rows]})
        if all(r['thumbInvolvedEvents']==0 for r in rows):chosen=(count,trial,sampled,context,folder);break
    if chosen is not None:
        count,trial,sampled,context,folder=chosen
        inventory=json.loads((ROOT/'evidence/rig_v05/thumb_motion_fit/report.json').read_text())['diagnosticPoses']
        mandatory=json.loads((ROOT/'evidence/rig_v05/thumb_motion_fit/mandatory-thumb-retest-witnesses.json').read_text())['witnesses']
        rows=[]
        for clip,t in inventory:
            *_,world=trial.mixer.matrices(*trial.mixer.sample_local(clip,t))
            p,n,pivot_error=sampled.evaluate(world)
            events,stats=C.scan(p,trial.model.faces,trial.affected);es=list(events.values());te=thumb_events(es,trial.model,sampled.names)
            pairs=np.asarray(sorted(set(tuple(w['faces'])for w in mandatory if w['clip']==clip and w['time']==t)),np.int64)
            fixed=C.narrow(p,trial.model.faces,pairs,trial.affected)[0]if len(pairs)else{}
            row={'clip':clip,'time':t,'historicalRejectedOppositionPath':clip=='HandRanges' and 5.2<t<7.4,
                'eventCount':len(es),'thumbInvolvedEventCount':len(te),'events':es,
                'thumbPhysicalContext':[context.event(e,p)for e in te],'statistics':stats,
                'fixedWitnessTestedPairs':pairs.tolist(),'fixedWitnessEvents':list(fixed.values()),
                'helperWorldPivotErrorM':pivot_error,'handEdgeStrain':trial.strain(p)}
            rows.append(row)
            print(json.dumps({'samples':count,'clip':clip,'time':t,'events':len(es),'thumbEvents':len(te)}),flush=True)
        (folder/'historical_inventory_report.json').write_text(json.dumps({'status':'ALL_26_HISTORICAL_POSES_RETESTED_NOT_APPROVED','poses':rows},indent=2)+'\n')
        report['chosenApproximationSamples']=count
        report['historicalRequiredNonOppositionThumbEvents']=[{'clip':r['clip'],'time':r['time'],'events':r['thumbInvolvedEventCount']}for r in rows if not r['historicalRejectedOppositionPath']and r['thumbInvolvedEventCount']]
    report['status']='SAMPLED_CMC_DIAGNOSTICS_COMPLETE_NOT_APPROVED'
    report['inputHashesUnchanged']=hashes=={str(p.relative_to(ROOT)):sha(p)for p in files}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__=='__main__':main()
