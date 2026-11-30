#!/usr/bin/env python3
"""Test a source-informed proximal finger activation field on exact motion.

The existing harmonic ownership, digit-internal weight proportions, thumb
columns, source topology and every joint TRS stay fixed. A delayed smooth
activation reduces pre-branch web transport into a stationary adjacent wall.
All removed non-thumb mass returns to the corresponding Hand column. No
positive influence may be truncated, and this is a virtual diagnostic only.
"""
from pathlib import Path
import argparse
import json
import numpy as np
from fit_finger_pip_volume import ROOT, HandSkin, skin, dense_weights, sha, write, C, FIST
from fit_finger_mcp_volume import classify


def smooth(u):
    u=np.clip(u,0,1);return u*u*(3-2*u)


def field(study,start,end):
    assert .735<=start<end<=.80
    xx=np.abs(study.model.pos[:,0].astype(float))
    old=smooth((xx-.735)/.040);new=smooth((xx-start)/(end-start))
    target_factor=np.minimum(1,np.divide(new,old,out=np.ones_like(old),where=old>0))
    factor=np.ones_like(target_factor)
    d=study.dense.copy();modified_columns=[]
    for side,sign in [('L',1),('R',-1)]:
        cols=[i for i,n in enumerate(study.names)if n.endswith('.'+side) and any(n.startswith(x)for x in ['Index','Middle','Ring','Little'])]
        rows=study.mask&(study.model.pos[:,0]*sign>0)
        # The frozen CMC support replaces some Hand mass near the thumb/index
        # web. Use only its remaining Hand share as the activation reservoir;
        # this keeps the prior thumb field continuous and prevents introducing
        # a fifth slot at the three rows with two CMC and two finger weights.
        thumb_cols=[i for i,n in enumerate(study.names)if n.endswith('.'+side)and n.startswith('Thumb')]
        h=study.dense[:,study.ids['Hand.'+side]]
        thumb=study.dense[:,thumb_cols].sum(1)
        availability=np.divide(h,h+thumb,out=np.ones_like(h),where=(h+thumb)>0)
        factor[rows]=1-availability[rows]*(1-target_factor[rows])
        total=d[:,cols].sum(1)
        d[np.ix_(rows,cols)]*=factor[rows,None]
        d[rows,study.ids['Hand.'+side]]+=total[rows]*(1-factor[rows])
        modified_columns.extend(cols+[study.ids['Hand.'+side]])
    changed=np.any(d!=study.dense,axis=1);count=(d>0).sum(1)
    metrics={'activation_start_m':start,'activation_end_m':end,'old_reference_start_m':.735,'old_reference_end_m':.775,
             'thumb_overlap_protection':'Blend activation strength by existing Hand/(Hand+all Thumb columns); use1 where both are0. All thumb columns remain exact. This is continuous on the mixed thumb/hand field and leaves existing CMC-only reservoirs unchanged.',
             'changed_rows':int(changed.sum()),'maximum_positive_influences':int(count.max()),
             'rows_over_four':int((count>4).sum()),'maximum_unpacked_mass_error':float(np.abs(d.sum(1)-study.dense.sum(1)).max())}
    if count.max()>4:
        bad=np.flatnonzero(count>4)
        metrics['over_limit_examples']=[{'row':int(row),'source_position':study.model.pos[row].tolist(),
                                        'influences':{study.names[i]:float(d[row,i])for i in np.flatnonzero(d[row]>0)}}for row in bad[:10]]
        return None,None,None,metrics
    ji=np.argsort(d,axis=1)[:,-4:][:,::-1].astype(np.uint16);ww=np.take_along_axis(d,ji,axis=1).astype(np.float32)
    ji[~changed]=study.ji[~changed];ww[~changed]=study.ww[~changed]
    actual=dense_weights(ji,ww,len(study.names))
    other=sorted(set(range(len(study.names)))-set(modified_columns))
    assert np.array_equal(actual[:,other],study.dense[:,other])
    assert np.array_equal(ji[~study.mask],study.ji[~study.mask])and np.array_equal(ww[~study.mask],study.ww[~study.mask])
    assert not changed[~study.mask].any()
    metrics.update(discarded_positive_mass=0.,maximum_float32_partition_error=float(np.abs(actual.sum(1)-study.dense.sum(1)).max()),
                   thumb_and_other_nonfinger_columns_exact=True,outside_hand_packed_rows_exact=True,
                   source_geometry_and_all_joint_trs_unchanged=True)
    return ji,ww,factor,metrics


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    parser.add_argument('--start',type=float,default=.7525)
    parser.add_argument('--end',type=float,default=.7825)
    args=parser.parse_args();out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out)
    study=HandSkin(args.input.resolve());ji,ww,factor,metrics=field(study,args.start,args.end)
    write(out/'construction.json',metrics);print(json.dumps(metrics),flush=True)
    if ji is None:
        write(out/'report.json',{'status':'REJECTED_OVER_FOUR_INFLUENCES','construction':metrics});return
    np.savez_compressed(out/'diagnostic_weights.npz',joints=ji,weights=ww,joint_names=np.array(study.names),
                        accessor_row_mask=study.mask,activation_scale=factor,
                        selected_rows=np.flatnonzero(study.mask),selected_joints=ji[study.mask],selected_weights=ww[study.mask],
                        selected_positions=study.model.pos[study.mask])
    cases=[]
    for clip,t in [('FingerProbe',.5),('FingerProbe',1.1),('FingerProbe',1.7),('FingerProbe',2.3),
                   ('FingerProbe',3.5),('FingerProbe',4.1),('FingerProbe',4.7),('FingerProbe',5.3),('HandRanges',4.4)]:
        cases.append((f'{clip}-{t:.6f}',study.trial.mixer.matrices(*study.trial.mixer.sample_local(clip,t))[1]))
    b=ROOT/'evidence/rig_v05/functional_thumb_opposition'
    for label,path in [('functional_thumb_over_fist',FIST),('functional_index_L',b/'endpoints_v02/L_index/virtual_endpoint.npz'),
                       ('functional_index_R',b/'endpoints_v02/R_index/virtual_endpoint.npz')]:
        with np.load(path)as z:cases.append((label,z['global_matrices'].copy()))
    records=[]
    for label,world in cases:
        folder=out/label;folder.mkdir(exist_ok=True)
        mats=study.matrices(world)
        for mode,indices,weights in [('baseline',study.ji,study.ww),('delayed_activation',ji,ww)]:
            p,n=skin(study.model,indices,weights,mats)
            study.model.joints,study.model.weights=indices.astype(np.int64),weights
            events,stats=C.scan(p,study.model.faces,study.trial.affected);es=list(events.values())
            context=classify(study,es,p)
            row={'case':label,'mode':mode,'event_count':len(es),'events':es,'statistics':stats,'physical_context':context,
                 'maximum_finite_minority_side_excursion_m':max([x['maximum_finite_minority_side_excursion_m']for x in context],default=0.),
                 'hand_edge_strain':study.trial.strain(p)}
            write(folder/(mode+'-report.json'),row);np.savez_compressed(folder/(mode+'.npz'),positions=p,normals=n)
            records.append({k:v for k,v in row.items()if k not in ['events','physical_context']})
            print(json.dumps({k:row[k]for k in ['case','mode','event_count','maximum_finite_minority_side_excursion_m']}),flush=True)
    write(out/'report.json',{'status':'PROXIMAL_ACTIVATION_CONTROL_COMPLETE_NOT_APPROVED',
                           'input_weights_sha256':sha(study.weight_path),'input_contract_sha256':sha(study.contract_path),
                           'code_sha256':sha(__file__),'construction':metrics,'cases':records,
                           'anatomical_cause':'Measured inter-digit slot roots are x=.7575001 for Index/Middle/Ring webs and .7545000 for Ring/Little. Existing activation begins at.735, permitting shared pre-branch web vertices to be driven into the unbent neighboring finger wall during differential flexion. This tests a delayed continuous activation without topology/pivot/range edits.'})


if __name__=='__main__':main()
