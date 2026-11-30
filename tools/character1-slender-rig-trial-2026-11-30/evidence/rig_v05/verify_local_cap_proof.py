#!/usr/bin/env python3
"""Independent read-only verifier of the other builder's frozen local proof."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np
from scipy.optimize import least_squares

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
PROOF=HERE/'local_cap_refinement_proof'
OUT=HERE/'local_cap_refinement_verification'
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
sys.path.insert(0,str(ROOT/'recovered_checkpoint/pipeline_tools'))
sys.path.insert(0,str(HERE/'garment_builder_review/virtual_support'))
from render_glb import GLB
import full_surface_delta_scan as C
from scan_virtual_c_walk import finite_face_normal_witness


def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def write(p,d):p.write_text(json.dumps(d,indent=2,allow_nan=False)+'\n')


def topology(positions,faces):
    referenced=np.unique(faces)
    point,inverse=np.unique(positions[referenced],axis=0,return_inverse=True)
    row=np.full(len(positions),-1,np.int64);row[referenced]=inverse
    wf=row[faces]
    directed=wf[:,[[0,1],[1,2],[2,0]]].reshape(-1,2)
    edge,inv,count=np.unique(np.sort(directed,axis=1),axis=0,return_inverse=True,return_counts=True)
    sign=np.where(directed[:,0]<directed[:,1],1,-1)
    orientation=np.bincount(inv,weights=sign)
    canonical=np.sort(wf,axis=1)
    duplicate=np.unique(canonical,axis=0,return_counts=True)[1]
    area=np.linalg.norm(np.cross(positions[faces[:,1]].astype(float)-positions[faces[:,0]],
                                  positions[faces[:,2]].astype(float)-positions[faces[:,0]]),axis=1)/2
    return {'referenced_welded_positions':len(point),'edges':len(edge),'triangles':len(faces),
            'boundary_edges':int((count==1).sum()),'nonmanifold_edges':int((count>2).sum()),
            'same_orientation_two_face_edges':int(((count==2)&(orientation!=0)).sum()),
            'collapsed_index_triangles':int((np.diff(canonical,axis=1)==0).any(1).sum()),
            'zero_area_triangles':int((area==0).sum()),
            'duplicate_triangle_excess':int(np.maximum(duplicate-1,0).sum()),
            'euler':len(point)-len(edge)+len(faces)}


def skin(pos,joints,weights,mats):
    # Explicit four-influence summation, independent of the author's pose code.
    result=np.zeros((len(pos),3),float)
    for k in range(4):
        mat=mats[joints[:,k]]
        result+=weights[:,k,None]*(np.einsum('vij,vj->vi',mat[:,:3,:3],pos)+mat[:,:3,3])
    return result


def plane_context(a,b):
    result={}
    for key,p,q in [('a_to_b',a,b),('b_to_a',b,a)]:
        n=np.cross(q[1]-q[0],q[2]-q[0]);n/=np.linalg.norm(n)
        d=(p-q[0])@n
        result[key]={'all_vertex_plane_range_m':[float(d.min()),float(d.max())],
                     'finite_face':finite_face_normal_witness(p,q)}
    return result


def analytic_intersection(event,positions,faces,ancestor,bary,base,base_weights,base_joints,mats):
    # The limit model is linear source position and linear normalized skin field
    # evaluated before LBS, rather than interpolation of three posed corners.
    ia,ib=event['face_a'],event['face_b'];pa,pb=int(ancestor[ia]),int(ancestor[ib])
    ba=np.mean([x['barycentric_a'] for x in event['witnesses']],axis=0)@bary[ia]
    bb=np.mean([x['barycentric_b'] for x in event['witnesses']],axis=0)@bary[ib]
    dense=[]
    for fid in [pa,pb]:
        d=np.zeros((3,len(mats)))
        for k in range(4):np.add.at(d,(np.arange(3),base_joints[base.faces[fid],k]),base_weights[base.faces[fid],k])
        dense.append(d)
    def evaluate(which,b):
        fid=[pa,pb][which]
        point=b@base.pos[base.faces[fid]].astype(float)
        weights=b@dense[which];weights/=weights.sum()
        return np.einsum('j,jik,k->i',weights,mats[:,:3,:3],point)+weights@mats[:,:3,3]
    fixed=float(np.clip(ba[1],1e-12,1-1e-12))
    def coordinates(q):
        aa=np.array([(1-fixed)*(1-q[0]),fixed,(1-fixed)*q[0]])
        b=np.array([(1-q[1])*(1-q[2]),q[1],(1-q[1])*q[2]])
        return aa,b
    initial=[ba[2]/max(1-fixed,1e-12),bb[1],bb[2]/max(1-bb[1],1e-12)]
    initial=np.clip(initial,1e-9,1-1e-9)
    def residual(q):
        a,b=coordinates(q);return evaluate(0,a)-evaluate(1,b)
    solved=least_squares(residual,initial,bounds=(np.zeros(3),np.ones(3)),
                         xtol=1e-14,ftol=1e-14,gtol=1e-14,max_nfev=300)
    aa,bb=coordinates(solved.x);ap,bp=evaluate(0,aa),evaluate(1,bb)
    ar=aa@base.pos[base.faces[pa]].astype(float);br=bb@base.pos[base.faces[pb]].astype(float)
    return {'basis_faces':[pa,pb],'refined_face_pair':[ia,ib],
            'a_source_barycentric':aa.tolist(),'b_source_barycentric':bb.tolist(),
            'a_analytic_pose_point':ap.tolist(),'b_analytic_pose_point':bp.tolist(),
            'pose_coincidence_residual_m':float(np.linalg.norm(ap-bp)),
            'distinct_source_points_distance_m':float(np.linalg.norm(ar-br)),
            'a_source_point':ar.tolist(),'b_source_point':br.tolist(),
            'both_original_face_interiors':bool(min(aa.min(),bb.min())>1e-7),
            'solver_success':bool(solved.success),
            'interpretation':'Diagnostic continuous normalized linear-weight LBS surface model, not a new exported mesh. A nonboundary coincident pair supports an underlying skin-field fold beyond coarse facet approximation.'}


def main():
    OUT.mkdir(exist_ok=True)
    expected={'report.json':'21492232900e2fce9af7966c1017909fae55bb1bd960d5eedac8742a904b8427',
              'virtual_refinement_arrays.npz':'7b2bed715dbfae65bc63de9045111bbebab29b0fdd966b76160e531f7dfa0d41',
              'new-row-provenance.json':'b282e6eebf9cbc4a5ae9e5fb313344f93ddcc3500171bb883c43a24cf883f4d2'}
    assert all(sha(PROOF/f)==v for f,v in expected.items())
    report=json.loads((PROOF/'report.json').read_text())
    for p,digest in report['inputSha256'].items():assert sha(ROOT/p)==digest
    model=GLB(ROOT/'local_rig/character1-slender-rig-v05.glb')
    proposal=np.load(ROOT/'evidence/rig_v05/thumb_weight_fit/proposal-0.5-0.95-0.npz')
    data=np.load(PROOF/'virtual_refinement_arrays.npz')
    pos,norm,uv,joints,weights,faces=[data[k] for k in ['positions','normals','uvs','joints','weights','faces']]
    ancestor=data['ancestor_faces'];bary=data['triangle_corner_barycentric'];n=len(model.pos)
    checks={}
    for name,actual,source in [('positions',pos,model.pos),('normals',norm,model.norm),('uvs',uv,model.uv),
                              ('joints',joints,proposal['joints'].astype(np.int64)),('weights',weights,proposal['weights'])]:
        checks['original_'+name+'_prefix_exact']=actual[:n].dtype==source.dtype and actual[:n].tobytes()==source.tobytes()
    counts=np.bincount(ancestor,minlength=len(model.faces));changed=np.flatnonzero(counts!=1)
    checks['changed_ancestors_match_declaration']=np.array_equal(changed,np.array(report['affectedOriginalFaceIds']))
    untouched=np.flatnonzero(counts==1)
    checks['all_unmodified_face_triplets_exact_in_source_order']=np.array_equal(faces[np.isin(ancestor,untouched)],model.faces[untouched])
    predicted=np.einsum('fij,fjk->fik',bary,model.pos[model.faces[ancestor]].astype(float))
    predicted_uv=np.einsum('fij,fjk->fik',bary,model.uv[model.faces[ancestor]].astype(float))
    position_error=np.linalg.norm(predicted-pos[faces],axis=2);uv_error=np.linalg.norm(predicted_uv-uv[faces],axis=2)
    checks['parent_barycentric_valid']=bool(np.min(bary)>=-1e-12 and np.max(np.abs(bary.sum(2)-1))<1e-12)
    checks['source_surface_and_uv_within_2e6']=bool(position_error.max()<2e-6 and uv_error.max()<2e-6)
    provenance=json.loads((PROOF/'new-row-provenance.json').read_text())
    assert sorted(p['row'] for p in provenance)==list(range(n,len(pos)))
    interpolation_errors=[]
    for row in provenance:
        i=row['row'];a,b=row['parentRows'];assert a<i and b<i
        ep=((pos[a].astype(float)+pos[b].astype(float))*.5).astype(np.float32)
        eu=((uv[a].astype(float)+uv[b].astype(float))*.5).astype(np.float32)
        assert pos[i].tobytes()==ep.tobytes() and uv[i].tobytes()==eu.tobytes()
        dense=np.zeros(len(model.skin['joints']))
        np.add.at(dense,joints[a],weights[a].astype(float)/2);np.add.at(dense,joints[b],weights[b].astype(float)/2)
        dense/=dense.sum();actual=np.zeros_like(dense);np.add.at(actual,joints[i],weights[i])
        interpolation_errors.append(float(np.max(np.abs(dense-actual))))
    checks['recursive_midpoint_position_and_uv_rounding_exact']=True
    before_top=topology(model.pos,model.faces);after_top=topology(pos,faces)
    defects=['boundary_edges','nonmanifold_edges','same_orientation_two_face_edges','collapsed_index_triangles','zero_area_triangles','duplicate_triangle_excess']
    checks['exact_weld_topology_zero_defects']=all(after_top[k]==0 for k in defects)
    checks['euler_preserved']=before_top['euler']==after_top['euler']
    source_areas=np.linalg.norm(np.cross(model.pos[model.faces[:,1]].astype(float)-model.pos[model.faces[:,0]],model.pos[model.faces[:,2]].astype(float)-model.pos[model.faces[:,0]]),axis=1)/2
    new_areas=np.linalg.norm(np.cross(pos[faces[:,1]].astype(float)-pos[faces[:,0]],pos[faces[:,2]].astype(float)-pos[faces[:,0]]),axis=1)/2
    area_sum=np.bincount(ancestor,weights=new_areas,minlength=len(model.faces))
    result={'role':'Independent read-only verification of local subdivision proof; no overall rig approval',
            'input_hashes':expected,'input_reference':'Geometry prefixes compare with v05; skin prefixes compare with the explicitly proposed thumb-weight NPZ, not original v05 weights.',
            'checks':checks,'before_topology':before_top,'after_topology':after_top,
            'maximum_parent_position_residual_m':float(position_error.max()),'maximum_parent_uv_residual':float(uv_error.max()),
            'maximum_midpoint_weight_rounding_error':max(interpolation_errors),
            'maximum_absolute_parent_area_change_m2':float(np.max(np.abs(area_sum-source_areas))),
            'changed_source_face_ids':changed.tolist(),'poses':[]}
    ai={a['name']:i for i,a in enumerate(model.j['animations'])}
    for recorded in report['poses']:
        clip,t=recorded['clip'],recorded['time']
        mats=model.globals(ai[clip],t)[model.skin['joints']]@model.ibm
        baseline=skin(model.pos,proposal['joints'].astype(int),proposal['weights'],mats)
        refined=skin(pos,joints,weights,mats)
        prefix_error=float(np.max(np.abs(refined[:n]-baseline)))
        assert prefix_error==0
        seedpair=np.array([report['seeds']],np.int64)
        old,_=C.narrow(baseline,model.faces,seedpair,np.ones(len(model.faces),bool))
        affected=np.isin(ancestor,changed)
        events,stats=C.scan(refined,faces,affected)
        expected_pairs={(e['face_a'],e['face_b']) for e in recorded['afterEvents']}
        assert set(events)==expected_pairs
        seeds=[e for e in events.values() if set(ancestor[[e['face_a'],e['face_b']]])==set(report['seeds'])]
        contexts=[]
        for e in seeds:
            a,b=e['face_a'],e['face_b']
            contexts.append({'pair':[a,b],'basis_faces':ancestor[[a,b]].tolist(),
                             'intersection_segment_m':e['intersection_length_m'],
                             'context':plane_context(refined[faces[a]],refined[faces[b]])})
        physical=[]
        if old:
            for e in seeds:
                witness=analytic_intersection(e,refined,faces,ancestor,bary,model,proposal['weights'],proposal['joints'].astype(int),mats)
                physical.append(witness)
        row={'clip':clip,'time_s':t,'pose_original_rows_max_error_m':prefix_error,
             'author_event_pairs_independently_reproduced':True,'statistics':stats,
             'baseline_seed_events':len(old),'refined_seed_descendant_events':len(seeds),
             'baseline_seed_plane_context':plane_context(baseline[model.faces[report['seeds'][0]]],baseline[model.faces[report['seeds'][1]]]),
             'refined_seed_plane_contexts':contexts,'continuous_skin_field_witnesses':physical}
        result['poses'].append(row)
        print(json.dumps({'clip':clip,'time':t,'seed_events':len(seeds),
                          'continuous_interior_crossings':sum(w['pose_coincidence_residual_m']<1e-8 and w['both_original_face_interiors'] and w['distinct_source_points_distance_m']>1e-6 for w in physical),
                          'best_analytic_residual_m':min([w['pose_coincidence_residual_m'] for w in physical],default=None)}),flush=True)
        write(OUT/'verification.partial.json',result)
    result['inputs_unchanged']=all(sha(PROOF/f)==v for f,v in expected.items())
    result['static_preservation_pass']=all(checks.values())
    result['deformation_clearance_pass']=False
    result['status']='STATIC_PROOF_VALID_BUT_LOCAL_FOLD_REMAINS'
    write(OUT/'verification.json',result)


if __name__=='__main__':main()
