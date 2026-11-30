#!/usr/bin/env python3
"""Bounded four-finger linear longitudinal skin trials; frozen geometry/motion.

Preserves actual packed v02c legacy per-digit totals and all non-finger columns.
Profiles requiring more than four influences are rejected, never truncated.
All outputs are virtual proposals, not rig exports or independent approval.
"""
from pathlib import Path
from types import SimpleNamespace
import argparse
import gzip
import hashlib
import json
import os
import sys
import time
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'evidence/rig_v05/digit_longitudinal_fit'
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
sys.path.insert(0,str(ROOT/'recovered_checkpoint/pipeline_tools'))
import render_glb as renderer
import full_surface_delta_scan as C

RIG=ROOT/'local_rig/character1-slender-rig-v05.glb'
BASE=ROOT/'evidence/rig_v05/thumb_midpoint_fit/v02c_legacy/weights.npz'
BASE_DIAG=BASE.parent/'complete-hand-diagnostics.json'
MAP=ROOT/'evidence/hand_weights/v02c/ownership.npz'
LANDMARKS=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
EXPECTED={'rig':'52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838',
          'base':'8eb1af6a0e5378f51c901b0bf97580063abb0ae633bda50770281bb221b38e67',
          'map':'26b1c0059082f2f29ffbcbc26e8f00133a9df45c21f8faa4f5beee093743dfae'}


def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def write(path,data):path.write_text(json.dumps(data,indent=2,allow_nan=False)+'\n')


def finite_face_normal_witness(a,b):
    """Local signed projection context, not volumetric penetration depth.

    Same finite-triangle clipping construction as the previous independently
    checked garment diagnostic, included here for reproducibility.
    """
    normal=np.cross(b[1]-b[0],b[2]-b[0]);size=np.linalg.norm(normal)
    if size<=1e-14:return {'unclassified':'degenerate finite triangle'}
    normal/=size
    distances=(a-b[0])@normal
    projected=a-distances[:,None]*normal
    bb=np.array([C.barycentric(p,b) for p in projected])
    polygon=[(np.eye(3)[i].copy(),bb[i].copy()) for i in range(3)]
    for coordinate in range(3):
        if not polygon:break
        result=[];previous=polygon[-1];dp=previous[1][coordinate]
        for current in polygon:
            dc=current[1][coordinate]
            if (dc>=0)!=(dp>=0) and abs(dp-dc)>1e-30:
                alpha=dp/(dp-dc)
                result.append(tuple(p+alpha*(q-p) for p,q in zip(previous,current)))
            if dc>=0:result.append(current)
            previous,dp=current,dc
        polygon=result
    if not polygon:return {'finite_projection_overlap':False}
    values=[]
    for ba,bbc in polygon:
        point=ba@a;distance=float((point-b[0])@normal);projection=point-distance*normal
        assert np.linalg.norm(projection-bbc@b)<1e-9
        assert ba.min()>=-1e-9 and bbc.min()>=-1e-9
        values.append({'signed_normal_distance_m':distance,'a_surface_point_m':point.tolist(),
                       'b_plane_projection_in_triangle_m':projection.tolist(),
                       'a_barycentric':ba.tolist(),'b_barycentric':bbc.tolist()})
    return {'finite_projection_overlap':True,'b_oriented_normal':normal.tolist(),
            'minimum':min(values,key=lambda x:x['signed_normal_distance_m']),
            'maximum':max(values,key=lambda x:x['signed_normal_distance_m'])}


def finite_context_checks():
    b=np.array([[0.,0,0],[1.,0,0],[0.,1,0]])
    a=np.array([[.2,.2,-.03],[.3,.2,.01],[.2,.3,.02]])
    result=finite_face_normal_witness(a,b)
    assert abs(result['minimum']['signed_normal_distance_m']+.03)<1e-12
    assert abs(result['maximum']['signed_normal_distance_m']-.02)<1e-12
    outside=a.copy();outside[:,0]+=4
    assert finite_face_normal_witness(outside,b)['finite_projection_overlap'] is False
    clipped=np.array([[-1.,.2,-.1],[.5,.2,.05],[.5,.5,.05]])
    result=finite_face_normal_witness(clipped,b)
    assert abs(result['minimum']['signed_normal_distance_m'])<1e-12


