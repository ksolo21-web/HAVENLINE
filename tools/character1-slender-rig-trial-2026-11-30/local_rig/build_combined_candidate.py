#!/usr/bin/env python3
"""Assemble an explicit, hash-bound combined trial without mutating its inputs.

Default output is a new offline-rig payload, not a GLB. Export is a separate
explicit option, permitted only after the manifest marks all inputs frozen.
No Meshy auto-rig job, motion quality approval, or game integration is implied.
"""
from __future__ import annotations

from pathlib import Path
import argparse
import copy
import hashlib
import json
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT/'pipeline_tools'), str(ROOT/'pipeline_tools/deps')]
from render_glb import GLB
from offline_rig_export import export_rig, matrix_to_trs

SOURCE_SHA = 'fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929'
MESHY_SHA = 'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634'
BASE_RIG_SHA = '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'

def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def array_sha(v): return hashlib.sha256(np.ascontiguousarray(v).tobytes()).hexdigest()
def write(p,v): Path(p).write_text(json.dumps(v,indent=2,allow_nan=False)+'\n')
def load_json(p): return json.loads(Path(p).read_text())
def fail(message): raise ValueError(message)

class Inputs:
    def __init__(self): self.frozen = {}
    def path(self, descriptor):
        if not isinstance(descriptor,dict) or not descriptor.get('path') or not descriptor.get('sha256'):
            fail('Every external input needs an explicit path and SHA256')
        p=Path(descriptor['path']);p=p if p.is_absolute() else ROOT/p;p=p.resolve()
        if not p.is_file() or sha(p)!=descriptor['sha256']:fail(f'Input absent or hash mismatch: {p}')
        self.frozen[str(p)]=descriptor['sha256'];return p
    def unchanged(self):
        if not all(Path(p).is_file() and sha(p)==h for p,h in self.frozen.items()):
            fail('A frozen input changed while assembling the payload')

def dense(joints, weights, count):
    out=np.zeros((len(joints),count),np.float64)
    np.add.at(out,(np.arange(len(joints))[:,None],joints),weights)
    return out

def validate_skin(joints,weights,count,rows):
    if joints.shape!=(rows,4) or weights.shape!=(rows,4):fail('Skin must have exactly four slots in source accessor order')
    if not np.issubdtype(joints.dtype,np.integer) or joints.min()<0 or joints.max()>=count:fail('Bad joint index')
    if not np.isfinite(weights).all() or (weights<0).any() or np.max(np.abs(weights.astype(float).sum(1)-1))>2e-6:
        fail('Weights must already be finite, nonnegative and normalized; no silent normalization')
    for row in np.flatnonzero((weights>0).sum(1)>1):
        live=joints[row,weights[row]>0]
        if len(live)!=len(set(live.tolist())):fail(f'Duplicate live joint slots at source row {row}')

def hierarchy(joints):
    names=[j['name'] for j in joints]
    if len(names)!=len(set(names)):fail('Joint names must be unique')
    ids={n:i for i,n in enumerate(names)};parents=[]
    for j in joints:
        p=j.get('parent');parents.append(-1 if p is None else ids[p] if isinstance(p,str) else int(p))
    if any(p < -1 or p>=len(joints) for p in parents):fail('Invalid parent')
    order=[];seen=set();active=set()
    def visit(i):
        if i in active:fail('Cyclic joint hierarchy')
        if i in seen:return
        active.add(i)
        if parents[i]>=0:visit(parents[i])
        active.remove(i);seen.add(i);order.append(i)
    for i in range(len(joints)):visit(i)
    world=np.tile(np.eye(4),(len(joints),1,1))
    for i,j in enumerate(joints):
        scale=np.array(j.get('rest_scale',[1,1,1]),float)
        if not np.array_equal(scale,[1,1,1]):fail('This rigid helper builder requires unit rest scales')
        world[i,:3,:3]=R.from_quat(j.get('rest_rotation',[0,0,0,1])).as_matrix()
        world[i,:3,3]=j['rest_translation']
    local=np.array([world[i] if parents[i]<0 else np.linalg.solve(world[parents[i]],world[i]) for i in range(len(joints))])
    rest_t=np.array([matrix_to_trs(m)[0] for m in local]);rest_q=np.array([matrix_to_trs(m)[1] for m in local])
    return names,np.array(parents),world,rest_q,rest_t,order

def global_matrices(q,t,parents,order):
    q=np.asarray(q,float);t=np.asarray(t,float)
    if q.ndim==2:q=q[None];t=t[None]
    frames,count=q.shape[:2];local=np.tile(np.eye(4),(frames,count,1,1))
    local[:,:,:3,:3]=R.from_quat(q.reshape(-1,4)).as_matrix().reshape(frames,count,3,3)
    local[:,:,:3,3]=t;out=local.copy()
    for i in order:
        if parents[i]>=0:out[:,i]=out[:,parents[i]]@local[:,i]
    return out

def hemisphere_continuous(q):
    q=q.copy()
    for f in range(1,len(q)):
        if q[f-1]@q[f]<0:q[f]*=-1
    return q

def interpolate_midpoint(q,t):
    a=q[:-1].astype(float);b=q[1:].astype(float);dot=np.sum(a*b,axis=-1)
    b=np.where((dot<0)[...,None],-b,b)
    middle=a+b;middle/=np.linalg.norm(middle,axis=-1,keepdims=True)
    return middle,.5*(t[:-1].astype(float)+t[1:].astype(float))

