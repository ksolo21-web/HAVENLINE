#!/usr/bin/env python3
"""Causal MCP/root-web volume control with exact latent ownership accounting.

For every Hand/Finger1 mixture, partition the existing Hand mass among the
present Finger1 columns in proportion to their original masses. Replacing each
Hand_i/Finger1_i pair by a half-angle helper preserves its latent Hand and digit
contribution exactly before float32 storage. This is a diagnostic, not a release.
"""
from pathlib import Path
import argparse
import copy
import json
import numpy as np
from scipy.spatial.transform import Rotation
from fit_finger_pip_volume import ROOT, HandSkin, skin, dense_weights, sha, write, C, FIST
from fit_digit_longitudinal import finite_face_normal_witness


class McpControl:
    def __init__(self, study, chains, resolve_overflow=False):
        self.study = study; self.chains = chains
        self.fields = []; self.names = study.names.copy(); self.added = copy.deepcopy(study.added)
        self.transforms = copy.deepcopy(study.transforms); self.ibm = list(study.ibm)
        d = np.pad(study.dense, ((0, 0), (0, len(chains))))
        for side in ['L', 'R']:
            hand = study.ids['Hand.'+side]
            members = [study.ids[x+'1.'+side] for x in ['Index', 'Middle', 'Ring', 'Little']]
            total = study.dense[:, members].sum(1)
            for chain in chains:
                digit, which = chain.split('.')
                if which != side: continue
                first_name, last_name = 'Hand.'+side, digit+'1.'+side
                last = study.ids[last_name]
                v = study.dense[:, last].copy()
                fraction = np.divide(v, total, out=np.zeros_like(v), where=total > 0)
                h = study.dense[:, hand]*fraction
                moved = np.minimum(h, v)
                helper = len(self.names); name = digit+'MCPMid.'+side; self.names.append(name)
                d[:, hand] -= moved; d[:, last] -= moved; d[:, helper] = 2*moved
                pivot = study.rest[last_name]
                self.added.append({'name': name, 'parent': last_name, 'rest_translation': pivot.tolist(),
                                   'rest_rotation': [0,0,0,1], 'rest_scale': [1,1,1]})
                self.transforms.append({'target': name, 'first': first_name, 'last': last_name,
                                        'anchor': last_name, 'fraction': .5})
                ibm = np.eye(4); ibm[:3,3] = -pivot; self.ibm.append(ibm)
                self.fields.append({'chain': chain, 'hand': hand, 'last': last, 'helper': helper,
                                    'h': h, 'v': v, 'changed': moved > 0, 'pivot': pivot})
        assert d.min() >= -1e-14
        d[d < 0] = 0
        # Roundoff-only residual Hand mass can arise from summing allocations.
        for side in ['L', 'R']:
            j = study.ids['Hand.'+side]
            tiny = (d[:,j] > 0)&(d[:,j] < 1e-14)
            d[tiny,j] = 0
        overflow_before=np.flatnonzero((d>0).sum(1)>4)
        self.ownership=[{'helper':x['helper'],'hand':x['hand'],'last':x['last'],'fraction':.5}for x in self.fields]
        resolved=[]
        if resolve_overflow and len(overflow_before):
            # At these twelve stored rows, a pre-existing Thumb CMC column
            # leaves no fourth slot for two independently bracketed MCP pairs.
            # Represent each existing Hand_i/Finger1_i pair by its exact
            # spherical fraction instead. This adds named source-fixed helper
            # angles, NOT a dropped influence or a changed latent owner mass.
            assert len(chains)==8 and len(set(chains))==8
            cache={}
            for row in overflow_before:
                for side in ['L','R']:
                    fields=[f for f in self.fields if f['chain'].endswith('.'+side)and(f['h'][row]+f['v'][row])>0]
                    if not fields:continue
                    d[row,study.ids['Hand.'+side]]=0
                    for f in fields:d[row,[f['last'],f['helper']]]=0
                    for f in fields:
                        mass=f['h'][row]+f['v'][row]
                        fraction=float(f['v'][row]/mass)
                        if fraction==0:
                            d[row,f['hand']]+=mass;continue
                        if fraction==1:
                            d[row,f['last']]+=mass;continue
                        key=(f['chain'],format(fraction,'.15g'))
                        if key not in cache:
                            digit,side=f['chain'].split('.')
                            name=f'{digit}MCPExact{len(cache):02d}.{side}'
                            j=len(self.names);self.names.append(name);cache[key]=j
                            d=np.pad(d,((0,0),(0,1)))
                            last_name=digit+'1.'+side;pivot=study.rest[last_name]
                            self.added.append({'name':name,'parent':last_name,'rest_translation':pivot.tolist(),
                                               'rest_rotation':[0,0,0,1],'rest_scale':[1,1,1]})
                            self.transforms.append({'target':name,'first':'Hand.'+side,'last':last_name,
                                                    'anchor':last_name,'fraction':fraction})
                            ibm=np.eye(4);ibm[:3,3]=-pivot;self.ibm.append(ibm)
                            self.ownership.append({'helper':j,'hand':f['hand'],'last':f['last'],'fraction':fraction})
                            resolved.append({'name':name,'fraction':fraction,'source_rows':[]})
                        helper=cache[key];d[row,helper]+=mass
                        next(x for x in resolved if x['name']==self.names[helper])['source_rows'].append(int(row))
        self.dense = d; self.ibm = np.asarray(self.ibm)
        self.changed = np.any(d != np.pad(study.dense, ((0,0),(0,len(self.names)-len(study.names)))), axis=1)
        self.count = (d > 0).sum(1)
        self.metrics = {'maximum_positive_influences': int(self.count.max()),
                        'rows_over_four': int((self.count > 4).sum()),
                        'changed_rows': int(self.changed.sum()),
                        'overflow_rows_before_exact_resolution':len(overflow_before),
                        'exact_spherical_fraction_helpers':resolved,
                        'no_source_geometry_or_existing_joint_motion_changes': True,
                        'fields': [{'chain': x['chain'], 'changed_rows': int(x['changed'].sum())} for x in self.fields]}
        assert not self.changed[~study.mask].any()
        self.ji = self.ww = None
        if self.count.max() <= 4:
            self.ji = np.argsort(d, axis=1)[:,-4:][:,::-1].astype(np.uint16)
            self.ww = np.take_along_axis(d, self.ji, axis=1).astype(np.float32)
            self.ji[~self.changed] = study.ji[~self.changed]
            self.ww[~self.changed] = study.ww[~self.changed]
            actual = dense_weights(self.ji, self.ww, len(self.names))
            latent = actual[:,:len(study.names)].copy()
            for field in self.ownership:
                latent[:,field['hand']] += (1-field['fraction'])*actual[:,field['helper']]
                latent[:,field['last']] += field['fraction']*actual[:,field['helper']]
            self.metrics['maximum_latent_original_column_rounding_error'] = float(np.abs(latent-study.dense).max())
            self.metrics['maximum_row_sum_error'] = float(np.abs(actual.sum(1)-1).max())
            self.metrics['discarded_positive_mass'] = 0.
            assert self.metrics['maximum_latent_original_column_rounding_error'] < 1e-7

    def pose(self, world, mode):
        s = self.study; mats = s.matrices(world)
        if mode == 'baseline': return skin(s.model, s.ji, s.ww, mats)
        if mode == 'half_angle':
            assert self.ji is not None
            mm = s.matrices(world, self.names, self.transforms, self.ibm)
            return skin(s.model, self.ji, self.ww, mm)
        p, _ = skin(s.model, s.ji, s.ww, mats)
        blend = np.einsum('vk,vkij->vij', s.ww, mats[s.ji])
        n = np.einsum('vij,vj->vi', blend[:,:3,:3], s.model.norm)
        for field in self.fields:
            h,v = field['h'],field['v']; mass=h+v
            rows=np.flatnonzero((h>0)&(v>0)); f=v[rows]/mass[rows]
            first,last=field['hand'],field['last']; center=field['pivot']
            a,b=[Rotation.from_matrix(mats[x,:3,:3])for x in [first,last]]
            rr=a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*f[:,None])
            ca=mats[first,:3,:3]@center+mats[first,:3,3]
            cb=mats[last,:3,:3]@center+mats[last,:3,3]
            pp=s.model.pos[rows].astype(float);nn=s.model.norm[rows].astype(float)
            p[rows]+=mass[rows,None]*((1-f[:,None])*ca+f[:,None]*cb+rr.apply(pp-center))
            n[rows]+=mass[rows,None]*rr.apply(nn)
            for i,w in [(first,h),(last,v)]:
                p[rows]-=w[rows,None]*(pp@mats[i,:3,:3].T+mats[i,:3,3])
                n[rows]-=w[rows,None]*(nn@mats[i,:3,:3].T)
        n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-20)
        return p,n