class Study:
    def __init__(self):
        assert sha(RIG)==EXPECTED['rig'] and sha(BASE)==EXPECTED['base'] and sha(MAP)==EXPECTED['map']
        self.model=renderer.GLB(RIG)
        self.names=[self.model.j['nodes'][j]['name'] for j in self.model.skin['joints']]
        self.ids={name:i for i,name in enumerate(self.names)}
        source=np.load(BASE);self.joints=source['joints'];self.weights=source['weights']
        self.dense=np.zeros((len(self.model.pos),len(self.names)))
        np.add.at(self.dense,(np.arange(len(self.model.pos))[:,None],self.joints),self.weights)
        self.hands=json.loads(LANDMARKS.read_text())['hands']
        self.chains=[]
        for side,sign in [('L',1),('R',-1)]:
            for digit in ['index','middle','ring','little']:
                chain=self.hands[side]['digits'][digit]['joints']
                ids=[self.ids[f'{digit.capitalize()}{k}.{side}'] for k in [1,2,3]]
                self.chains.append({'side':side,'sign':sign,'digit':digit,'ids':ids,
                                    'pip':sign*chain['PIP']['position'][0],
                                    'dip':sign*chain['DIP']['position'][0]})
        self.finger_columns=np.array([i for chain in self.chains for i in chain['ids']],int)
        self.finger_rows=self.dense[:,self.finger_columns].sum(1)>0
        self.affected=self.finger_rows[self.model.faces].any(1)
        self.other_columns=np.setdiff1d(np.arange(len(self.names)),self.finger_columns)
        self.clips={a['name']:i for i,a in enumerate(self.model.j['animations'])}
        old=json.loads(BASE_DIAG.read_text());self.old_cases=old['poses']
        inventory={(row['clip'],round(row['time'],6)) for row in self.old_cases}
        # Same diagnostic extrema, plus ascending/descending quarter pulses for
        # each actual non-thumb digit and each full-hand range state.
        for digit_index in [0,1,2,3,5,6,7,8]:
            inventory.update(('FingerProbe',round(.2+digit_index*.6+u*.6,6)) for u in [.25,.75])
        inventory.update(('FingerProbe',t) for t in [0.,6.75,7.45,8.])
        for start,end in [(.2,1.6),(1.8,3.6),(3.8,5.),(7.6,9.2)]:
            inventory.update(('HandRanges',round(start+(end-start)*u,6)) for u in [.25,.75])
        self.inventory=sorted(inventory)
        self.matrices={key:self.model.globals(self.clips[key[0]],key[1])[self.model.skin['joints']]@self.model.ibm for key in self.inventory}
        f=self.model.faces[self.affected]
        self.edges=np.unique(np.sort(np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),axis=1),axis=0)
        self.rest_length=np.linalg.norm(self.model.pos[self.edges[:,0]].astype(float)-self.model.pos[self.edges[:,1]],axis=1)
        self.edge_ok=self.rest_length>=.001

    def pose(self,key,joints,weights,normals=False):
        mats=self.matrices[key]
        blend=np.einsum('vk,vkij->vij',weights,mats[joints])
        p=np.einsum('vij,vj->vi',blend[:,:3,:3],self.model.pos)+blend[:,:3,3]
        if normals:
            n=np.einsum('vij,vj->vi',blend[:,:3,:3],self.model.norm)
            n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-20)
            return p,n
        return p

    def profile(self,pip_width,dip_width,core_bound=False,only_chain=None):
        result=self.dense.copy();x=self.model.pos[:,0].astype(float);actual_widths=[]
        for chain in self.chains:
            if only_chain is not None and chain['side']+'.'+chain['digit']!=only_chain:continue
            xx=chain['sign']*x
            actual_pip_width=min(pip_width,2*(chain['pip']-.75775)) if core_bound else pip_width
            assert actual_pip_width>0
            actual_widths.append({'digit':chain['side']+'.'+chain['digit'],
                                 'actual_pip_width_m':actual_pip_width,
                                 'pip_ramp_start_x':chain['pip']-actual_pip_width/2,
                                 'pip_ramp_end_x':chain['pip']+actual_pip_width/2})
            pip=np.clip((xx-chain['pip']+actual_pip_width/2)/actual_pip_width,0,1)
            dip=np.clip((xx-chain['dip']+dip_width/2)/dip_width,0,1)
            assert (pip-dip).min()>=-1e-12
            fractions=np.stack([1-pip,pip-dip,dip],axis=1)
            total=self.dense[:,chain['ids']].sum(1)
            result[:,chain['ids']]=total[:,None]*fractions
        count=(result>0).sum(1)
        lost=np.sort(result,axis=1)[:,:-4].sum(1)
        info={'pip_width_m':pip_width,'dip_width_m':dip_width,
              'profile':'linear cumulative [1-PIP,PIP-DIP,DIP]; finite continuous ramps centered at measured source-X joint stations',
              'rows_requiring_more_than_four_influences':int((count>4).sum()),
              'maximum_positive_influence_count':int(count.max()),
              'pip_start_constrained_to_verified_core':core_bound,
              'selected_chain':only_chain or 'all_eight_non_thumb_chains',
              'actual_digit_pip_profiles':actual_widths,
              'mass_that_would_be_lost_by_prohibited_top4_truncation':float(lost.max())}
        if (count>4).any():
            info['status']='BLOCKED_BY_EXACT_DIGIT_TOTAL_AND_FOUR_WEIGHT_CONTRACT'
            return None,None,info
        changed=np.any(result!=self.dense,axis=1)
        top=np.argsort(result,axis=1)[:,-4:][:,::-1]
        ji=self.joints.copy();ww=self.weights.copy()
        ji[changed]=top[changed]
        ww[changed]=np.take_along_axis(result,top,axis=1)[changed].astype(np.float32)
        actual=np.zeros_like(result);np.add.at(actual,(np.arange(len(actual))[:,None],ji),ww)
        group_errors=[float(np.max(np.abs(actual[:,c['ids']].sum(1)-self.dense[:,c['ids']].sum(1)))) for c in self.chains]
        assert np.array_equal(actual[:,self.other_columns],self.dense[:,self.other_columns])
        if only_chain is not None:
            selected=next(c['ids'] for c in self.chains if c['side']+'.'+c['digit']==only_chain)
            other=np.setdiff1d(np.arange(len(self.names)),selected)
            assert np.array_equal(actual[:,other],self.dense[:,other])
        assert max(group_errors)<1e-7
        assert np.array_equal(ji[~self.finger_rows],self.joints[~self.finger_rows])
        assert np.array_equal(ww[~self.finger_rows],self.weights[~self.finger_rows])
        info.update(status='PACKING_AND_PRESERVATION_PASS_NOT_DEFORMATION_APPROVAL',
                    changed_accessor_rows=int(changed.sum()),
                    all_nonfinger_dense_columns_exact=True,
                    all_outside_finger_packed_rows_exact=True,
                    max_digit_total_float32_partition_error=max(group_errors),
                    max_weight_row_sum_error=float(np.max(np.abs(ww.astype(float).sum(1)-1))),
                    no_weight_truncation_or_global_renormalization=True)
        return ji,ww,info

    def strain(self,p):
        lengths=np.linalg.norm(p[self.edges[:,0]]-p[self.edges[:,1]],axis=1)
        ratio=lengths/np.maximum(self.rest_length,1e-30);extension=lengths-self.rest_length
        selected=np.flatnonzero(self.edge_ok);imax=int(selected[np.argmax(ratio[selected])]);imin=int(selected[np.argmin(ratio[selected])]);iext=int(np.argmax(extension))
        return {'max_ratio_rest_at_least_1mm':float(ratio[imax]),'min_ratio_rest_at_least_1mm':float(ratio[imin]),
                'max_extension_m':float(extension.max()),'max_ratio_original_rows':self.edges[imax].tolist(),
                'min_ratio_original_rows':self.edges[imin].tolist(),'max_extension_original_rows':self.edges[iext].tolist(),
                'max_extension_rest_length_m':float(self.rest_length[iext]),'max_extension_posed_length_m':float(lengths[iext])}