def apply_helpers(clip,recipes,joints,parents,rest_q,rest_t,order):
    """Bake named world fractional rotations at existing clip sample times."""
    names=[j['name'] for j in joints];ids={n:i for i,n in enumerate(names)}
    count=len(names);n=len(clip['times'])
    q=np.tile(rest_q,(n,1,1));t=np.tile(rest_t,(n,1,1))
    for (i,path),v in clip['channels'].items():
        if path=='rotation':q[:,i]=v
        elif path=='translation':t[:,i]=v
        elif path=='scale' and not np.all(v==1):fail('Animated scale is unsupported by rigid helpers')
    original_q=q.copy();original_t=t.copy();target_ids=[]
    report=[]
    for rule in recipes:
        required=['target','first','last','anchor','fraction']
        if not all(k in rule for k in required):fail('Incomplete named helper rule')
        for key in required[:-1]:
            if rule[key] not in ids:fail(f'Unknown helper joint {rule[key]}')
        target,first,last,anchor=[ids[rule[k]] for k in required[:-1]]
        fraction=float(rule['fraction'])
        if not 0<=fraction<=1 or target in target_ids:fail('Bad/duplicate helper target')
        if target in parents:fail('Helper targets must be leaf joints to preserve every driver descendant')
        if target in [first,last,anchor]:fail('A helper must not drive itself')
        target_ids.append(target)
        g=global_matrices(q,t,parents,order)
        a=g[:,first,:3,:3];b=g[:,last,:3,:3]
        delta=R.from_matrix(np.swapaxes(a,1,2)@b).as_rotvec()
        desired_rotation=a@R.from_rotvec(delta*fraction).as_matrix()
        desired_position=g[:,anchor,:3,3]
        parent=parents[target]
        pr=np.tile(np.eye(3),(n,1,1)) if parent<0 else g[:,parent,:3,:3]
        pp=np.zeros((n,3)) if parent<0 else g[:,parent,:3,3]
        local_rotation=np.swapaxes(pr,1,2)@desired_rotation
        local_position=np.einsum('fij,fj->fi',np.swapaxes(pr,1,2),desired_position-pp)
        q[:,target]=hemisphere_continuous(R.from_matrix(local_rotation).as_quat()).astype(np.float32)
        t[:,target]=local_position.astype(np.float32)
        clip['channels'][(target,'rotation')]=q[:,target].astype(np.float32)
        clip['channels'][(target,'translation')]=t[:,target].astype(np.float32)
        actual=global_matrices(q,t,parents,order)[:,target]
        err=R.from_matrix(np.swapaxes(desired_rotation,1,2)@actual[:,:3,:3]).magnitude()
        report.append({**rule,'maximum_key_rotation_residual_rad':float(err.max()),
            'maximum_key_origin_residual_m':float(np.linalg.norm(actual[:,:3,3]-desired_position,axis=1).max())})
    untouched=np.setdiff1d(np.arange(count),target_ids)
    if not np.array_equal(q[:,untouched],original_q[:,untouched]) or not np.array_equal(t[:,untouched],original_t[:,untouched]):
        fail('A helper changed a driver or unrelated local track')
    # These are baked sampled helpers. Explicitly measure interpolation error
    # at every key midpoint instead of claiming continuous procedural equality.
    mq,mt=interpolate_midpoint(q,t);mg=global_matrices(mq,mt,parents,order)
    for entry in report:
        target,first,last,anchor=[ids[entry[k]] for k in ['target','first','last','anchor']]
        a=mg[:,first,:3,:3];b=mg[:,last,:3,:3]
        expected=a@R.from_rotvec(R.from_matrix(np.swapaxes(a,1,2)@b).as_rotvec()*entry['fraction']).as_matrix()
        entry['maximum_midkey_rotation_formula_residual_rad']=float(R.from_matrix(np.swapaxes(expected,1,2)@mg[:,target,:3,:3]).magnitude().max())
        entry['maximum_midkey_origin_formula_residual_m']=float(np.linalg.norm(mg[:,target,:3,3]-mg[:,anchor,:3,3],axis=1).max())
    return report

def skin_file(path,names,source_names,rows):
    z=np.load(path,allow_pickle=False)
    input_names=list(map(str,z['joint_names'])) if 'joint_names' in z else source_names
    if len(input_names)!=len(set(input_names)) or not set(input_names)<=set(names):fail('Unknown/duplicate overlay joint names')
    j=z['joints'];w=z['weights'];validate_skin(j,w,len(input_names),rows)
    remap=np.array([names.index(n) for n in input_names],np.uint16)
    return remap[j],w.copy(),z

def explicit_mask(spec,z,inputs,rows):
    if 'mask_file' in spec:
        m=np.load(inputs.path(spec['mask_file']),allow_pickle=False)[spec.get('mask_key','mask')]
    elif 'mask_key' in spec:m=z[spec['mask_key']]
    else:fail('Every overlay needs an explicit accessor-row boolean mask')
    if m.shape!=(rows,) or m.dtype!=bool:fail('Overlay mask is not a source accessor-row boolean vector')
    return m

def hand_domain(path,model):
    z=np.load(path,allow_pickle=False);inv=z['original_to_unique'];valid=inv>=0
    if inv.shape!=(len(model.pos),) or not np.array_equal(z['positions'][inv[valid]],model.pos[valid]):
        fail('Hand domain bind order does not match the exact source positions')
    mask=np.zeros(len(inv),bool);mask[valid]=z['hand_domain_mask'][inv[valid]]
    return mask

