#!/usr/bin/env python3
"""Topology-owned digit regions and continuous proximal hand blend fields.

Read-only geometry analysis. This helper does not edit rig weights or animations.
Its welded ordering matches build_skeleton.py's referenced exact-position weld.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import numpy as np
from scipy.sparse import coo_matrix,diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import splu

ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'pipeline_tools'))
from inspect_glb_source import SourceGLB


def sha(array):return hashlib.sha256(np.ascontiguousarray(array).tobytes()).hexdigest()


def smooth(x):
    x=np.clip(x,0,1);return x*x*(3-2*x)


def from_glb(path):
    m=SourceGLB(path);pr=m.j['meshes'][0]['primitives'][0]
    pos=m.acc(pr['attributes']['POSITION']);tri=m.acc(pr['indices']).reshape(-1,3)
    unique,inv=np.unique(pos,axis=0,return_inverse=True);used=np.unique(inv[tri]);remap=np.full(len(unique),-1,np.int64);remap[used]=np.arange(len(used))
    return {'positions':unique[used],'triangles':remap[inv[tri]],'original_to_unique':remap[inv],'original_positions':pos,'referenced_original':np.unique(tri)}


def make(mesh,out,source_description,distal_start=.760,preserve_activation_map=None):
    out.mkdir(parents=True,exist_ok=True)
    p=np.asarray(mesh['positions']);tri=np.asarray(mesh['triangles'],np.int64);original_to_unique=np.asarray(mesh['original_to_unique'],np.int64)
    n=len(p);edges=np.unique(np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),axis=1),axis=0)
    landmarks=json.loads((ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json').read_text())
    names=[side+'.'+digit for side in ['left','right'] for digit in ['index','middle','ring','little','thumb']]
    owner=np.full(n,-1,np.int16);domain_side=np.zeros(n,np.int8);raw=np.zeros((n,10));seed_report=[]
    for sign,side,prefix,offset in [(1,'L','left',0),(-1,'R','right',5)]:
        domain=(p[:,0]*sign>.635)&(p[:,1]>.35)&(p[:,1]<.51)&(p[:,2]>-.13)&(p[:,2]<.095)
        domain_side[domain]=sign
        # Connectivity is measured on the actual cut surface, never a fixed Z
        # midpoint or nearest-bone label. Tips identify the four true branches.
        distal=domain&(p[:,0]*sign>=distal_start)&(p[:,2]<.04)
        distal_ids=np.flatnonzero(distal);inverse=np.full(n,-1);inverse[distal_ids]=np.arange(len(distal_ids))
        e=edges[distal[edges].all(1)];a=inverse[e[:,0]];b=inverse[e[:,1]]
        graph=coo_matrix((np.ones(len(a)*2),(np.r_[a,b],np.r_[b,a])),shape=(len(distal_ids),len(distal_ids)))
        count,components=connected_components(graph,directed=False)
        used_components=set()
        for local,digit in enumerate(['index','middle','ring','little']):
            tip=int(landmarks['hands'][side]['digits'][digit]['joints']['tip']['vertex_id']);tip_welded=int(original_to_unique[tip]);assert distal[tip_welded]
            label=int(components[inverse[tip_welded]]);assert label not in used_components;used_components.add(label)
            ids=distal_ids[components==label];owner[ids]=offset+local
            seed_report.append({'side':side,'digit':digit,'topological_component':label,'vertices':len(ids),'source_tip_original_row':tip,'source_tip_welded_row':tip_welded,'bounds':[p[ids].min(0).tolist(),p[ids].max(0).tolist()]})
        unknown=distal_ids[owner[distal_ids]<0]
        assert not len(unknown),f'Unassigned distal components: {len(unknown)} vertices, {count} total components.'
        # The thumb already has a distinct geometric branch. Its distal core is
        # selected beyond its observed MCP region, then verified by connectivity.
        thumb=domain&(p[:,0]*sign>.720)&(p[:,2]>.045)&(p[:,1]<.45)
        thumb_ids=np.flatnonzero(thumb);inverse_t=np.full(n,-1);inverse_t[thumb_ids]=np.arange(len(thumb_ids))
        te=edges[thumb[edges].all(1)];a=inverse_t[te[:,0]];b=inverse_t[te[:,1]]
        tg=coo_matrix((np.ones(len(a)*2),(np.r_[a,b],np.r_[b,a])),shape=(len(thumb_ids),len(thumb_ids)))
        tc,tl=connected_components(tg,directed=False);tip=int(landmarks['hands'][side]['digits']['thumb']['joints']['tip']['vertex_id']);tipw=int(original_to_unique[tip]);label=int(tl[inverse_t[tipw]])
        tids=thumb_ids[tl==label];assert np.all(owner[tids]<0);owner[tids]=offset+4
        seed_report.append({'side':side,'digit':'thumb','topological_component':label,'vertices':len(tids),'source_tip_original_row':tip,'source_tip_welded_row':tipw,'bounds':[p[tids].min(0).tolist(),p[tids].max(0).tolist()]})
        ids=np.flatnonzero(domain);inverse=np.full(n,-1);inverse[ids]=np.arange(len(ids));de=edges[domain[edges].all(1)]
        lengths=np.linalg.norm(p[de[:,0]].astype(float)-p[de[:,1]],axis=1)
        conductance=1/np.maximum(lengths,1e-5)
        a=inverse[de[:,0]];b=inverse[de[:,1]];adj=coo_matrix((np.r_[conductance,conductance],(np.r_[a,b],np.r_[b,a])),shape=(len(ids),len(ids))).tocsr()
        lap=diags(np.asarray(adj.sum(1)).ravel())-adj
        fixed_owner=owner[ids]>=0;zero=(p[ids,0]*sign<=.655)&~fixed_owner;fixed=fixed_owner|zero;free=~fixed
        prescribed=np.zeros((len(ids),5))
        prescribed[np.flatnonzero(fixed_owner),owner[ids[fixed_owner]]-offset]=1
        if free.any():
            solver=splu(lap[free][:,free].tocsc());prescribed[free]=solver.solve(-lap[free][:,fixed]@prescribed[fixed])
        assert prescribed.min()>-1e-9 and prescribed.sum(1).max()<1+1e-9
        raw[ids,offset:offset+5]=np.clip(prescribed,0,1)
    # Continuous activation leaves the proximal palm available to the hand bone.
    # It is a proposed blend envelope, separate from the proven digit identity.
    gates=np.zeros_like(raw)
    for sign,side,offset in [(1,'L',0),(-1,'R',5)]:
        domain=domain_side==sign
        gates[domain,offset:offset+4]=smooth((p[domain,0]*sign-.735)/.040)[:,None]
        thumb=landmarks['hands'][side]['digits']['thumb']['joints'];origin=np.array(thumb['CMC']['position']);axis=np.array(thumb['MCP']['position'])-origin;axis/=np.linalg.norm(axis)
        projection=(p[domain]-origin)@axis;gates[domain,offset+4]=smooth((projection+.010)/.045)
    digit_weights=raw*gates;activation=digit_weights.sum(1);assert activation.max()<1+1e-8
    preserved_fields=None
    remaining=1-activation
    if preserve_activation_map is not None:
        base=np.load(preserve_activation_map)
        assert np.array_equal(base['positions'],p)
        assert np.array_equal(base['original_to_unique'],original_to_unique)
        assert np.array_equal(base['domain_side'],domain_side)
        assert base['digit_names'].tolist()==names
        original=base['digit_weights'].astype(float)
        # The revised topology changes relative ownership among the four
        # fingers only. Preserve every existing thumb fraction and the stored
        # total activation / remaining Hand fraction byte-for-byte.
        updated=original.copy()
        for offset in [0,5]:
            cols=slice(offset,offset+4)
            field=digit_weights[:,cols]
            mass=field.sum(1)
            target=original[:,cols].sum(1)
            assert np.all((target<=1e-12)|(mass>1e-12))
            ratios=np.divide(field,mass[:,None],out=np.zeros_like(field),where=mass[:,None]>1e-12)
            updated[:,cols]=ratios*target[:,None]
        stored=updated.astype(np.float32)
        digit_weights=stored.astype(float)
        activation=base['activation'].astype(float)
        remaining=base['remaining_hand_weight'].astype(float)
        thumb_equal=np.array_equal(stored[:,[4,9]],base['digit_weights'][:,[4,9]])
        assert thumb_equal
        change=np.max(np.abs(stored.astype(float)-original),axis=1)>0
        preserved_fields={
            'reference_map':str(preserve_activation_map),
            'reference_sha256':hashlib.sha256(Path(preserve_activation_map).read_bytes()).hexdigest(),
            'stored_activation_exact':np.array_equal(activation.astype(np.float32),base['activation']),
            'stored_remaining_hand_weight_exact':np.array_equal(remaining.astype(np.float32),base['remaining_hand_weight']),
            'thumb_columns_exact':thumb_equal,
            'max_four_finger_total_float32_rounding_residual':max(float(np.max(np.abs(stored[:,o:o+4].astype(float).sum(1)-original[:,o:o+4].sum(1)))) for o in [0,5]),
            'max_sum_vs_stored_activation_residual':float(np.max(np.abs(stored.astype(float).sum(1)-activation))),
            'changed_welded_rows':int(change.sum()),
            'changed_bounds':[p[change].min(0).tolist(),p[change].max(0).tolist()] if change.any() else None,
            'scope':'Redistribute only existing four-finger fractions. Thumb and stored activation/remaining fields preserved exactly; no geometry, joint or motion edits.'}
        assert preserved_fields['max_sum_vs_stored_activation_residual']<2e-7
    probabilities=np.divide(digit_weights,activation[:,None],out=np.zeros_like(digit_weights),where=activation[:,None]>1e-12)
    hard_edges=edges[(owner[edges]>=0).all(1)];cross=hard_edges[owner[hard_edges[:,0]]!=owner[hard_edges[:,1]]]
    assert len(cross)==0,'Connected distal edges must never cross digit owners.'
    active_edges=edges[(domain_side[edges]!=0).all(1)];delta=np.abs(digit_weights[active_edges[:,0]]-digit_weights[active_edges[:,1]]).sum(1)
    lengths=np.linalg.norm(p[active_edges[:,0]].astype(float)-p[active_edges[:,1]],axis=1)
    worst=np.argsort(delta)[-10:][::-1]
    rows={k:np.asarray(mesh[k]) for k in ['positions','triangles','original_to_unique','referenced_original']}
    arrays=out/'ownership.npz'
    np.savez_compressed(arrays,distal_owner=owner,digit_weights=digit_weights.astype(np.float32),ownership_probabilities=probabilities.astype(np.float32),activation=activation.astype(np.float32),remaining_hand_weight=remaining.astype(np.float32),hand_domain_mask=domain_side!=0,domain_side=domain_side,digit_names=np.array(names),original_to_unique=original_to_unique,positions=p)
    report={'source':source_description,'welded_vertices':n,'faces':len(tri),'array_order_sha256':{k:sha(v) for k,v in rows.items()},'digit_names':names,'seeds':seed_report,'distal_owner_edge_conflicts':len(cross),'outside_hand_digit_weights_nonzero':int(np.count_nonzero(digit_weights[domain_side==0])),'max_digit_weight_row_sum':float(activation.max()),'proximal_method':'Positive inverse-edge-length graph Laplace interpolation from topology-defined distal digit cores to a zero wrist boundary; conductance length floor1e-5. No hard proximal digit labels. Then a common smooth activation envelope for four fingers and a thumb-axis envelope.','activation_caveat':'Activation is a fitting proposal, not a validated skin. Remaining fraction belongs to the root builder\'s existing hand/forearm field. Root may tune envelopes while retaining topology identity.','contract':{'distal_owner':'Welded row ->0..9 digit ID, -1 outside hard distal/ thumb cores.','digit_weights':'Welded Nx10 continuous total digit fractions; apply only on hand_domain_mask.','activation':'Sum of digit_weights; remaining_hand_weight =1-activation.','ownership_probabilities':'Normalized digit fractions where activation>0.','original_to_unique':'Exact binder mapping; -1 denotes unreferenced accessor rows. Never use -1 as a direct array index.','digit_names':names},'largest_proximal_or_boundary_weight_edge_differences':[{'welded_edge':active_edges[i].tolist(),'positions':p[active_edges[i]].tolist(),'edge_length':float(lengths[i]),'digit_weight_L1_change':float(delta[i])} for i in worst],'status':'TOPOLOGY OWNERSHIP VERIFIED; SKIN/MOTION QUALITY NOT APPROVED'}
    report['distal_core_outward_x']=float(distal_start)
    report['preserved_fields']=preserved_fields
    (out/'ownership-report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'out':str(out),'welded_vertices':n,'digit_seed_sizes':{r['side']+'.'+r['digit']:r['vertices'] for r in seed_report},'distal_edge_conflicts':len(cross),'max_weight_sum':float(activation.max()),'preserved_fields':preserved_fields}))
    return report


def main():
    ap=argparse.ArgumentParser();group=ap.add_mutually_exclusive_group(required=True);group.add_argument('--bind-mesh',type=Path);group.add_argument('--glb',type=Path);ap.add_argument('--out',type=Path,required=True);ap.add_argument('--distal-start',type=float,default=.760);ap.add_argument('--preserve-activation-map',type=Path);args=ap.parse_args()
    path=args.bind_mesh or args.glb
    mesh=dict(np.load(args.bind_mesh)) if args.bind_mesh else from_glb(args.glb)
    make(mesh,args.out,{'path':str(path),'file_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'input_kind':'bind_mesh' if args.bind_mesh else 'glb','weld_convention':'Exact np.unique POSITION followed by referenced-only subset, matching build_skeleton.py.'},distal_start=args.distal_start,preserve_activation_map=args.preserve_activation_map)


if __name__=='__main__':main()