def screen(study,core_bound=False,only_chain=None):
    report={'status':'BOUNDED_VIRTUAL_WEIGHT_PROFILES_NOT_APPROVED','input_sha256':EXPECTED,
            'baseline_note':'Actual packed v02c legacy weights, not a byte-equivalent claim to v05 or to the untruncated ownership field.',
            'geometry_motion_and_nonfinger_columns':'Unchanged',
            'whole_scan_inventory':study.inventory,'affected_four_finger_faces':int(study.affected.sum()),
            'chains':study.chains,'profiles':[]}
    for wp in [.028,.040,.050]:
        if core_bound and wp==.028:continue
        for wd in [.024,.030,.040]:
            label=(only_chain.replace('.','_')+'_' if only_chain else '')+f'linear_{round(wp*1000):03}_{round(wd*1000):03}'+('_core' if core_bound else '')
            ji,ww,info=study.profile(wp,wd,core_bound,only_chain);info['name']=label
            folder=OUT/label;folder.mkdir(exist_ok=True)
            if ji is None:
                report['profiles'].append(info);write(folder/'profile.json',info);continue
            np.savez_compressed(folder/'weights.npz',joints=ji,weights=ww)
            modified=np.any(ji!=study.joints,axis=1)|np.any(ww!=study.weights,axis=1)
            np.save(folder/'modified-accessor-rows.npy',np.flatnonzero(modified))
            info['weights_sha256']=sha(folder/'weights.npz');cases=[]
            for old in study.old_cases:
                key=(old['clip'],round(old['time'],6));p=study.pose(key,ji,ww)
                relevant=[e for e in old['events'] if study.affected[e['face_a']] or study.affected[e['face_b']]]
                pairs=np.array([(e['face_a'],e['face_b']) for e in relevant],dtype=np.int64).reshape(-1,2)
                events,stats=C.narrow(p,study.model.faces,pairs,study.affected) if len(pairs) else ({},{})
                seed=np.array([[183271,185389]],np.int64)
                direct,_=C.narrow(p,study.model.faces,seed,study.affected)
                cases.append({'clip':key[0],'time_s':key[1],'original_relevant_pairs_tested':len(pairs),
                              'remaining_original_pair_events':list(events.values()),'same_ring_seed_pair_intersects':bool(direct),
                              'strain':study.strain(p)})
            info['original_pair_event_occurrences_remaining']=sum(len(x['remaining_original_pair_events']) for x in cases)
            info['seed_pair_event_occurrences']=sum(x['same_ring_seed_pair_intersects'] for x in cases)
            info['diagnostic_cases']=cases
            write(folder/'profile.json',info);report['profiles'].append(info)
            print(json.dumps({k:v for k,v in info.items() if k!='diagnostic_cases'}),flush=True)
    name=('screening-'+only_chain.replace('.','_')+'-' if only_chain else 'screening-')+('core-bounded-report.json' if core_bound else 'report.json')
    write(OUT/name,report)