def apply_ring_partition(j,w,names,positions,allowed,landmarks):
    """Apply only the proved Right Ring formula to its THEN-CURRENT total."""
    cols=[names.index('Ring'+str(k)+'.R') for k in [1,2,3]]
    old=dense(j,w,len(names));new=old.copy();chain=landmarks['hands']['R']['digits']['ring']['joints']
    pip=-float(chain['PIP']['position'][0]);dip=-float(chain['DIP']['position'][0]);xx=-positions[:,0].astype(float)
    wp=min(.040,2*(pip-.75775));wd=.024
    if wp<=0:fail('Invalid core-constrained Right Ring PIP width')
    a=np.clip((xx-pip+wp/2)/wp,0,1);b=np.clip((xx-dip+wd/2)/wd,0,1)
    if np.min(a-b)<-1e-12:fail('Overlapping cumulative Ring ramps produced negative fractions')
    total=old[:,cols].sum(1);new[:,cols]=total[:,None]*np.stack([1-a,a-b,b],axis=1)
    changed=np.any(new!=old,axis=1)
    if np.any(changed&~allowed):fail('Right Ring weights escaped the verified hand domain')
    if np.any((new>0).sum(1)>4):fail('Right Ring redistribution needs more than four influences; no truncation permitted')
    outj=j.copy();outw=w.copy();top=np.argsort(new,axis=1)[:,-4:][:,::-1]
    outj[changed]=top[changed];outw[changed]=np.take_along_axis(new,top,axis=1)[changed].astype(np.float32)
    actual=dense(outj,outw,len(names));other=np.setdiff1d(np.arange(len(names)),cols)
    if not np.array_equal(actual[:,other],old[:,other]):fail('Right Ring formula altered a foreign joint column')
    return outj,outw,{'changed_rows':int(changed.sum()),'pip_width_m':wp,'dip_width_m':wd,
        'maximum_current_ring_total_rounding_residual':float(np.max(np.abs(actual[:,cols].sum(1)-total))),
        'all_foreign_joint_columns_exact':True,'old_whole_hand_skin_not_copied':True}

def ring_helper_scope(recipes,names):
    """Find actual named Ring-derived drivers; do not infer from helper names."""
    base={'Ring1.R','Ring2.R','Ring3.R'};related=set(base);pure=set(base)
    for _ in range(len(recipes)+1):
        before=(len(related),len(pure))
        for rule in recipes:
            first,last,target=[rule.get(k) for k in ['first','last','target']]
            if target not in names:fail('Unknown target while identifying Ring helper scope')
            if first in related or last in related:related.add(target)
            if first in pure and last in pure:pure.add(target)
        if before==(len(related),len(pure)):break
    return related-base,pure-base

def ring_helper_coefficients(recipes,names):
    """Latent Ring share derived from the actual fractional driver graph.

    A Hand/Ring MCP helper contains only its declared fraction of latent Ring
    support. A Ring/Ring PIP helper contains all Ring support. Names alone do
    not establish these coefficients, and cyclic driver graphs are rejected.
    """
    rules={r['target']:r for r in recipes}
    if len(rules)!=len(recipes):fail('Duplicate helper targets in Ring coefficient graph')
    base={'Ring1.R','Ring2.R','Ring3.R'};memo={};active=set()
    def coefficient(name):
        if name in memo:return memo[name]
        if name not in names:fail('Unknown driver in Ring coefficient graph: '+str(name))
        if name in active:fail('Cyclic helper drivers in Ring coefficient graph')
        if name in base:value=1.
        elif name not in rules:value=0.
        else:
            active.add(name);rule=rules[name];f=float(rule['fraction'])
            if not np.isfinite(f) or not 0<=f<=1:fail('Invalid helper fraction for Ring bookkeeping')
            value=(1-f)*coefficient(rule['first'])+f*coefficient(rule['last'])
            active.remove(name)
        memo[name]=value;return value
    return {n:coefficient(n) for n in names}

