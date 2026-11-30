#!/usr/bin/env python3
"""Read-only, source-relative full-surface collision scan for the arm adaptation.

The initial version used Blender BVHTree.overlap, which omits some coplanar
overlap proposals. This corrected version uses a conservative float64 AABB
hierarchy verified against brute force. See broadphase-validation.json for the
historical omission; prior reports are not upgraded retroactively.

Run inside Blender 4.3.2 for mathutils.BVHTree. Both triangles' three edges are
tested against the opposite triangle in float64;
coplanar pairs use 2-D polygon clipping. Shared-boundary-only contacts are kept
separate from actual crossing/overlap witnesses. Unchanged faces are omitted
only after their actual vertex positions compare exactly at every sample.
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import importlib.util
import json
from pathlib import Path
import sys
import time

import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
import conservative_aabb

ROOT = Path('/workspace/scratch/5965ad90f4e4')
RENDERER = Path('/home/agent/.codex/skills/remote-skills/skill-6a9d730d8f088191adfd4c13f733409d/scripts/render_glb.py')
SOURCE_HASH = '639be377fe8d492370ff1e636ede6003f72b412addcdd769776f20c485b3b5e4'
CANDIDATE_HASH = '3cda6c8a2a8d962151b5eb6b2e706d23b7155635d43c043d50fab63883d3af13'
CHANGED = {'Hand.L','Forearm.L','UpperArm.L','Clavicle.L','Hand.R','Forearm.R','UpperArm.R','Clavicle.R'}
EPS = 1e-8
BARY_EPS = 1e-8
BVH_EPS = 2e-6


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write_json(path, value):
    Path(path).write_text(json.dumps(value, indent=2, allow_nan=False) + '\n')


def barycentric(p, tri):
    v0, v1, v2 = tri[1]-tri[0], tri[2]-tri[0], p-tri[0]
    d00, d01, d11 = v0@v0, v0@v1, v1@v1
    det = d00*d11-d01*d01
    assert det > 1e-30
    v = (d11*(v2@v0)-d01*(v2@v1))/det
    w = (d00*(v2@v1)-d01*(v2@v0))/det
    return np.array([1-v-w, v, w])


def coplanar_polygon(a, b, normal):
    axis = int(np.argmax(np.abs(normal)))
    dims = [x for x in range(3) if x != axis]
    aa, bb = a[:, dims], b[:, dims]
    edge0,edge1=bb[1]-bb[0],bb[2]-bb[0]
    orient = edge0[0]*edge1[1]-edge0[1]*edge1[0]
    sign = 1.0 if orient > 0 else -1.0
    polygon = [x.copy() for x in aa]
    for i in range(3):
        start, end = bb[i], bb[(i+1)%3]
        edge = end-start
        def distance(p):
            d = p-start
            return sign*(edge[0]*d[1]-edge[1]*d[0])
        result = []
        if not polygon:
            break
        prior = polygon[-1]
        dp = distance(prior)
        for point in polygon:
            dc = distance(point)
            inside, before = dc >= -1e-16, dp >= -1e-16
            if inside != before and abs(dp-dc) > 1e-30:
                result.append(prior + (point-prior)*(dp/(dp-dc)))
            if inside:
                result.append(point)
            prior, dp = point, dc
        polygon = result
    points = []
    for p in polygon:
        q = np.zeros(3)
        q[dims] = p
        q[axis] = a[0,axis] - np.dot(normal[dims], q[dims]-a[0,dims])/normal[axis]
        if not any(np.linalg.norm(q-prior) <= EPS for prior in points):
            points.append(q)
    area = 0.0
    if len(points) >= 3:
        for i in range(1, len(points)-1):
            area += np.linalg.norm(np.cross(points[i]-points[0], points[i+1]-points[0]))/2
    return points, float(area)


def shared_only(points, a, b):
    common = []
    for av in a:
        if np.min(np.linalg.norm(b-av, axis=1)) <= EPS:
            if not any(np.linalg.norm(av-p) <= EPS for p in common):
                common.append(av)
    # Duplicate triangles are a real full-area overlap, not an edge exemption.
    if not common or len(common) == 3:
        return False
    if len(common) == 1:
        return all(np.linalg.norm(p-common[0]) <= EPS*2 for p in points)
    start, end = common
    delta = end-start
    norm = delta@delta
    if norm <= EPS*EPS:
        return all(np.linalg.norm(p-start) <= EPS*2 for p in points)
    for p in points:
        t = np.clip((p-start)@delta/norm, 0, 1)
        if np.linalg.norm(p-(start+t*delta)) > EPS*2:
            return False
    return True


def narrow(vertices, faces, pairs, affected):
    a, b = vertices[faces[pairs[:,0]]], vertices[faces[pairs[:,1]]]
    na, nb = np.cross(a[:,1]-a[:,0], a[:,2]-a[:,0]), np.cross(b[:,1]-b[:,0], b[:,2]-b[:,0])
    la, lb = np.linalg.norm(na,axis=1), np.linalg.norm(nb,axis=1)
    degenerate = (la <= 1e-14) | (lb <= 1e-14)
    # Coplanarity is tested in metres, not by a raw unscaled determinant.
    adist = np.abs(np.einsum('nkj,nj->nk', b-a[:,0,None,:], na))/np.maximum(la[:,None],1e-30)
    bdist = np.abs(np.einsum('nkj,nj->nk', a-b[:,0,None,:], nb))/np.maximum(lb[:,None],1e-30)
    coplanar = (adist.max(1) <= EPS) & (bdist.max(1) <= EPS) & ~degenerate
    shared_a = (np.linalg.norm(a[:,:,None,:]-b[:,None,:,:],axis=3) <= EPS).any(2)
    shared_count = shared_a.sum(1)
    shared_point = a[np.arange(len(a)),np.argmax(shared_a,axis=1)]
    shared_point_hit = np.zeros(len(a),bool)
    # Noncoplanar triangles with a common whole edge can only meet on that edge.
    boundary_edge = (shared_count == 2) & ~coplanar & ~degenerate
    eligible = ~degenerate & ~coplanar & ~boundary_edge
    hit_points = {}
    for reverse in (False, True):
        ptri, qtri = (b,a) if reverse else (a,b)
        e1, e2 = qtri[:,1]-qtri[:,0], qtri[:,2]-qtri[:,0]
        for edge in range(3):
            start, end = ptri[:,edge], ptri[:,(edge+1)%3]
            direction = end-start
            h = np.cross(direction,e2)
            det = np.einsum('ij,ij->i',e1,h)
            scale = np.linalg.norm(e1,axis=1)*np.linalg.norm(e2,axis=1)*np.linalg.norm(direction,axis=1)
            valid = eligible & (np.abs(det) > np.maximum(scale*1e-12,1e-30))
            inv = np.divide(1.0,det,out=np.zeros_like(det),where=valid)
            s = start-qtri[:,0]
            u = inv*np.einsum('ij,ij->i',s,h)
            q = np.cross(s,e1)
            v = inv*np.einsum('ij,ij->i',direction,q)
            t = inv*np.einsum('ij,ij->i',e2,q)
            valid &= (u>=-BARY_EPS)&(v>=-BARY_EPS)&(u+v<=1+BARY_EPS)&(t>=-BARY_EPS)&(t<=1+BARY_EPS)
            hit_indices=np.flatnonzero(valid)
            points=start[hit_indices]+t[hit_indices,None]*direction[hit_indices]
            boundary=(shared_count[hit_indices]==1)&(np.linalg.norm(points-shared_point[hit_indices],axis=1)<=EPS*2)
            shared_point_hit[hit_indices[boundary]]=True
            for i,point in zip(hit_indices[~boundary],points[~boundary]):
                group = hit_points.setdefault(int(i),[])
                if not any(np.linalg.norm(point-p) <= EPS for p in group):
                    group.append(point)
    # Do not repeatedly allocate Python point lists for tens of thousands of
    # ordinary shared-vertex contacts. If an off-boundary hit exists, restore
    # the shared endpoint so a real fold crossing is retained in full.
    boundary_point=int(shared_point_hit.sum())
    for i,points in hit_points.items():
        if shared_point_hit[i]:
            points.append(shared_point[i].copy())
            boundary_point-=1
    coplanar_areas = {}
    for i in np.flatnonzero(coplanar):
        points, area = coplanar_polygon(a[i],b[i],na[i])
        if points:
            hit_points[int(i)] = points
            coplanar_areas[int(i)] = area
    events = {}
    for i, points in hit_points.items():
        if shared_only(points,a[i],b[i]):
            boundary_point += 1
            continue
        distance = max(np.linalg.norm(p-q) for p in points for q in points)
        area = coplanar_areas.get(i,0.0)
        if area > 1e-14:
            kind = 'coplanar_area_overlap'
        elif distance > EPS*2:
            kind = 'triangle_crossing_segment'
        else:
            kind = 'nonboundary_point_contact'
        ia, ib = map(int,pairs[i])
        witnesses = [{'position_m':p.tolist(),'barycentric_a':barycentric(p,a[i]).tolist(),'barycentric_b':barycentric(p,b[i]).tolist()} for p in points]
        events[(ia,ib)] = {'face_a':ia,'face_b':ib,'kind':kind,'intersection_length_m':float(distance),'coplanar_overlap_area_m2':area,'witnesses':witnesses,'affected_face_a':bool(affected[ia]),'affected_face_b':bool(affected[ib])}
    stats = {'broadphase_pairs':len(pairs),'shared_edge_only':int(boundary_edge.sum()),'shared_point_or_edge_only':boundary_point,'coplanar_pairs_tested':int(coplanar.sum()),'degenerate_pairs_unclassified':int(degenerate.sum()),'actual_events':len(events)}
    return events, stats


def scan(vertices, faces, affected):
    assert np.isfinite(vertices).all()
    pairs=conservative_aabb.proposals(vertices,faces,affected,eps=EPS)
    events, stats = narrow(vertices,faces,pairs,affected)
    stats['broadphase']='conservative_float64_AABB_BVH'
    return events, stats


def synthetic_checks():
    base = np.array([[0.,0,0],[1,0,0],[0,1,0]])
    tests = [
        ('crossing',np.array([[.25,.25,-1],[.25,.25,1],[.75,.25,0.]]),True),
        ('shared_vertex_with_interior_crossing',np.array([[0.,0,0],[.3,.3,-1],[.5,.3,1]]),True),
        ('shared_vertex_contact_only',np.array([[0.,0,0],[-1.,0,1],[0,-1,1]]),False),
        ('shared_edge',np.array([[0.,0,0],[1,0,0],[0,-1,1]]),False),
        ('coplanar_overlap',np.array([[.1,.1,0],[.8,.1,0],[.1,.8,0]]),True),
        ('coplanar_shared_edge',np.array([[0.,0,0],[1,0,0],[0,-1,0]]),False),
        ('separated',np.array([[.1,.1,.01],[.8,.1,.01],[.1,.8,.01]]),False),
        ('duplicate_area',base.copy(),True),
    ]
    result=[]
    for name,other,expected in tests:
        vertices=np.vstack([base,other]);faces=np.array([[0,1,2],[3,4,5]])
        events,stats=narrow(vertices,faces,np.array([[0,1]]),np.array([True,True]))
        assert bool(events)==expected,(name,events)
        result.append({'case':name,'expected_intersection':expected,'passed':True})
        # Reverse triangle ordering independently exercises both directed edge sets.
        reverse,_=narrow(vertices,faces,np.array([[1,0]]),np.array([True,True]))
        assert bool(reverse)==expected
        broad_events,_=scan(vertices,faces,np.array([True,True]))
        assert bool(broad_events)==expected,('end_to_end_broadphase',name)
        result[-1]['end_to_end_conservative_broadphase_passed']=True
    result.append(conservative_aabb.validate())
    return result


def main():
    argv=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else (sys.argv[1:] if Path(sys.argv[0]).suffix=='.py' else [])
    parser=argparse.ArgumentParser()
    parser.add_argument('--out',type=Path,default=Path('/tmp/havenline-rig-current-evidence/full_surface'))
    parser.add_argument('--mode',choices=['quick','full'],default='full')
    parser.add_argument('--candidate',type=Path,default=ROOT/'meshy_output/havenline-character-copy/adapted_candidate/Havenline-Character1-Img2-Adapted-Copy.glb')
    parser.add_argument('--expected-sha256',default=CANDIDATE_HASH)
    parser.add_argument('--include-all-keyframes',action='store_true')
    args=parser.parse_args(argv)
    out=args.out;out.mkdir(parents=True,exist_ok=True)
    source_path=ROOT/'source_assets/repo_Character1Fresh.glb'
    candidate_path=args.candidate
    assert digest(source_path)==SOURCE_HASH and digest(candidate_path)==args.expected_sha256
    spec=importlib.util.spec_from_file_location('rig_cpu',RENDERER);mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
    source,candidate=mod.GLB(source_path),mod.GLB(candidate_path)
    assert np.array_equal(source.faces,candidate.faces)
    assert np.array_equal(source.pos,candidate.pos)
    assert np.array_equal(source.joints,candidate.joints) and np.array_equal(source.weights,candidate.weights)
    faces=source.faces.astype(int)
    assert source.j['nodes']==candidate.j['nodes']
    def channel_values(model,name):
        animation=next(a for a in model.j['animations'] if a.get('name')==name)
        result={}
        for ch in animation['channels']:
            sampler=animation['samplers'][ch['sampler']];target=ch['target']
            result[(target['node'],target['path'])]=(sampler.get('interpolation','LINEAR'),model.acc(sampler['input']).tobytes(),model.acc(sampler['output']).tobytes())
        return result
    changed_nodes=set();changed_channels={}
    for name in ['Walk','Run']:
        source_channels,candidate_channels=channel_values(source,name),channel_values(candidate,name)
        assert source_channels.keys()==candidate_channels.keys()
        changed=[k for k in source_channels if source_channels[k]!=candidate_channels[k]]
        changed_nodes.update(k[0] for k in changed)
        changed_channels[name]=[{'node':k[0],'name':source.j['nodes'][k[0]].get('name'),'path':k[1]} for k in changed]
    descendants=set(changed_nodes)
    while True:
        prior=len(descendants)
        for i in list(descendants):descendants.update(source.j['nodes'][i].get('children',[]))
        if len(descendants)==prior:break
    skin_affected=np.array([i in descendants for i in source.skin['joints']])
    affected_vertices=(skin_affected[source.joints] & (source.weights>0)).any(1)
    affected_faces=affected_vertices[faces].any(1)
    unchanged_vertices=~affected_vertices
    write_json(out/'scope.json',{'source_sha256':SOURCE_HASH,'candidate_sha256':args.expected_sha256,'triangles':len(faces),'vertices':len(source.pos),'affected_vertices':int(affected_vertices.sum()),'affected_faces':int(affected_faces.sum()),'against':'Every triangle in the entire mesh','skipped_pair_rule':'Both faces uninfluenced by all changed bone descendants, with exact same-time vertex equality verified at each sample','changed_channels':changed_channels,'narrowphase':'Both edge directions; float64 Moller-Trumbore segment/triangle; coplanar 2D convex clipping; shared-boundary-only classification','position_epsilon_m':EPS,'barycentric_epsilon':BARY_EPS,'broadphase':'Conservative float64 closed AABB hierarchy, including coplanar and duplicate triangles','synthetic_checks':synthetic_checks(),'all_keyframes_included':args.include_all_keyframes,'limitations':['Discrete >=120Hz samples do not establish continuous-time collision freedom.','Intersection length is not penetration depth.','This scan detects intersections and contact; it does not certify a positive global minimum clearance.','Pre-existing source/rest overlaps are retained for critic disposition and never silently accepted.','New face-pair identity alone does not establish a newly affected physical region; local seam and neighboring contact changes need critic interpretation.']})
    rest_source=source.pose()[0];rest_candidate=candidate.pose()[0]
    assert np.array_equal(rest_source,rest_candidate)
    rest_events,rest_stats=scan(rest_source,faces,affected_faces)
    write_json(out/'rest_intersections.json',{'source_sha256':SOURCE_HASH,'candidate_sha256':args.expected_sha256,'positions_identical':True,'statistics':rest_stats,'events':list(rest_events.values())})
    print(json.dumps({'stage':'rest','statistics':rest_stats,'scope_faces':int(affected_faces.sum())}),flush=True)
    summary={'mode':args.mode,'source_sha256':SOURCE_HASH,'candidate_sha256':args.expected_sha256,'status':'RUNNING','clips':[],'rest_events':len(rest_events),'new_event_occurrences':0,'new_unique_pairs':0,'new_crossing_pairs':0,'new_point_contact_pairs':0,'unchanged_vertices_exact_all_samples':True,'degenerate_pairs_unclassified':0}
    all_new_pairs=set();all_new_crossings=set();all_new_contacts=set();all_new=[]
    started=time.monotonic()
    with gzip.open(out/(args.mode+'-events.jsonl.gz'),'wt') as log:
        for name in ['Walk','Run']:
            sa=next(i for i,a in enumerate(source.j['animations']) if a.get('name')==name)
            ca=next(i for i,a in enumerate(candidate.j['animations']) if a.get('name')==name)
            duration=source.duration(sa);assert duration==candidate.duration(ca)
            if args.mode=='quick':times=np.linspace(0,duration,9)
            else:
                keys=[m.acc(s['input'])[:,0] for m,ai in [(source,sa),(candidate,ca)] for s in m.j['animations'][ai]['samplers']] if args.include_all_keyframes else []
                times=np.unique(np.r_[np.arange(0,duration,1/120),duration,*keys])
                times=times[(times>=0)&(times<=duration)]
            clip={'name':name,'duration':duration,'samples':len(times),'sample_rate_hz_min':120 if args.mode=='full' else None,'candidate_events':0,'source_events':0,'new_events':0,'new_crossing_events':0,'new_point_contacts':0,'shared_existing_events':0,'resolved_events':0,'max_new_segment_length_m':0.,'max_changed_vertex_delta_m':0.,'candidate_only_max_time':None}
            for ti,t in enumerate(times):
                sp=source.pose(sa,float(t))[0];cp=candidate.pose(ca,float(t))[0]
                assert np.array_equal(sp[unchanged_vertices],cp[unchanged_vertices]),'Omitted surface changed'
                ce,cstats=scan(cp,faces,affected_faces);se,sstats=scan(sp,faces,affected_faces)
                ck,sk=set(ce),set(se);new=ck-sk
                clip['candidate_events']+=len(ck);clip['source_events']+=len(sk);clip['shared_existing_events']+=len(ck&sk);clip['resolved_events']+=len(sk-ck)
                clip['new_events']+=len(new)
                clip['max_changed_vertex_delta_m']=max(clip['max_changed_vertex_delta_m'],float(np.linalg.norm(cp-sp,axis=1).max()))
                summary['degenerate_pairs_unclassified']+=cstats['degenerate_pairs_unclassified']+sstats['degenerate_pairs_unclassified']
                for key in sorted(ck|sk):
                    event={'clip':name,'time_seconds':float(t),'in_candidate':key in ck,'in_source_same_time':key in sk,'in_rest':key in rest_events,'candidate':ce.get(key),'source':se.get(key)}
                    log.write(json.dumps(event,separators=(',',':'))+'\n')
                    if key in new:
                        all_new_pairs.add(key);all_new.append(event)
                        if ce[key]['kind']=='nonboundary_point_contact':
                            all_new_contacts.add(key);clip['new_point_contacts']+=1
                        else:
                            all_new_crossings.add(key);clip['new_crossing_events']+=1
                        if ce[key]['intersection_length_m']>clip['max_new_segment_length_m']:
                            clip['max_new_segment_length_m']=ce[key]['intersection_length_m'];clip['candidate_only_max_time']=float(t)
                if ti%10==0 or ti==len(times)-1:
                    print(json.dumps({'stage':args.mode,'clip':name,'sample':ti+1,'required':len(times),'time_seconds':float(t),'source_events':len(sk),'candidate_events':len(ck),'new_here':len(new),'new_unique_pairs_so_far':len(all_new_pairs),'elapsed_s':round(time.monotonic()-started,1)}),flush=True)
                    write_json(out/(args.mode+'-progress.json'),{'summary':summary,'current_clip':clip,'completed_samples_in_clip':ti+1,'new_unique_pairs_so_far':len(all_new_pairs)})
            summary['clips'].append(clip)
    summary['status']='SCAN_COMPLETE_CRITIC_DISPOSITION_REQUIRED'
    summary['new_event_occurrences']=len(all_new);summary['new_unique_pairs']=len(all_new_pairs);summary['new_crossing_pairs']=len(all_new_crossings);summary['new_point_contact_pairs']=len(all_new_contacts);summary['elapsed_seconds']=time.monotonic()-started
    summary['event_archive']=str(out/(args.mode+'-events.jsonl.gz'))
    summary['source_unchanged']=digest(source_path)==SOURCE_HASH;summary['candidate_unchanged']=digest(candidate_path)==args.expected_sha256
    # Every newly introduced event is retained in a compact dedicated archive.
    with gzip.open(out/(args.mode+'-new-events.jsonl.gz'),'wt') as log:
        for e in all_new:log.write(json.dumps(e,separators=(',',':'))+'\n')
    representatives={}
    for e in all_new:
        key=(e['clip'],e['candidate']['face_a'],e['candidate']['face_b'])
        if key not in representatives or e['candidate']['intersection_length_m']>representatives[key]['candidate']['intersection_length_m']:representatives[key]=e
    worst=sorted(representatives.values(),key=lambda e:e['candidate']['intersection_length_m'],reverse=True)
    write_json(out/(args.mode+'-witnesses.json'),{'representative_count':len(representatives),'all_new_event_archive':str(out/(args.mode+'-new-events.jsonl.gz')),'worst_per_clip_face_pair':worst[:100]})
    write_json(out/(args.mode+'-summary.json'),summary)
    print(json.dumps(summary),flush=True)


if __name__=='__main__':main()