def full(study,label):
    folder=OUT/label;spec=json.loads((folder/'profile.json').read_text())
    assert sha(folder/'weights.npz')==spec['weights_sha256']
    arrays=np.load(folder/'weights.npz');ji=arrays['joints'];ww=arrays['weights']
    baseline_dir=OUT/'baseline_full';baseline_dir.mkdir(exist_ok=True)
    out=folder/'full';out.mkdir(exist_ok=True)
    report={'status':'FULL_AFFECTED_SURFACE_DIAGNOSTIC_IN_PROGRESS_NOT_APPROVED','input_sha256':EXPECTED,
            'weights_sha256':spec['weights_sha256'],'profile':label,
            'scope':'Every four-finger-influenced face against the entire185450-triangle mesh at all declared extrema and quarter-range samples. Coplanar/shared-boundary rules unchanged.',
            'inventory_count':len(study.inventory),'affected_faces':int(study.affected.sum()),'poses':[]}
    for key in study.inventory:
        start=time.monotonic();tag=f'{key[0]}-{key[1]:.6f}'
        bp=baseline_dir/(tag+'.json.gz')
        if bp.exists():
            with gzip.open(bp,'rt') as stream:baseline=json.load(stream)
        else:
            p=study.pose(key,study.joints,study.weights);events,stats=C.scan(p,study.model.faces,study.affected)
            baseline={'events':list(events.values()),'statistics':stats,'strain':study.strain(p)}
            with gzip.open(bp,'wt') as stream:json.dump(baseline,stream)
        p=study.pose(key,ji,ww);events,stats=C.scan(p,study.model.faces,study.affected)
        before={(e['face_a'],e['face_b']):e for e in baseline['events']}
        new=[e for pair,e in events.items() if pair not in before]
        shared=[e['intersection_length_m']-before[pair]['intersection_length_m'] for pair,e in events.items() if pair in before]
        with gzip.open(out/(tag+'-events.json.gz'),'wt') as stream:json.dump(list(events.values()),stream)
        row={'clip':key[0],'time_s':key[1],'baseline_events':len(before),'trial_events':len(events),
             'new_pair_ids_vs_baseline':len(new),'maximum_shared_segment_change_m':max(shared,default=0),
             'maximum_intersection_segment_m':max([e['intersection_length_m'] for e in events.values()],default=0),
             'seed_pair_intersects':(183271,185389) in events,
             'statistics':stats,'baseline_strain':baseline['strain'],'strain':study.strain(p),
             'elapsed_s':time.monotonic()-start}
        report['poses'].append(row);write(out/'report.partial.json',report)
        print(json.dumps(row),flush=True)
    report['status']='BOUNDED_DIAGNOSTICS_COMPLETE_NOT_INDEPENDENTLY_APPROVED'
    report['total_event_occurrences']=sum(x['trial_events'] for x in report['poses'])
    report['total_baseline_event_occurrences']=sum(x['baseline_events'] for x in report['poses'])
    report['poses_with_events']=sum(x['trial_events']>0 for x in report['poses'])
    report['unclassified_degenerate_pairs']=sum(x['statistics']['degenerate_pairs_unclassified'] for x in report['poses'])
    write(out/'report.json',report)