def ring_policy(config,j,w,names,positions,allowed,hand_spec,recipes,inputs):
    """Enforce exactly one explicit longitudinal-profile integration policy.

    A helper receiving Ring mass makes a later Ring1/2/3-only repartition
    invalid. A preapplied overlay is validated and retained byte-for-byte.
    The explicit disabled mode makes no accepted-profile verification claim.
    """
    if 'right_ring_partition' not in config:
        fail('Specify an explicit right_ring_partition policy; omission is not a disable')
    selection=config['right_ring_partition'];contract=(hand_spec or {}).get('_loaded_contract',{})
    profile=contract.get('right_ring_profile');legacy=contract.get('right_ring_partition',{})
    has_claim=bool(profile) or bool(legacy.get('already_applied'))
    derived,pure=ring_helper_scope(recipes,names)
    actual=dense(j,w,len(names))
    live=[n for n in sorted(derived) if np.any(actual[:,names.index(n)]>0)]
    if selection is None:
        mode='disabled';reason='Explicit JSON null in right_ring_partition; no profile verification or repartition requested.'
    elif isinstance(selection,dict):
        # Preserve old pre-helper manifests, but their implicit apply operation
        # is still rejected if the overlay has already applied the profile.
        mode=selection.get('mode','apply_040_024')
        reason=selection.get('reason','')
    else:fail('right_ring_partition must be an explicit policy object or null')
    report={'mode':mode,'live_ring_derived_helpers':live,'overlay_claims_preapplied_profile':has_claim,
            'hand_helper_contract_sha256':(hand_spec or {}).get('helper_contract',{}).get('sha256')}
    if mode=='disabled':
        if not isinstance(reason,str) or not reason.strip():fail('Explicit disabled Ring policy needs a reason')
        report.update(status='EXPLICITLY_DISABLED_NO_PROFILE_VERIFICATION',reason=reason,
            packed_joints_and_weights_unchanged=True,changed_rows=0,profile_reapplied=False)
        return j,w,report
    if mode=='apply_040_024':
        if has_claim:fail('Right Ring double application prohibited: hand overlay declares the profile already applied')
        if live:fail('Cannot apply Ring1/2/3-only profile after live Ring-derived helper mass exists: '+', '.join(live))
        if not selection.get('landmarks'):fail('Ring profile application requires hash-bound landmarks')
        landmarks=load_json(inputs.path(selection['landmarks']))
        outj,outw,details=apply_ring_partition(j,w,names,positions,allowed,landmarks)
        report.update(details);report.update(status='APPLIED_ONCE_BEFORE_ANY_RING_HELPER_MASS',profile_reapplied=False)
        return outj,outw,report
    if mode!='already_applied_by_hand_overlay':fail('Unknown explicit Right Ring integration mode')
    if not hand_spec or not profile:fail('Already-applied mode requires the hand helper contract right_ring_profile block')
    if profile.get('status')!='APPLIED_BEFORE_HELPER_REDISTRIBUTION':fail('Right Ring profile was not declared applied before helper redistribution')
    expected_chain=['Ring1.R','Ring2.R','Ring3.R']
    if profile.get('chain_joints')!=expected_chain:fail('Right Ring contract identifies the wrong chain')
    expected_profile={'kind':'linear_cumulative_1_minus_pip_pip_minus_dip_dip',
        'pip_width_m':.040,'dip_width_m':.024,'distal_core_start_m':.75775,'axis':'outward_source_x'}
    if profile.get('profile')!=expected_profile:fail('Preapplied Right Ring contract differs from the accepted source-specific40/24 profile')
    if not selection.get('landmarks'):fail('Preapplied Ring validation requires the exact landmark input')
    landmarks_path=inputs.path(selection['landmarks'])
    if profile.get('landmarks_sha256')!=sha(landmarks_path):fail('Preapplied Ring profile landmark fingerprint mismatch')
    # Check the source stations too: the profile must retain the proved core
    # bound, even though no current packed weight is repartitioned here.
    landmarks=load_json(landmarks_path);chain=landmarks['hands']['R']['digits']['ring']['joints']
    pip=-float(chain['PIP']['position'][0]);dip=-float(chain['DIP']['position'][0]);width=min(.040,2*(pip-.75775))
    if width<=0 or dip<=pip:fail('Invalid source Ring station ordering')
    group=profile.get('chain_mass_joint_names')
    if not isinstance(group,list) or len(group)!=len(set(group)) or not set(expected_chain)<=set(group):
        fail('Preapplied Ring contract needs unique chain mass joint names including all3 original joints')
    derived_coefficients=ring_helper_coefficients(recipes,names)
    stated_coefficients=profile.get('chain_mass_joint_coefficients')
    if stated_coefficients is None:
        if not set(group)<=set(expected_chain)|pure:fail('Mixed Ring helpers need explicit latent mass coefficients')
        coefficients={n:1. for n in group}
    else:
        if not isinstance(stated_coefficients,dict) or set(stated_coefficients)!=set(group):
            fail('Ring coefficient keys must match the complete declared mass group')
        coefficients={n:float(v) for n,v in stated_coefficients.items()}
        for name,value in coefficients.items():
            if name not in names or not np.isfinite(value) or not 0<value<=1:
                fail('Invalid latent Ring coefficient')
            if abs(value-derived_coefficients[name])>1e-12:
                fail('Ring coefficient disagrees with actual fractional helper drivers: '+name)
    if not set(live)<=set(group):fail('Live Ring-derived helper omitted from the preserved chain-mass contract')
    proof=profile.get('chain_total_proof',{});rows=len(positions)
    if proof.get('rows')!=rows:fail('Right Ring proof row count differs from source accessor order')
    archive=np.load(inputs.path(hand_spec['weights']),allow_pickle=False);arrays={}
    for role in ['before_partition','after_partition','after_helpers']:
        key=proof.get(role+'_key')
        if not key or key not in archive:fail('Missing source-aligned Right Ring proof array: '+role)
        values=archive[key]
        if values.shape!=(rows,) or values.dtype!=np.float64 or not np.isfinite(values).all() or np.any(values<0):
            fail('Ring proof must be finite nonnegative float64 packed-weight sums in source row order')
        if proof.get('array_sha256',{}).get(key)!=array_sha(values):fail('Right Ring proof-array fingerprint mismatch: '+key)
        arrays[role]=values
    total=sum(actual[:,names.index(n)]*coefficients[n] for n in group)
    same_packed_error=float(np.max(np.abs(total-arrays['after_helpers'])))
    if same_packed_error>1e-12:fail('Recorded after-helper Ring total does not match actual overlaid packed weights')
    partition_error=float(np.max(np.abs(arrays['after_partition']-arrays['before_partition'])))
    helper_reference=arrays['after_partition'];activation_report={}
    scale_key=proof.get('post_partition_scale_key')
    activation_key=proof.get('after_activation_key')
    if bool(scale_key)!=bool(activation_key):fail('Ring activation proof needs both scale and actual pre-helper total')
    if scale_key:
        for key in [scale_key,activation_key]:
            if key not in archive:fail('Missing Ring activation proof array: '+key)
            values=archive[key]
            if values.shape!=(rows,) or values.dtype!=np.float64 or not np.isfinite(values).all() or np.any(values<0):
                fail('Invalid source-row Ring activation proof array: '+key)
            if proof.get('array_sha256',{}).get(key)!=array_sha(values):fail('Ring activation proof hash mismatch: '+key)
        scale=archive[scale_key];activated=archive[activation_key]
        if np.any(scale>1):fail('Declared proximal activation scale must be in[0,1]')
        activation=profile.get('post_partition_activation')
        if not isinstance(activation,dict) or not activation.get('weights'):
            fail('Ring activation proof requires its exact pre-MCP weight input')
        activation_path=inputs.path(activation['weights'])
        activation_archive=np.load(activation_path,allow_pickle=False)
        source_scale_key=activation.get('scale_array_key')
        if source_scale_key not in activation_archive or not np.array_equal(activation_archive[source_scale_key],scale):
            fail('Ring scale differs from the actual proximal activation input')
        activation_names=list(map(str,activation_archive['joint_names']))
        activation_dense=dense(activation_archive['joints'],activation_archive['weights'],len(activation_names))
        actual_pre_helper=activation_dense[:,[activation_names.index(n) for n in expected_chain]].sum(1)
        if not np.array_equal(actual_pre_helper,activated):fail('Ring after-activation proof differs from actual pre-MCP packed sums')
        activation_error=float(np.max(np.abs(activated-arrays['after_partition']*scale)))
        if activation_error>2e-7:fail('Ring proximal activation did not preserve the declared scaled profile mass')
        if activation.get('source_hand_weights'):
            prior_path=inputs.path(activation['source_hand_weights'])
            prior_archive=np.load(prior_path,allow_pickle=False)
            prior_names=list(map(str,prior_archive['joint_names']))
            prior_dense=dense(prior_archive['joints'],prior_archive['weights'],len(prior_names))
            prior_columns=prior_dense[:,[prior_names.index(n) for n in expected_chain]]
            new_columns=activation_dense[:,[activation_names.index(n) for n in expected_chain]]
            column_error=float(np.max(np.abs(new_columns-prior_columns*scale[:,None])))
            if column_error>2e-7:fail('Post-profile activation altered Ring-internal proportions beyond float32 rounding')
            activation_report['maximum_scaled_ring_column_rounding_residual']=column_error
        helper_reference=activated
        activation_report.update(post_partition_scale_key=scale_key,after_activation_key=activation_key,
            pre_mcp_weights_sha256=sha(activation_path),maximum_post_partition_activation_rounding_residual=activation_error,
            maximum_final_vs_scaled_profile_rounding_residual=float(np.max(np.abs(arrays['after_helpers']-arrays['after_partition']*scale))))
    helper_error=float(np.max(np.abs(arrays['after_helpers']-helper_reference)))
    # Four float32 slots can introduce bounded rounding. This is not a license
    # to discard helper mass; actual packed sums above are checked separately.
    if max(partition_error,helper_error)>2e-7:fail('Preapplied Ring partition/helper redistribution changed the recorded per-row chain mass beyond float32 rounding')
    if np.any((total>0)&~allowed):fail('Right Ring mass escaped the verified hand domain')
    profile_hash=hashlib.sha256(json.dumps(profile,sort_keys=True,separators=(',',':'),allow_nan=False).encode()).hexdigest()
    report.update(status='PREAPPLIED_PROFILE_CONTRACT_AND_PACKED_MASS_VERIFIED',
        profile_contract_sha256=profile_hash,profile=profile['profile'],chain_mass_joint_names=group,
        chain_mass_joint_coefficients=coefficients,post_partition_activation=activation_report,
        proof_array_sha256=proof['array_sha256'],before_partition_weights_sha256=proof.get('before_partition_weights_sha256'),
        maximum_partition_rounding_residual=partition_error,maximum_helper_rounding_residual=helper_error,
        maximum_actual_after_helper_total_proof_residual=same_packed_error,
        packed_joints_and_weights_unchanged=True,changed_rows=0,profile_reapplied=False,
        effective_pip_width_m=width,dip_width_m=.024,
        limit='Checks the declared profile provenance, order and actual per-row Ring+helper mass. It does not approve the helper deformation or rerun a post-helper longitudinal partition.')
    return j,w,report

