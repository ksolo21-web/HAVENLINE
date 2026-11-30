#!/usr/bin/env python3
"""Compare three/five angular samples of the causally useful Index DIP field.

The unchanged functional endpoint retains its contact goal. A pure rotational
control removed its gross fold, leaving measured local cap events. This file
evaluates ordinary four-influence glTF approximations without waiving events.
"""
import json
import numpy as np
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT,Trial,C,sha
from fit_sampled_thumb_cmc import SampledCmc
from screen_index_dip_volume import cmc_matrices,skin
from classify_thumb_trial_contacts import Context
from fit_digit_longitudinal import finite_face_normal_witness


def main():
    out=ROOT/'evidence/rig_v05/functional_thumb_opposition/index_dip_sampled_support';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json';pose=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v02/L_index/virtual_endpoint.npz'
    source_report=pose.parent/'report.json';files=[candidate,weights,semantics,pose,source_report]
    inputs={str(p.relative_to(ROOT)):sha(p)for p in files};trial=Trial(candidate,weights,semantics);sampled=SampledCmc(trial,5);model=trial.model
    with np.load(pose)as z:world=z['global_matrices'].copy()
    prior=json.loads(source_report.read_text());padfaces=np.array(prior['selected']['selectedPatchFaces'])
    dense=np.zeros((len(model.pos),len(sampled.names)));np.add.at(dense,(np.arange(len(dense))[:,None],sampled.ji),sampled.ww)
    first,last=[sampled.ids[n]for n in ['Index2.L','Index3.L']];h,t=dense[:,first],dense[:,last];mass=h+t
    fraction=np.divide(t,mass,out=np.zeros(len(mass)),where=mass>0);changed=(h>0)&(t>0)
    context=Context(trial);report={'status':'SAMPLED_DIP_COMPARISON_REQUIRES_INDEPENDENT_VISUAL_CLASSIFICATION','inputSha256':inputs,'codeSha256':sha(__file__),'trials':[],
        'qualityInterpretation':'All true numeric events and finite-plane context retained. No exact-zero requirement or pass score is invented. This is one static endpoint plus declared historical diagnostic probes, not full-cycle approval.'}
    for count in [3,5]:
        names=list(sampled.names);sample_ids=[first];helpers=[];added=[]
        origin=np.linalg.inv(model.ibm[last])[:3,3]
        for k in range(1,count-1):
            f=k/(count-1);name='IndexDIPMid.L'if abs(f-.5)<1e-9 else f'IndexDIP{round(f*100)}.L'
            sample_ids.append(len(names));names.append(name)
            helpers.append({'target':name,'first':'Index2.L','last':'Index3.L','anchor':'Index3.L','fraction':f})
            added.append({'name':name,'parent':'Index3.L','rest_translation':origin.tolist(),'rest_rotation':[0,0,0,1],'rest_scale':[1,1,1]})
        sample_ids.append(last);sample_ids=np.array(sample_ids)
        d=np.pad(dense,((0,0),(0,len(names)-len(sampled.names))));d[:,[first,last]]=0
        u=fraction*(count-1);lo=np.minimum(np.floor(u).astype(int),count-2);alpha=u-lo
        np.add.at(d,(np.arange(len(d)),sample_ids[lo]),mass*(1-alpha));np.add.at(d,(np.arange(len(d)),sample_ids[lo+1]),mass*alpha)
        assert (d>0).sum(1).max()<=4
        ji=np.argsort(d,axis=1)[:,-4:][:,::-1].astype(np.uint16);ww=np.take_along_axis(d,ji,axis=1).astype(np.float32)
        ji[~changed]=sampled.ji[~changed];ww[~changed]=sampled.ww[~changed]
        folder=out/f'samples_{count}';folder.mkdir(exist_ok=True)
        np.savez_compressed(folder/'hand_weights_overlay.npz',joints=ji,weights=ww,joint_names=np.array(names),accessor_row_mask=sampled.mask,
            selected_rows=np.flatnonzero(sampled.mask),selected_joints=ji[sampled.mask],selected_weights=ww[sampled.mask],selected_positions=model.pos[sampled.mask])
        contract={'status':'UNAPPROVED_DIP_HELPER_PROPOSAL','added_joints':sampled.added+added,'transforms':sampled.transforms+helpers,
            'weightsSha256':sha(folder/'hand_weights_overlay.npz'),'maximumInfluences':int((d>0).sum(1).max()),'discardedPositiveMass':0.,
            'changedRowsComparedWithCmc5':int(changed.sum()),'outsideChangedRowsPackedExact':bool(np.array_equal(ji[~changed],sampled.ji[~changed])and np.array_equal(ww[~changed],sampled.ww[~changed])),
            'worldRule':'Shortest-arc fractional global rotation between first and last; fixed anchor equals last global position. Rest_translation uses source-world coordinates. Only selected hand rows may be overlaid on newer body.'}
        (folder/'helper_contract.json').write_text(json.dumps(contract,indent=2)+'\n')
        def evaluate(w):
            mats=list(cmc_matrices(sampled,w))
            a=Rotation.from_matrix(w[trial.names['Index2.L'],:3,:3]);b=Rotation.from_matrix(w[trial.names['Index3.L'],:3,:3])
            for item in helpers:
                hm=np.eye(4);hm[:3,:3]=(a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*item['fraction'])).as_matrix();hm[:3,3]=w[trial.names['Index3.L'],:3,3]
                mats.append(hm@model.ibm[last])
            return skin(model,ji,ww,np.array(mats))
        context.joint_names=names;model.joints,model.weights=ji.astype(np.int64),ww
        rows=[]
        for label,w in [('functional_index_endpoint',world),('isolated_index_probe',trial.mixer.matrices(*trial.mixer.sample_local('FingerProbe',.5))[1]),('unchanged_full_grip',trial.mixer.matrices(*trial.mixer.sample_local('HandRanges',2.7))[1])]:
            p,n=evaluate(w);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
            events,stats=C.scan(p,model.faces,trial.affected);es=list(events.values())
            local=[e for e in es if changed[model.faces[[e['face_a'],e['face_b']]]].any()]
            context_rows=[]
            for e in local:
                x=context.event(e,p);a,b=p[model.faces[[e['face_a'],e['face_b']]]]
                x['finiteProjectionContext']={'a_to_b':finite_face_normal_witness(a,b),'b_to_a':finite_face_normal_witness(b,a)};context_rows.append(x)
            tri=p[model.faces[padfaces]];centers=tri.mean(1);nn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);nn/=np.linalg.norm(nn,axis=1,keepdims=True)
            row={'case':label,'eventCount':len(es),'dipAffectedEvents':len(local),'events':es,'dipPhysicalContext':context_rows,'statistics':stats,'handEdgeStrain':trial.strain(p)}
            if label=='functional_index_endpoint':row.update(padGapM=float(np.linalg.norm(centers[0]-centers[1])),targetOffsetErrorM=float(np.linalg.norm(centers[0]-centers[1]-.001*nn[1])),outwardNormalDot=float(nn[0]@nn[1]))
            np.savez_compressed(folder/(label+'.npz'),positions=p,normals=n)
            rows.append(row);print(json.dumps({'samples':count,'case':label,'events':len(es),'dipAffected':len(local),'gap':row.get('padGapM')}),flush=True)
        (folder/'diagnostics.json').write_text(json.dumps({'cases':rows},indent=2)+'\n')
        report['trials'].append({'samples':count,'contractSha256':sha(folder/'helper_contract.json'),'cases':[{k:v for k,v in r.items()if k not in ['events','dipPhysicalContext']}for r in rows]})
        (out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n')
    report['inputHashesUnchanged']=inputs=={str(p.relative_to(ROOT)):sha(p)for p in files};assert report['inputHashesUnchanged']
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':main()