def render(study,label):
    from PIL import Image
    folder=OUT/label;spec=json.loads((folder/'profile.json').read_text())
    assert sha(folder/'weights.npz')==spec['weights_sha256']
    data=np.load(folder/'weights.npz');ji=data['joints'];ww=data['weights']
    out=folder/'renders';out.mkdir(exist_ok=True)
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    referenced=np.zeros(len(study.model.pos),bool);referenced[np.unique(study.model.faces)]=True
    roi={side:np.flatnonzero((study.model.pos[:,0]*sign>.68)&(study.model.pos[:,1]>.32)&(study.model.pos[:,1]<.55)&referenced) for side,sign in [('L',1),('R',-1)]}
    views=[('dorsal',0,75),('palm',0,-75),('edge',0,0)];frames=[]
    for key in [('FingerProbe',1.7),('FingerProbe',4.7),('HandRanges',2.7),('FingerProbe',7.1),('HandRanges',4.4),('HandRanges',8.4)]:
        p,n=study.pose(key,ji,ww,normals=True)
        proxy=SimpleNamespace(path=study.model.path,faces=study.model.faces,uv=study.model.uv,tex=study.model.tex,pose=lambda *args:(p,n))
        composite=Image.new('RGB',(2400,1480),'#17212c')
        for row,side in enumerate(['L','R']):
            center=(p[roi[side]].min(0)+p[roi[side]].max(0))/2
            for col,(view,angle,elevation) in enumerate(views):
                im=renderer.render(proxy,out/'scratch.png',angle=angle,elevation=elevation,size=(800,740),center=center,span=.29,
                                   caption=f'{label} | {key[0]} {key[1]:.3f} | {side} {view} | VIRTUAL')
                composite.paste(im,(col*800,row*740))
        image=out/f'{key[0]}-{key[1]:.3f}.jpg';composite.save(image)
        frames.append({'clip':key[0],'time_s':key[1],'path':str(image.relative_to(OUT)),'sha256':sha(image)})
        write(out/'manifest.json',{'weights_sha256':spec['weights_sha256'],'all_source_triangles_retained':True,
                                  'views':views,'frames':frames,'status':'Actual CPU texture/posed-normal builder views; full PBR and independent approval pending.'})
        print(json.dumps(frames[-1]),flush=True)