def old_clips(model,wanted,base_names):
    node_ids={node:i for i,node in enumerate(model.skin['joints'])};result=[]
    for animation in model.j['animations']:
        if animation['name'] not in wanted:continue
        channels={};times=None
        for ch in animation['channels']:
            sampler=animation['samplers'][ch['sampler']]
            if sampler.get('interpolation','LINEAR')!='LINEAR':fail('Existing clip has unsupported interpolation')
            tt=model.acc(sampler['input']).reshape(-1)
            if times is None:times=tt.copy()
            elif not np.array_equal(times,tt):fail('Existing samplers do not share exact times')
            if ch['target']['node'] not in node_ids:fail('Existing clip animates a non-joint node')
            key=(node_ids[ch['target']['node']],ch['target']['path'])
            if key in channels:fail('Duplicate old animation channel')
            channels[key]=model.acc(sampler['output']).copy()
        result.append({'name':animation['name'],'times':times,'channels':channels,'origin':'existing_frozen_glb'})
    if {c['name'] for c in result}!=set(wanted):fail('Requested old clip is absent')
    return result

def key_clips(path,definitions,names,base_names):
    z=np.load(path,allow_pickle=False);result=[]
    archive_names=list(map(str,z['joint_names'])) if 'joint_names' in z else base_names
    if not set(archive_names)<=set(names) or len(archive_names)!=len(set(archive_names)):fail('Bad full-key joint names')
    for definition in definitions:
        name=definition['name'];prefix=definition.get('prefix',name)
        times=z[prefix+'_times'].copy();q=z[prefix+'_rotations'];t=z[prefix+'_translations']
        if q.shape!=(len(times),len(archive_names),4) or t.shape!=(len(times),len(archive_names),3):fail('Full-key shape mismatch')
        channels={}
        for i,n in enumerate(archive_names):
            channels[(names.index(n),'rotation')]=q[:,i].copy();channels[(names.index(n),'translation')]=t[:,i].copy()
        result.append({'name':name,'times':times,'channels':channels,'origin':str(path)})
    return result

