"""Read-only v02 field review: source folds, changed scope and old boundary."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np
from scipy.spatial.transform import Rotation
from verify_moderate_run import Evaluator, ROOT, HERE
from render_glb import GLB
sys.path.insert(0,str(ROOT/'pipeline_tools'))
import triangle_collision as C

OUT=HERE/'continuous_hip_v02_review';OUT.mkdir(exist_ok=True)
DIR=ROOT/'evidence/rig_v05/continuous_hip_field_v02'
WPATH=DIR/'weights.npz'
SHA='fd727a8b6a470cc0315e85de06e17a1e83f730fd3bc756729995d5b3bd5ae8ad'
assert hashlib.sha256(WPATH.read_bytes()).hexdigest()==SHA
e=Evaluator();m=e.model;w=np.load(WPATH);j=w['joints'];weight=w['weights'].astype(float)
source=GLB(ROOT/'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb')
assert hashlib.sha256(source.path.read_bytes()).hexdigest()=='a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634'
assert np.array_equal(m.pos[:len(source.pos)],source.pos)
pairs=np.array([(84516,85301),(84516,86098),(84516,86097)])
patchrows=np.unique(m.faces[pairs]);patchfaces=m.faces[pairs]
original_face_map={tuple(sorted(map(int,f))):i for i,f in enumerate(source.faces)}
identity={int(f):int(original_face_map[tuple(sorted(map(int,m.faces[f])))]) for f in np.unique(pairs)}
assert all(np.array_equal(m.pos[m.faces[f]],source.pos[source.faces[orig]]) for f,orig in identity.items())


def finite(a,b):
    normal=np.cross(b[1]-b[0],b[2]-b[0]);normal/=np.linalg.norm(normal)
    distance=(a-b[0])@normal;projected=a-distance[:,None]*normal
    uv=np.linalg.lstsq(np.stack([b[1]-b[0],b[2]-b[0]],axis=1),(projected-b[0]).T,rcond=None)[0].T
    bb=np.column_stack([1-uv.sum(1),uv])
    poly=[np.r_[np.eye(3)[i],bb[i],distance[i]] for i in range(3)]
    for dim in range(3,6):
        clipped=[]
        if not poly:break
        previous=poly[-1]
        for current in poly:
            before,after=previous[dim],current[dim]
            if (before>=0)!=(after>=0):clipped.append(previous+before/(before-after)*(current-previous))
            if after>=0:clipped.append(current)
            previous=current
        poly=clipped
    if not poly:return {'overlap':False}
    poly=np.asarray(poly)
    residual=np.max(abs(poly[:,:3]@a-poly[:,3:6]@b-poly[:,6,None]*normal))
    assert residual<1e-10
    return {'overlap':True,'min_signed_offset_m':float(poly[:,6].min()),'max_signed_offset_m':float(poly[:,6].max()),'reconstruction_error_m':float(residual)}


def contexts(p):
    events,_=C.narrow(p,m.faces,pairs,np.ones(len(m.faces),bool))
    result=[]
    for a,b in pairs:
        ta,tb=p[m.faces[[a,b]]]
        event=events.get((int(a),int(b)))
        result.append({'pair':[int(a),int(b)],'intersects':event is not None,'segment_length_m':event['intersection_length_m'] if event else 0.,'a_to_b':finite(ta,tb),'b_to_a':finite(tb,ta)})
    return result


def posed(world,rows=None,use_new=True):
    return e.posed(world,rows,joints=j if use_new else e.joints,weights=weight if use_new else e.weights)


def walkworld(t):
    # The pinned GLB evaluator supplies the existing Walk channel interpolation.
    # The new hip field does not change joint transforms. Half-angle knee support
    # is retained exactly as the separately declared preview convention.
    world=m.globals(next(i for i,a in enumerate(m.j['animations']) if a['name']=='Walk'),t)
    for side in ['L','R']:
        a=world[e.names['UpperLeg.'+side]];b=world[e.names['LowerLeg.'+side]]
        mid=world[e.names['KneeSupport.'+side]]
        mid[:3,:3]=a[:3,:3]@Rotation.from_rotvec(.5*Rotation.from_matrix(a[:3,:3].T@b[:3,:3]).as_rotvec()).as_matrix()
        mid[:3,3]=b[:3,3]
    return world


def main():
    n=len(m.pos);nb=len(e.jointnodes)
    base=np.zeros((n,nb));new=np.zeros_like(base)
    np.add.at(base,(np.arange(n)[:,None],e.joints),e.weights)
    np.add.at(new,(np.arange(n)[:,None],j),weight)
    changed=np.any(base!=new,axis=1);affected=changed[m.faces].any(1)
    assert np.array_equal(j[~w['region']],e.joints[~w['region']])
    assert np.array_equal(w['weights'][~w['region']],e.skin['weights'][~w['region']])
    rest=m.pos.astype(float);rest_context=contexts(rest)
    builder_rest=json.loads((DIR/'original_rest_fold_context.json').read_text())
    rest_agreement=[]
    for actual in rest_context:
        other=next(x for x in builder_rest['events'] if [x['event']['face_a'],x['event']['face_b']]==actual['pair'])
        errors=[abs(actual['segment_length_m']-other['event']['intersection_length_m'])]
        for name,key in [('a_to_b','finite_a_to_b'),('b_to_a','finite_b_to_a')]:
            errors.extend([abs(actual[name]['min_signed_offset_m']-other[key]['minimum']['signed_normal_distance_m']),abs(actual[name]['max_signed_offset_m']-other[key]['maximum']['signed_normal_distance_m'])])
        rest_agreement.append(max(errors))
    assert max(rest_agreement)<1e-10
    patch_distance=np.linalg.norm(rest[patchrows,None,:]-rest[None,patchrows,:],axis=2)
    samples=[]
    # Small fixed patch makes complete same-time comparison inexpensive.
    for clip,times in [('Run',np.linspace(0,.8,193)),('Walk',np.linspace(0,1.2,289))]:
        for time in times:
            world=e.world('Run',float(time)) if clip=='Run' else walkworld(float(time))
            a=rest.copy();b=rest.copy()
            a[patchrows]=posed(world,patchrows);b[patchrows]=posed(world,patchrows,use_new=False)
            ac,bc=contexts(a),contexts(b)
            dist=np.linalg.norm(a[patchrows,None,:]-a[None,patchrows,:],axis=2)
            samples.append({'clip':clip,'time_s':float(time),'v02':ac,'same_time_preview_base':bc,'maximum_patch_pair_distance_change_from_rest_m':float(abs(dist-patch_distance).max())})
    summary=[]
    for index,pair in enumerate(pairs):
        result={'pair':pair.tolist(),'original_source_pair':[identity[int(x)] for x in pair],'rest':rest_context[index],'sample_count':len(samples)}
        result['segment_length_m']={'minimum':min(s['v02'][index]['segment_length_m'] for s in samples),'maximum':max(s['v02'][index]['segment_length_m'] for s in samples)}
        result['maximum_segment_increase_vs_rest_m']=max(s['v02'][index]['segment_length_m']-rest_context[index]['segment_length_m'] for s in samples)
        result['maximum_segment_increase_vs_same_time_base_m']=max(s['v02'][index]['segment_length_m']-s['same_time_preview_base'][index]['segment_length_m'] for s in samples)
        result['finite_ranges']={}
        for direction in ['a_to_b','b_to_a']:
            rc=rest_context[index][direction]
            result['finite_ranges'][direction]={
                'most_negative_m':min(s['v02'][index][direction]['min_signed_offset_m'] for s in samples),
                'most_positive_m':max(s['v02'][index][direction]['max_signed_offset_m'] for s in samples),
                'maximum_negative_extent_increase_vs_rest_m':max(rc['min_signed_offset_m']-s['v02'][index][direction]['min_signed_offset_m'] for s in samples),
                'maximum_positive_extent_increase_vs_rest_m':max(s['v02'][index][direction]['max_signed_offset_m']-rc['max_signed_offset_m'] for s in samples),
                'maximum_negative_extent_increase_vs_same_time_base_m':max(s['same_time_preview_base'][index][direction]['min_signed_offset_m']-s['v02'][index][direction]['min_signed_offset_m'] for s in samples),
                'maximum_positive_extent_increase_vs_same_time_base_m':max(s['v02'][index][direction]['max_signed_offset_m']-s['same_time_preview_base'][index][direction]['max_signed_offset_m'] for s in samples)}
        summary.append(result)
    # Whole changed-surface check and exact old-boundary strain at both sides.
    targeted=[]
    old_edges=np.array([[64083,64408],[63797,64142]])
    for time in [.2,.6]:
        p=posed(e.world('Run',time));ev,st=C.scan(p,m.faces,affected)
        stored=np.load(DIR/f'Run-{time:.6f}-posed.npz')['positions']
        targeted.append({'time_s':time,'events':sorted([list(k) for k in ev]),'stats':st,'maximum_difference_from_builder_stored_pose_m':float(np.linalg.norm(p-stored,axis=1).max()),'old_boundary_edges':[{'edge':edge.tolist(),'rest_length_m':float(np.linalg.norm(rest[edge[0]]-rest[edge[1]])),'posed_length_m':float(np.linalg.norm(p[edge[0]]-p[edge[1]]))} for edge in old_edges]})
    dense_path=DIR/'dense/report.json';dense=json.loads(dense_path.read_text())
    extrema=[]
    regionfaces=w['region'][m.faces].any(1)
    edges=np.unique(np.sort(np.concatenate([m.faces[regionfaces][:,[0,1]],m.faces[regionfaces][:,[1,2]],m.faces[regionfaces][:,[2,0]]]),axis=1),axis=0)
    restlen=np.linalg.norm(rest[edges[:,0]]-rest[edges[:,1]],axis=1)
    for source_record in [max(dense['poses'],key=lambda q:q['edge_ratio_max']),min(dense['poses'],key=lambda q:q['edge_ratio_min'])]:
        clip,time=source_record['clip'],source_record['time'];world=e.world('Run',time) if clip=='Run' else walkworld(time);p=posed(world)
        lens=np.linalg.norm(p[edges[:,0]]-p[edges[:,1]],axis=1);valid=np.flatnonzero(restlen>=.001);ratio=lens[valid]/restlen[valid]
        picks={'minimum':valid[np.argmin(ratio)],'maximum':valid[np.argmax(ratio)]}
        extrema.append({'clip':clip,'time_s':time,**{name:{'edge':edges[ix].tolist(),'source_positions':rest[edges[ix]].tolist(),'posed_positions':p[edges[ix]].tolist(),'rest_length_m':float(restlen[ix]),'posed_length_m':float(lens[ix]),'ratio':float(lens[ix]/restlen[ix]),'incident_faces':np.flatnonzero(np.isin(m.faces,edges[ix]).sum(1)==2).tolist()} for name,ix in picks.items()}})
    report={'status':'BOUNDED_NUMERICAL_REVIEW_VISUAL_DISPOSITION_REQUIRED','weights_sha256':SHA,'source_sha256':'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634','motion_keys_sha256':'a7efbe3a3fa09a6d5411253ae57ae95a9bedfc7db197f5a74283ecb36a3cf920','changed_semantic_rows':int(changed.sum()),'affected_faces':int(affected.sum()),'outside_region_packed_weights_and_joints_byte_exact':True,'original_face_mapping':identity,'original_triangles_exact':True,'independent_rest_context_max_error_m':max(rest_agreement),'patch_vertices':patchrows.tolist(),'patch_pair_distance_change_from_rest_max_m':max(s['maximum_patch_pair_distance_change_from_rest_m'] for s in samples),'folds':summary,'representative_changed_surface_scans':targeted,'current_strain_extrema':extrema,'builder_dense_snapshot':{k:v for k,v in dense.items() if k!='poses'},'limits':'Finite triangular-footprint signed offsets and intersection-segment lengths are local surface context, not global depth. Rest/source contacts are retained explicitly, not exempted from review.'}
    (OUT/'independent-fold-and-strain-review.json').write_text(json.dumps(report,indent=2)+'\n')
    (OUT/'all-fold-context-samples.json').write_text(json.dumps(samples,indent=2)+'\n')
    print(json.dumps(report,indent=2))


if __name__=='__main__':main()