def audit(study,label):
    """Compare existing event extents and actual changed-edge deformation.

    Finite-face normal distances are local plane context, never penetration
    depth. This audits the already completed bounded pose inventory and does
    not extrapolate to unsampled motion.
    """
    finite_context_checks()
    folder=OUT/label;profile=json.loads((folder/'profile.json').read_text())
    assert sha(folder/'weights.npz')==profile['weights_sha256']
    arrays=np.load(folder/'weights.npz');ji=arrays['joints'];ww=arrays['weights']
    dense=np.zeros_like(study.dense)
    np.add.at(dense,(np.arange(len(dense))[:,None],ji),ww)
    changed=np.any(dense!=study.dense,axis=1)
    packed_changed=np.any(ji!=study.joints,axis=1)|np.any(ww!=study.weights,axis=1)
    selected=np.flatnonzero(np.any(dense!=study.dense,axis=0))
    all_edges=study.edges
    edge_mask=changed[all_edges].any(1)
    edges=all_edges[edge_mask]
    lengths0=study.rest_length[edge_mask]
    ok=lengths0>=.001
    report={
        'status':'BOUNDED_BUILDER_AUDIT_NOT_INDEPENDENT_APPROVAL',
        'input_sha256':EXPECTED,'weights_sha256':profile['weights_sha256'],
        'code_sha256':sha(Path(__file__)),
        'selected_changed_columns':[study.names[i] for i in selected],
        'changed_dense_accessor_rows':int(changed.sum()),
        'changed_packed_accessor_rows':int(packed_changed.sum()),
        'changed_region_edges':len(edges),
        'local_plane_context_limit':'Signed offsets from one finite triangle to the other oriented plane, clipped to the finite footprint. Neither intersection segment nor local plane offset is volumetric penetration depth.',
        'poses':[],'shared_event_context':[]}
    report['nonselected_dense_columns_exact']=bool(np.array_equal(dense[:,np.setdiff1d(np.arange(len(study.names)),selected)],study.dense[:,np.setdiff1d(np.arange(len(study.names)),selected)]))
    report['unmodified_packed_rows_exact']=bool(np.array_equal(ji[~packed_changed],study.joints[~packed_changed]) and np.array_equal(ww[~packed_changed],study.weights[~packed_changed]))
    report['max_selected_group_total_partition_error']=float(np.max(np.abs(dense[:,selected].sum(1)-study.dense[:,selected].sum(1))))
    report['max_row_sum_error']=float(np.max(np.abs(ww.astype(float).sum(1)-1)))
    def metrics(p):
        length=np.linalg.norm(p[edges[:,0]]-p[edges[:,1]],axis=1)
        ratio=length/np.maximum(lengths0,1e-30)
        chosen=np.flatnonzero(ok)
        imax=int(chosen[np.argmax(ratio[chosen])]);imin=int(chosen[np.argmin(ratio[chosen])]);iext=int(np.argmax(length-lengths0))
        return length,{'max_ratio_rest_at_least_1mm':float(ratio[imax]),'min_ratio_rest_at_least_1mm':float(ratio[imin]),
                       'max_extension_m':float((length-lengths0)[iext]),'max_ratio_edge':edges[imax].tolist(),
                       'min_ratio_edge':edges[imin].tolist(),'max_extension_edge':edges[iext].tolist()}
    def describe(p,pair):
        a,b=(p[study.model.faces[f]] for f in pair)
        return {'a_to_b':finite_face_normal_witness(a,b),
                'b_to_a':finite_face_normal_witness(b,a)}
    def bipolar(value):
        if not value.get('finite_projection_overlap'):return 0.
        lo=value['minimum']['signed_normal_distance_m'];hi=value['maximum']['signed_normal_distance_m']
        return min(-min(lo,0.),max(hi,0.))
    for key in study.inventory:
        tag=f'{key[0]}-{key[1]:.6f}'
        b=study.pose(key,study.joints,study.weights);p=study.pose(key,ji,ww)
        lb,mb=metrics(b);lp,mp=metrics(p)
        delta=lp-lb;imax=int(np.argmax(delta));imin=int(np.argmin(delta))
        with gzip.open(OUT/'baseline_full'/(tag+'.json.gz'),'rt') as f:
            base={(e['face_a'],e['face_b']):e for e in json.load(f)['events']}
        with gzip.open(folder/'full'/(tag+'-events.json.gz'),'rt') as f:
            events={(e['face_a'],e['face_b']):e for e in json.load(f)}
        contexts=[]
        for pair,event in events.items():
            if pair not in base:raise AssertionError('Unexpected new pair; preserve and classify before recommendation')
            original=base[pair]
            if not changed[study.model.faces[list(pair)]].any():continue
            ds=event['intersection_length_m']-original['intersection_length_m']
            da=event['coplanar_overlap_area_m2']-original['coplanar_overlap_area_m2']
            bc=describe(b,pair);pc=describe(p,pair)
            row={'clip':key[0],'time_s':key[1],'face_a':pair[0],'face_b':pair[1],
                 'baseline_event':original,'trial_event':event,
                 'intersection_segment_change_m':ds,'coplanar_overlap_area_change_m2':da,
                 'baseline_finite_normal':bc,'trial_finite_normal':pc,
                 'baseline_bipolar_plane_straddle_m':{d:bipolar(bc[d]) for d in ['a_to_b','b_to_a']},
                 'trial_bipolar_plane_straddle_m':{d:bipolar(pc[d]) for d in ['a_to_b','b_to_a']},
                 'source_a_positions':study.model.pos[study.model.faces[pair[0]]].tolist(),
                 'source_b_positions':study.model.pos[study.model.faces[pair[1]]].tolist()}
            contexts.append(row)
        report['shared_event_context'].extend(contexts)
        report['poses'].append({'clip':key[0],'time_s':key[1],
            'unmodified_row_pose_max_error_m':float(np.max(np.abs(b[~packed_changed]-p[~packed_changed]))),
            'baseline_changed_region_strain':mb,'trial_changed_region_strain':mp,
            'largest_edge_length_increase_m':float(delta[imax]),'largest_edge_length_increase_edge':edges[imax].tolist(),
            'largest_edge_length_decrease_m':float(delta[imin]),'largest_edge_length_decrease_edge':edges[imin].tolist(),
            'edge_length_increase_witness':{'rest_m':float(lengths0[imax]),'baseline_m':float(lb[imax]),'trial_m':float(lp[imax])},
            'edge_length_decrease_witness':{'rest_m':float(lengths0[imin]),'baseline_m':float(lb[imin]),'trial_m':float(lp[imin])},
            'shared_events_on_changed_rows':len(contexts),
            'shared_events_with_increased_extent':sum(x['intersection_segment_change_m']>1e-9 or x['coplanar_overlap_area_change_m2']>1e-16 for x in contexts)})
    report['shared_event_context_count']=len(report['shared_event_context'])
    report['maximum_shared_segment_change_m']=max([x['intersection_segment_change_m'] for x in report['shared_event_context']],default=0)
    report['maximum_shared_coplanar_area_change_m2']=max([x['coplanar_overlap_area_change_m2'] for x in report['shared_event_context']],default=0)
    report['maximum_bipolar_plane_straddle_change_m']=max([x['trial_bipolar_plane_straddle_m'][d]-x['baseline_bipolar_plane_straddle_m'][d] for x in report['shared_event_context'] for d in ['a_to_b','b_to_a']],default=0)
    report['maximum_unmodified_row_pose_error_m']=max(x['unmodified_row_pose_max_error_m'] for x in report['poses'])
    write(folder/'bounded-comparison-audit.json',report)
    print(json.dumps({k:v for k,v in report.items() if k not in ['poses','shared_event_context']},indent=2),flush=True)