def assemble(manifest_path,out,export_path=None):
    manifest_path=Path(manifest_path).resolve();config=load_json(manifest_path);inputs=Inputs()
    inputs.frozen[str(manifest_path)]=sha(manifest_path)
    if export_path and config.get('final_inputs_frozen') is not True:fail('Root has not supplied/frozen the final arm and hand input set; payload-only assembly is available')
    out=Path(out).resolve()
    if out.exists() and any(out.iterdir()):raise FileExistsError(out)
    source=inputs.path(config['source']);base_path=inputs.path(config['base_rig'])
    if sha(source)!=SOURCE_SHA or sha(base_path)!=BASE_RIG_SHA:fail('This builder is bound to the selected repaired source and v05 skeleton')
    source_model=GLB(source);model=GLB(base_path)
    for attr in ['pos','norm','uv','faces']:
        if not np.array_equal(getattr(source_model,attr),getattr(model,attr)):fail(f'Source/v05 {attr} differs')
    source_fingerprint={'positions_sha256':array_sha(source_model.pos),'faces_sha256':array_sha(source_model.faces),
                        'vertex_count':len(source_model.pos),'triangle_count':len(source_model.faces)}
    payload=load_json(inputs.path(config['base_payload']));joints=copy.deepcopy(payload['joints']);base_names=[j['name'] for j in joints]
    actual_names=[model.j['nodes'][i]['name'] for i in model.skin['joints']]
    if base_names!=actual_names or len(base_names)!=78:fail('Base skeleton names/order differ from the frozen source rig')
    overlays=[]
    for role in ['arm','hand']:
        spec=config.get(role+'_overlay')
        if not spec:continue
        definitions=[]
        if spec.get('helper_contract'):
            contract=load_json(inputs.path(spec['helper_contract']));spec['_loaded_contract']=contract
            if contract.get('geometryBasisSha256')!=SOURCE_SHA or contract.get('allSourcePositionRowsSha256')!=source_fingerprint['positions_sha256']:
                fail(f'{role} helper contract has the wrong source geometry basis')
            if contract.get('weightsSha256')!=spec['weights']['sha256']:fail('Helper contract does not identify this exact weight overlay')
            definitions.extend(contract.get('added_joints',[]))
        for descriptor in spec.get('added_joint_files',[]):definitions.extend(load_json(inputs.path(descriptor)))
        for definition in definitions:
            if any(j['name']==definition['name'] for j in joints):fail('A helper definition overwrites an existing joint')
            if isinstance(definition.get('parent'),int) and definition['parent']>=len(base_names):
                fail('Appended-joint parents must use names; numeric parents are accepted only for frozen base joints')
            joints.append(copy.deepcopy(definition))
        overlays.append((role,spec))
    names,parents,world,rest_q,rest_t,order=hierarchy(joints)
    if np.max(np.abs(np.linalg.inv(world[:78])-model.ibm))>2e-7:fail('Base source bind pivots differ from frozen v05 inverse binds')
    for i,j in enumerate(joints):j['parent']=None if parents[i]<0 else int(parents[i])
    if joints[:78]!=payload['joints']:fail('A frozen base joint definition was modified')
    rows=len(model.pos);body_path=inputs.path(config['body_weights']);ji,ww,_=skin_file(body_path,names,base_names,rows)
    baseline_ji=ji.copy();baseline_ww=ww.copy();overlay_reports=[]
    allowed_hand=hand_domain(inputs.path(config['allowed_hand_domain']),model)
    arm_mask=np.zeros(rows,bool);hand_mask=np.zeros(rows,bool)
    for role,spec in overlays:
        path=inputs.path(spec['weights']);oj,ow,z=skin_file(path,names,base_names,rows);mask=explicit_mask(spec,z,inputs,rows)
        expected=spec.get('geometry_fingerprint',{})
        if expected!=source_fingerprint and not spec.get('_loaded_contract'):fail(f'{role} overlay needs the exact source geometry fingerprint')
        selected=np.flatnonzero(mask)
        if 'selected_rows' in z:
            if not np.array_equal(z['selected_rows'],selected) or not np.array_equal(z['selected_positions'],model.pos[selected]):
                fail('Selected overlay rows/positions do not match the source accessor order')
            if not np.array_equal(z['selected_joints'],z['joints'][selected]) or not np.array_equal(z['selected_weights'],z['weights'][selected]):
                fail('Selected overlay arrays disagree with its full audit arrays')
            contract=spec.get('_loaded_contract',{})
            if contract.get('selectedPositionRowsSha256') and contract['selectedPositionRowsSha256']!=array_sha(model.pos[selected]):
                fail('Selected source position fingerprint differs from helper contract')
        if role=='hand':
            if np.any(mask&~allowed_hand) or np.any(mask&arm_mask):fail('Hand overlay overwrites protected body/arm rows')
            hand_mask=mask
        else:
            if np.any(mask&allowed_hand):fail('Arm overlay writes hand-domain rows')
            arm_mask=mask
        before_j=ji.copy();before_w=ww.copy();ji[mask]=oj[mask];ww[mask]=ow[mask]
        if not np.array_equal(ji[~mask],before_j[~mask]) or not np.array_equal(ww[~mask],before_w[~mask]):fail('Overlay changed an undeclared row')
        overlay_reports.append({'role':role,'weights_sha256':sha(path),'declared_rows':int(mask.sum()),
            'changed_rows':int(np.count_nonzero(np.any(ji!=before_j,axis=1)|np.any(ww!=before_w,axis=1))),
            'outside_scope_packed_rows_exact':True,'outside_file_rows_ignored':True,
            'note':'The overlay file may contain an older full body. Only its explicit selected rows are copied by name.'})
    recipes=copy.deepcopy(config.get('helpers',[]))
    for _,spec in overlays:
        recipes.extend(copy.deepcopy(spec.get('_loaded_contract',{}).get('transforms',[])))
        if spec.get('helpers_file'):recipes.extend(load_json(inputs.path(spec['helpers_file'])))
        recipes.extend(copy.deepcopy(spec.get('helpers',[])))
    ji,ww,ring_report=ring_policy(config,ji,ww,names,model.pos,allowed_hand,config.get('hand_overlay'),recipes,inputs)
    untouched=~(arm_mask|allowed_hand)
    if not np.array_equal(ji[untouched],baseline_ji[untouched]) or not np.array_equal(ww[untouched],baseline_ww[untouched]):fail('A body row changed outside explicit arm/hand scopes')
    validate_skin(ji,ww,len(names),rows)
    required_knees={'KneeSupport.L','KneeSupport.R'}
    if not required_knees <= {r['target'] for r in recipes}:fail('Every combined clip must include both half-angle KneeSupport transforms')
    if config.get('arm_overlay') and not {'SleeveSupport.L','SleeveSupport.R'} <= {r['target'] for r in recipes}:fail('Arm overlay requires the declared SleeveSupport transform semantics')
    extra_names=set(names)-set(base_names)
    if not extra_names <= {r['target'] for r in recipes}:fail('Every appended helper needs a named transform recipe')
    for rule in recipes:
        if not all(rule.get(k) in names for k in ['target','first','last','anchor']):fail('Unknown name in helper recipe')
        target=names.index(rule['target']);anchor=names.index(rule['anchor'])
        if np.max(np.abs(world[target,:3,3]-world[anchor,:3,3]))>1e-10:fail('Helper rest pivot differs from its declared source anchor')
        for side in ['L','R']:
            if rule['target']=='KneeSupport.'+side:
                expected={'target':'KneeSupport.'+side,'first':'UpperLeg.'+side,'last':'LowerLeg.'+side,'anchor':'LowerLeg.'+side,'fraction':.5}
                if any(rule.get(k)!=v for k,v in expected.items()):fail('KneeSupport must use the required half-angle knee rule')
    clips=old_clips(model,config['preserve_clips'],base_names)
    for descriptor in config['key_archives']:
        additions=key_clips(inputs.path(descriptor),descriptor['clips'],names,base_names)
        for c in additions:
            if any(old['name']==c['name'] for old in clips):fail('Duplicate clip name; replacements must be explicit in preserve_clips')
            clips.append(c)
    mandatory={'Walk','WalkForward','Run','RunForward','FingerProbe','HandRanges','DeepKneeProbe'}
    if not mandatory <= {c['name'] for c in clips}:fail('A mandatory preserved or diagnostic clip is absent')
    arrays={};payload_clips=[];clip_reports=[];export_clips=[]
    for clip in clips:
        tt=clip['times']
        if tt.dtype!=np.float32 or tt.ndim!=1 or len(tt)<2 or tt[0]!=0 or not np.all(np.diff(tt)>0):fail('Clip times must already be ordered float32 seconds')
        before={key:v.copy() for key,v in clip['channels'].items()}
        helpers=apply_helpers(clip,recipes,joints,parents,rest_q,rest_t,order)
        targets={names.index(r['target']) for r in recipes}
        for key,v in before.items():
            if key[0] not in targets and not np.array_equal(v,clip['channels'][key]):fail('A non-helper animation channel changed')
        for key,v in clip['channels'].items():
            if not np.isfinite(v).all():fail('Nonfinite clip channel')
            if key[1]=='rotation' and np.max(np.abs(np.linalg.norm(v.astype(float),axis=1)-1))>1e-5:fail('Unnormalized clip quaternion')
        prefix=clip['name'];time_key=prefix+'_times';arrays[time_key]=tt.copy();channels=[];exp=[]
        for (joint,path),v in sorted(clip['channels'].items()):
            key=f'{prefix}_{path}_{joint}';arrays[key]=np.asarray(v,dtype=np.float32)
            channels.append({'joint':int(joint),'path':path,'values_file':key})
            exp.append({'joint':int(joint),'path':path,'values':arrays[key]})
        payload_clips.append({'name':prefix,'times_file':time_key,'interpolation':'LINEAR','channels':channels})
        export_clips.append({'name':prefix,'times':tt,'interpolation':'LINEAR','channels':exp})
        clip_reports.append({'name':prefix,'origin':clip['origin'],'samples':len(tt),'duration_s':float(tt[-1]),
            'times_sha256':array_sha(tt),'all_nonhelper_existing_channels_exact':True,
            'unchanged_input_channels':sum(key[0] not in targets for key in before),
            'original_input_channel_count':len(before),'output_channels':len(channels),'helpers':helpers})
    out.mkdir(parents=True,exist_ok=True)
    np.savez_compressed(out/'weights.npz',joints=ji.astype(np.uint16),weights=ww.astype(np.float32),joint_names=np.array(names))
    np.savez_compressed(out/'animations.npz',**arrays)
    provenance={'authoring':'Offline-authored custom humanoid fitted to selected Meshy A; no Meshy rig service job',
        'original_meshy_source_sha256':MESHY_SHA,'unchanged_repaired_source_sha256':SOURCE_SHA,
        'combined_manifest_sha256':sha(manifest_path),'quality_approval':'NOT_REVIEWED',
        'right_ring_policy':ring_report['mode'],
        'right_ring_profile_contract_sha256':ring_report.get('profile_contract_sha256'),
        'hand_helper_contract_sha256':ring_report.get('hand_helper_contract_sha256'),
        'candidate_purpose':config.get('candidate_purpose','UNAPPROVED_COMBINED_TRIAL'),
        'frozen_input_snapshot_is_not_quality_approval':True,
        'explicitly_unapproved_clips':config.get('explicitly_unapproved_clips',[]),
        'motion_choice':'Trial02 moderate jog with measured contact residual retained; optional sole-weight experiment excluded.'}
    result={'source_sha256':SOURCE_SHA,'original_meshy_source_sha256':MESHY_SHA,'joints':joints,
        'weights_npz':'weights.npz','animations_npz':'animations.npz','clips':payload_clips,'provenance':provenance}
    write(out/'rig.json',result)
    report={'status':'ASSEMBLED_PAYLOAD_REQUIRES_COMBINED_CANDIDATE_REVIEW','exported':False,
        'candidate_purpose':provenance['candidate_purpose'],
        'explicitly_unapproved_clips':provenance['explicitly_unapproved_clips'],
        'source_sha256':SOURCE_SHA,'original_meshy_source_sha256':MESHY_SHA,'source_geometry_fingerprint':source_fingerprint,
        'joint_count':len(names),'appended_joint_names':[n for n in names if n not in base_names],
        'first_78_joint_definitions_preserved':True,'overlays':overlay_reports,'right_ring':ring_report,
        'body_rows_outside_explicit_arm_and_verified_hand_domains_exact':True,
        'maximum_weight_sum_error':float(np.max(np.abs(ww.astype(float).sum(1)-1))),
        'builder_dropped_weight_mass':0,'clips':clip_reports,'input_sha256':inputs.frozen,
        'payload_sha256':{name:sha(out/name) for name in ['rig.json','weights.npz','animations.npz']},
        'limits':['Existing arm input may itself use a documented four-slot approximation; this assembler performs no additional truncation.',
                  'Helper curves are baked at each imported key, with every midkey formula residual reported. Full combined visual/collision/transition review remains mandatory.',
                  'No geometry, texture, material, active-game, source GLB, frozen payload or original clip is overwritten.']}
    inputs.unchanged()
    if export_path:
        path=Path(export_path).resolve()
        if str(path) in inputs.frozen or path.exists():fail('Export cannot overwrite any input or existing candidate')
        exported=export_rig(source,path,joint_names=names,parents=parents,joint_world_matrices=world,
            joint_indices=ji,weights=ww,clips=export_clips,expected_source_sha256=SOURCE_SHA,provenance=provenance)
        report['exported']=True;report['export_report']=exported
    inputs.unchanged();write(out/'merge-report.json',report)
    print(json.dumps({k:v for k,v in report.items() if k not in ['clips','input_sha256']},indent=2))

