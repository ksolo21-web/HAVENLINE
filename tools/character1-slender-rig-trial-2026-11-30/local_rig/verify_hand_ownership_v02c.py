#!/usr/bin/env python3
"""Read-only bind-order, full-core ownership and v02b delta proof for v02c."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB


def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def digest(a):return hashlib.sha256(np.ascontiguousarray(a).tobytes()).hexdigest()


def main():
    paths={'new':ROOT/'evidence/hand_weights/v02c/ownership.npz',
           'v02b':ROOT/'evidence/hand_weights/v02b/ownership.npz',
           'v02':ROOT/'evidence/hand_weights/v02/ownership.npz',
           'bind':ROOT/'local_rig/repaired_rig_v03_correctives/bind_mesh.npz',
           'repaired_source':ROOT/'local_rig/hand_repair_candidate_v02.glb',
           'frozen_rig':ROOT/'local_rig/character1-slender-rig-v05.glb'}
    before={k:sha(p) for k,p in paths.items()}
    assert before['new']=='26b1c0059082f2f29ffbcbc26e8f00133a9df45c21f8faa4f5beee093743dfae'
    assert before['v02b']=='7d2f2855c252112627cbc695d10ae44f50a4158931795c4a9cb31125cd86336e'
    assert before['v02']=='dbafc9245b761ddb059862cb7a6229a5cdb4442b1cd55c6310778094f8dab465'
    assert before['repaired_source']=='fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929'
    assert before['frozen_rig']=='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
    new,old,bind=[np.load(paths[k]) for k in ['new','v02b','bind']]
    p=new['positions'];a=new['digit_weights'];b=old['digit_weights'];owner=new['distal_owner'];domain=new['hand_domain_mask']
    delta=np.abs(a.astype(float)-b.astype(float));changed=delta.max(1)>0
    hard=np.flatnonzero(owner>=0)
    foreign=a[hard].copy();foreign[np.arange(len(hard)),owner[hard]]=0
    old_foreign=b[hard].copy();old_foreign[np.arange(len(hard)),owner[hard]]=0
    f=bind['triangles'];edges=np.unique(np.sort(np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),axis=1),axis=0)
    core_edges=edges[(owner[edges]>=0).all(1)];conflicts=core_edges[owner[core_edges[:,0]]!=owner[core_edges[:,1]]]
    hand_edges=edges[domain[edges].all(1)];length=np.linalg.norm(p[hand_edges[:,0]].astype(float)-p[hand_edges[:,1]],axis=1)
    before_jump=np.abs(b[hand_edges[:,0]].astype(float)-b[hand_edges[:,1]]).sum(1)
    after_jump=np.abs(a[hand_edges[:,0]].astype(float)-a[hand_edges[:,1]]).sum(1)
    top=np.argsort(after_jump)[-12:][::-1]
    checks={'bind_positions_byte_exact':new['positions'].dtype==bind['positions'].dtype and new['positions'].tobytes()==bind['positions'].tobytes(),
            'binder_mapping_byte_exact':new['original_to_unique'].dtype==bind['original_to_unique'].dtype and new['original_to_unique'].tobytes()==bind['original_to_unique'].tobytes(),
            'hand_domain_unchanged':np.array_equal(domain,old['hand_domain_mask']),
            'topology_core_labels_unchanged':np.array_equal(owner,old['distal_owner']),
            'all_core_foreign_digit_fractions_exact_zero':np.count_nonzero(foreign)==0,
            'distal_core_connected_edge_conflicts_zero':len(conflicts)==0,
            'all_digit_fractions_finite_nonnegative':bool(np.isfinite(a).all() and a.min()>=0),
            'outside_hand_digit_fields_exact_zero':np.count_nonzero(a[~domain])==0,
            'outside_hand_all_fields_unchanged':all(np.array_equal(new[k][~domain],old[k][~domain]) for k in ['digit_weights','activation','remaining_hand_weight']),
            'sum_of_digit_fractions_matches_activation_float32':float(np.max(np.abs(a.astype(float).sum(1)-new['activation'])))<1e-7,
            'remaining_plus_activation_matches_one_float32':float(np.max(np.abs(new['activation'].astype(float)+new['remaining_hand_weight']-1)))<1e-7}
    checks={key:bool(value) for key,value in checks.items()}
    model=GLB(paths['frozen_rig']);mapping=new['original_to_unique']
    witnesses=[]
    for fid in [183271,185389,184404,184499]:
        ids=model.faces[fid];w=mapping[ids];assert np.all(w>=0)
        witnesses.append({'kind':'face','source_face_id':fid,'original_rows':ids.tolist(),'welded_rows':w.tolist(),
                          'positions':model.pos[ids].tolist(),'owners':owner[w].tolist(),
                          'v02b_digit_fractions':b[w].tolist(),'v02c_digit_fractions':a[w].tolist(),
                          'v02b_remaining':old['remaining_hand_weight'][w].tolist(),
                          'v02c_remaining':new['remaining_hand_weight'][w].tolist()})
    for ids in [[101334,104114],[103225,103226],[54473,100738]]:
        ids=np.asarray(ids);w=mapping[ids]
        assert np.all(w>=0)
        is_edge=bool(np.any(np.all(edges==np.sort(w),axis=1)))
        witnesses.append({'kind':'prior_microedge_original_rows','original_rows':ids.tolist(),'welded_rows':w.tolist(),
                          'is_actual_current_topology_edge':is_edge,
                          'positions':model.pos[ids].tolist(),'rest_length_m':float(np.linalg.norm(model.pos[ids[0]].astype(float)-model.pos[ids[1]])),
                          'v02b_digit_fraction_l1_jump':float(np.abs(b[w[0]].astype(float)-b[w[1]]).sum()),
                          'v02c_digit_fraction_l1_jump':float(np.abs(a[w[0]].astype(float)-a[w[1]]).sum()),
                          'v02b_digit_fractions':b[w].tolist(),'v02c_digit_fractions':a[w].tolist()})
    result={'status':'FROZEN_SKIN_INPUT_PROPOSAL_NOT_MOTION_APPROVED','input_sha256':before,
            'checks':checks,'bind_vertices':len(p),'bind_triangles':len(f),'digit_names':new['digit_names'].tolist(),
            'exact_bind_array_hashes':{k:digest(bind[k]) for k in ['positions','triangles','original_to_unique','referenced_original']},
            'hard_core_vertices':len(hard),'core_vertices_with_old_foreign_digit_mass':int((old_foreign.max(1)>0).sum()),
            'old_maximum_core_foreign_digit_fraction':float(old_foreign.max()),'new_maximum_core_foreign_digit_fraction':float(foreign.max()),
            'changed_welded_rows':int(changed.sum()),'changed_bounds':[p[changed].min(0).tolist(),p[changed].max(0).tolist()],
            'changed_thumb_fraction_rows':int((np.max(delta[:,[4,9]],axis=1)>0).sum()),
            'changed_activation_rows':int((new['activation']!=old['activation']).sum()),
            'maximum_single_digit_fraction_change':float(delta.max()),
            'maximum_activation_change':float(np.max(np.abs(new['activation'].astype(float)-old['activation']))),
            'max_digit_sum_activation_rounding_residual':float(np.max(np.abs(a.astype(float).sum(1)-new['activation']))),
            'worst_hand_edge_fraction_jumps':[{'welded_edge':hand_edges[i].tolist(),'rest_length_m':float(length[i]),
                                             'before_l1_jump':float(before_jump[i]),'after_l1_jump':float(after_jump[i]),
                                             'positions':p[hand_edges[i]].tolist()} for i in top],
            'targeted_source_witnesses':witnesses,
            'interpretation':'All ten digit cores are now enforced. This changes total activation and proximal thumb fractions as well as finger ownership; new full motion must be rebound/retested. Existing pure-Ring faces183271/185389 are unchanged, so their shallow same-digit curvature fold is not solved by this map.'}
    result['input_hashes_unchanged']=before=={k:sha(path) for k,path in paths.items()}
    assert all(checks.values()) and result['input_hashes_unchanged']
    out=paths['new'].parent/'bind-and-delta-proof.json';out.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({k:v for k,v in result.items() if k in ['status','checks','hard_core_vertices','core_vertices_with_old_foreign_digit_mass','old_maximum_core_foreign_digit_fraction','changed_welded_rows','changed_thumb_fraction_rows','maximum_single_digit_fraction_change','maximum_activation_change']},indent=2))


if __name__=='__main__':main()