def compare(study,label):
    """Actual baseline/trial right Ring views for the local strain tradeoff."""
    from PIL import Image
    folder=OUT/label;profile=json.loads((folder/'profile.json').read_text())
    assert sha(folder/'weights.npz')==profile['weights_sha256']
    arrays=np.load(folder/'weights.npz');ji=arrays['joints'];ww=arrays['weights']
    out=folder/'comparisons';out.mkdir(exist_ok=True)
    os.environ['RIG_CRITIC_RASTER_LIBRARY']=str(ROOT/'pipeline_tools/source_identity_raster.so')
    ids=[study.ids[f'Ring{k}.R'] for k in [1,2,3]]
    roi=np.flatnonzero((study.dense[:,ids].sum(1)>.8)&(-study.model.pos[:,0]>.765))
    manifest={'weights_sha256':profile['weights_sha256'],'baseline_sha256':EXPECTED['base'],
              'purpose':'Actual same-camera top/palm/edge shape comparison at largest local strain and isolated Ring pulse; all source triangles retained.',
              'frames':[]}
    for key in [('FingerProbe',4.7),('HandRanges',2.7)]:
        baseline=study.pose(key,study.joints,study.weights,normals=True)
        trial=study.pose(key,ji,ww,normals=True)
        extent=np.concatenate([baseline[0][roi],trial[0][roi]])
        center=(extent.min(0)+extent.max(0))/2
        composite=Image.new('RGB',(2400,1200),'#17212c')
        for row,(tag,(p,n)) in enumerate([('v02c legacy baseline',baseline),(label,trial)]):
            proxy=SimpleNamespace(path=study.model.path,faces=study.model.faces,uv=study.model.uv,tex=study.model.tex,pose=lambda *args:(p,n))
            for col,(view,angle,elevation) in enumerate([('dorsal',0,75),('palm',0,-75),('edge',0,0)]):
                im=renderer.render(proxy,out/'scratch.png',angle=angle,elevation=elevation,size=(800,600),center=center,span=.14,
                                   caption=f'{tag} | {key[0]} {key[1]:.3f} | R Ring {view} | VIRTUAL')
                composite.paste(im,(800*col,600*row))
        path=out/f'{key[0]}-{key[1]:.3f}-baseline-vs-trial.jpg';composite.save(path)
        manifest['frames'].append({'clip':key[0],'time_s':key[1],'path':str(path.relative_to(folder)),'sha256':sha(path)})
        write(out/'manifest.json',manifest);print(json.dumps(manifest['frames'][-1]),flush=True)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('stage',choices=['screen','full','render','audit','compare'])
    parser.add_argument('--profile',default='linear_028_024')
    parser.add_argument('--core-bound',action='store_true',help='Limit a PIP ramp to start no earlier than the verified distal topology core.')
    parser.add_argument('--chain',choices=['L.index','L.middle','L.ring','L.little','R.index','R.middle','R.ring','R.little'],help='Bound the trial to one source digit; every other skin column remains exact.')
    args=parser.parse_args();OUT.mkdir(exist_ok=True);study=Study()
    if args.stage=='screen':screen(study,args.core_bound,args.chain)
    elif args.stage=='full':full(study,args.profile)
    elif args.stage=='audit':audit(study,args.profile)
    elif args.stage=='compare':compare(study,args.profile)
    else:render(study,args.profile)
    assert sha(RIG)==EXPECTED['rig'] and sha(BASE)==EXPECTED['base'] and sha(MAP)==EXPECTED['map']


if __name__=='__main__':main()