def template(path):
    def desc(p,**extra):return {'path':p,'sha256':sha(ROOT/p),**extra}
    config={'schema_version':1,'final_inputs_frozen':False,
        'source':desc('local_rig/hand_repair_candidate_v02.glb'),
        'base_rig':desc('local_rig/character1-slender-rig-v05.glb'),
        'base_payload':desc('local_rig/repaired_rig_v03_correctives/rig.json'),
        'body_weights':desc('evidence/rig_v05/continuous_hip_field_v02/weights.npz'),
        'allowed_hand_domain':desc('evidence/hand_weights/v02c/ownership.npz'),
        'preserve_clips':['Walk','WalkForward','FingerProbe','HandRanges'],
        'key_archives':[
            desc('evidence/rig_v05/moderate_run_fit/trial_02/motion-keys.npz',clips=[{'name':'Run'},{'name':'RunForward'}]),
            desc('evidence/rig_v05/moderate_run_fit/trial_01_continuous_hip/deep_knee_probe/motion-keys.npz',clips=[{'name':'DeepKneeProbe'}])],
        'arm_overlay':None,'hand_overlay':None,
        'right_ring_partition':{'mode':'apply_040_024','landmarks':desc('evidence/anatomy_fit/hand-landmarks-and-webs.json')},
        'helpers':[{'target':'KneeSupport.'+s,'first':'UpperLeg.'+s,'last':'LowerLeg.'+s,'anchor':'LowerLeg.'+s,'fraction':.5} for s in ['L','R']],
        'pending':'Root will supply exact frozen arm and hand overlay descriptors, definitions, row masks and helper recipes before export.'}
    path=Path(path)
    if path.exists():raise FileExistsError(path)
    path.parent.mkdir(parents=True,exist_ok=True);write(path,config);print(path)