def classify(study, events, pos):
    result=[]
    for event in events:
        item=study.context.event(event,pos)
        a,b=pos[study.model.faces[[event['face_a'],event['face_b']]]].astype(float)
        finite={'a_to_b':finite_face_normal_witness(a,b),'b_to_a':finite_face_normal_witness(b,a)}
        item['finite_projection_context']=finite
        excursions=[max(0.,min(-x['minimum']['signed_normal_distance_m'],x['maximum']['signed_normal_distance_m']))
                    for x in finite.values()if x.get('finite_projection_overlap')]
        item['maximum_finite_minority_side_excursion_m']=max(excursions,default=0.)
        result.append(item)
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    parser.add_argument('--chains',nargs='+',default=[d+'.'+s for s in ['L','R']for d in ['Index','Middle','Ring','Little']])
    parser.add_argument('--resolve-overflow',action='store_true')
    args=parser.parse_args();out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out)
    study=HandSkin(args.input.resolve());control=McpControl(study,args.chains,args.resolve_overflow)
    write(out/'construction.json',control.metrics)
    print(json.dumps(control.metrics),flush=True)
    if control.ji is not None:
        np.savez_compressed(out/'diagnostic_weights.npz',joints=control.ji,weights=control.ww,
                            joint_names=np.array(control.names),accessor_row_mask=study.mask,
                            selected_rows=np.flatnonzero(study.mask),selected_joints=control.ji[study.mask],
                            selected_weights=control.ww[study.mask],selected_positions=study.model.pos[study.mask])
        write(out/'diagnostic_helpers.json',{'added_joints':control.added,'transforms':control.transforms,
                                           'helper_ownership':[{**x,'helper_name':control.names[x['helper']],
                                                                'hand_name':control.names[x['hand']],
                                                                'digit_name':control.names[x['last']]}for x in control.ownership],
                                           'latent_ownership_rule':'Each MCP helper contributes (1-fraction) of its weight to Hand and fraction to its named digit. Standard helpers use.5; twelve formerly-overflow rows use exact source-fixed spherical fractions. No influence truncation. This provisional diagnostic needs compatible Ring total proof before integration.'})
    cases=[]
    for clip,t in [('FingerProbe',.5),('FingerProbe',1.1),('FingerProbe',4.1),('FingerProbe',4.7)]:
        cases.append((f'{clip}-{t:.6f}',study.trial.mixer.matrices(*study.trial.mixer.sample_local(clip,t))[1]))
    with np.load(FIST)as z:cases.append(('functional_thumb_over_fist',z['global_matrices'].copy()))
    records=[]
    for label,world in cases:
        folder=out/label;folder.mkdir(exist_ok=True)
        modes=['baseline','pure_spherical']+(['half_angle']if control.ji is not None else [])
        for mode in modes:
            p,n=control.pose(world,mode)
            if mode=='half_angle':study.model.joints,study.model.weights=control.ji.astype(np.int64),control.ww;study.context.joint_names=control.names
            else:study.model.joints,study.model.weights=study.ji.astype(np.int64),study.ww;study.context.joint_names=study.names
            events,stats=C.scan(p,study.model.faces,study.trial.affected);es=list(events.values())
            context=classify(study,es,p)
            row={'case':label,'mode':mode,'events':es,'statistics':stats,'physical_context':context,
                 'maximum_finite_minority_side_excursion_m':max([x['maximum_finite_minority_side_excursion_m']for x in context],default=0.),
                 'hand_edge_strain':study.trial.strain(p)}
            write(folder/(mode+'-report.json'),row)
            np.savez_compressed(folder/(mode+'.npz'),positions=p,normals=n)
            records.append({k:v for k,v in row.items()if k not in ['events','physical_context']})
            records[-1]['event_count']=len(es)
            print(json.dumps({'case':label,'mode':mode,'events':len(es),'maximum_finite_minority_side_excursion_m':row['maximum_finite_minority_side_excursion_m']}),flush=True)
    write(out/'report.json',{'status':'MCP_CAUSAL_CONTROLS_NOT_APPROVED_OR_INTEGRATABLE',
                           'input_weights_sha256':sha(study.weight_path),'input_contract_sha256':sha(study.contract_path),
                           'code_sha256':sha(__file__),'construction':control.metrics,'cases':records})


if __name__=='__main__':main()