def self_check():
    # Different helper definition order and parents exercise named resolution.
    joints=[{'name':'A','parent':None,'rest_translation':[0,0,0]},
            {'name':'B','parent':'A','rest_translation':[0,1,0]},
            {'name':'H','parent':'B','rest_translation':[0,1,0]}]
    names,parents,world,rq,rt,order=hierarchy(joints)
    q=np.tile([0.,0,0,1.],(3,3,1));q[:,1]=R.from_rotvec([[0,0,0],[0,0,.7],[0,0,1.2]]).as_quat()
    t=np.tile(rt,(3,1,1));clip={'times':np.array([0,.5,1],np.float32),'channels':{(i,'rotation'):q[:,i].astype(np.float32) for i in range(3)}}
    rule={'target':'H','first':'A','last':'B','anchor':'B','fraction':.25}
    report=apply_helpers(clip,[rule],joints,parents,rq,rt,order)
    assert report[0]['maximum_key_rotation_residual_rad']<1e-7 and report[0]['maximum_key_origin_residual_m']<1e-10
    assert np.array_equal(clip['channels'][(1,'rotation')],q[:,1].astype(np.float32))
    try:hierarchy([{'name':'A','parent':'B','rest_translation':[0,0,0]},{'name':'B','parent':'A','rest_translation':[0,0,0]}])
    except ValueError:pass
    else:raise AssertionError('Cyclic hierarchy not rejected')
    print(json.dumps({'named_helper_world_to_local_check':True,'unchanged_driver_check':True,'cyclic_parent_rejection':True,'helper_measurement':report},indent=2))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest='stage',required=True)
    a=sub.add_parser('template');a.add_argument('path')
    a=sub.add_parser('assemble');a.add_argument('manifest');a.add_argument('--out',required=True);a.add_argument('--export-glb')
    sub.add_parser('self-check');args=p.parse_args()
    if args.stage=='template':template(args.path)
    elif args.stage=='self-check':self_check()
    else:assemble(args.manifest,args.out,args.export_glb)
