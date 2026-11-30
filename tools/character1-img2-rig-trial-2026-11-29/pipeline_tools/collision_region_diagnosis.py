#!/usr/bin/env python3
"""Read-only matched-time physical-region diagnosis of reported arm/coat hits.

Run with Blender's Python. Uses conservative double-precision AABB proposals,
then the existing bidirectional/coplanar narrow phase. This focused follow-up
does not inherit the Blender BVHTree coplanar proposal omission.
"""
import argparse
import importlib.util
import json
from pathlib import Path
import sys

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import full_surface_delta_scan as scan


def aabb_proposals(vertices, faces, group_a, group_b, pad=1e-8):
    """Conservative closed AABB cross product; include coplanar contacts."""
    aa, bb = vertices[faces[group_a]], vertices[faces[group_b]]
    amin, amax = aa.min(1), aa.max(1)
    bmin, bmax = bb.min(1), bb.max(1)
    chunks = []
    for start in range(0, len(group_a), 128):
        intersects = ((amin[start:start+128, None] <= bmax[None]+pad) &
                      (amax[start:start+128, None] >= bmin[None]-pad)).all(2)
        ai, bi = np.nonzero(intersects)
        if len(ai):
            chunks.append(np.column_stack([group_a[start+ai], group_b[bi]]))
    return np.concatenate(chunks) if chunks else np.empty((0, 2), int)


def point_segment2(p, a, b):
    d = b-a
    u = np.clip(np.sum((p-a)*d, 1)/np.maximum(np.sum(d*d, 1), 1e-30), 0, 1)
    return np.sum((p-a-u[:, None]*d)**2, 1)


def point_triangle2(p, tri):
    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]
    u, v, w = b-a, c-a, p-a
    uu, uv, vv = np.sum(u*u,1), np.sum(u*v,1), np.sum(v*v,1)
    wu, wv = np.sum(w*u,1), np.sum(w*v,1)
    det = uu*vv-uv*uv
    s = (vv*wu-uv*wv)/np.maximum(det,1e-30)
    t = (uu*wv-uv*wu)/np.maximum(det,1e-30)
    inside = (s>=0)&(t>=0)&(s+t<=1)&(det>1e-30)
    projection = a+s[:,None]*u+t[:,None]*v
    dist = np.where(inside,np.sum((p-projection)**2,1),np.inf)
    for start,end in [(a,b),(b,c),(c,a)]:
        dist = np.minimum(dist,point_segment2(p,start,end))
    return dist


def segment_segment2(a, b, c, d):
    u, v, w = b-a, d-c, a-c
    aa, bb, cc = np.sum(u*u,1),np.sum(u*v,1),np.sum(v*v,1)
    dd, ee = np.sum(u*w,1),np.sum(v*w,1)
    det = aa*cc-bb*bb
    nonparallel = det>np.maximum(aa*cc*1e-14,1e-30)
    s=np.divide(bb*ee-cc*dd,det,out=np.zeros_like(det),where=nonparallel)
    t=np.divide(aa*ee-bb*dd,det,out=np.zeros_like(det),where=nonparallel)
    valid=nonparallel&(s>=0)&(s<=1)&(t>=0)&(t<=1)
    dist=np.where(valid,np.sum((w+s[:,None]*u-t[:,None]*v)**2,1),np.inf)
    for p,x,y in [(a,c,d),(b,c,d),(c,a,b),(d,a,b)]:
        dist=np.minimum(dist,point_segment2(p,x,y))
    return dist


def triangle_distances2(a, b):
    """Exact feature distances for nonintersecting triangle pairs."""
    dist=np.full(len(a),np.inf)
    for i in range(3):
        dist=np.minimum(dist,point_triangle2(a[:,i],b))
        dist=np.minimum(dist,point_triangle2(b[:,i],a))
        for j in range(3):
            dist=np.minimum(dist,segment_segment2(a[:,i],a[:,(i+1)%3],b[:,j],b[:,(j+1)%3]))
    return dist


def clearance(vertices, faces, group_a, group_b, events):
    if events:
        return {'minimum_distance_m':0.0,'reason':'Confirmed triangle intersection'}
    a,b=vertices[faces[group_a]],vertices[faces[group_b]]
    amin,amax,bmin,bmax=a.min(1),a.max(1),b.min(1),b.max(1)
    # Any vertex pair supplies an upper bound; no heuristic can suppress a
    # closer candidate because per-pair AABB distance is a rigorous lower bound.
    best=float(np.min(np.sum((b[:,0]-a[0,0])**2,axis=1)))
    best_pair=None; tested=0
    for start in range(0,len(a),64):
        sep=np.maximum(0,np.maximum(amin[start:start+64,None]-bmax[None],bmin[None]-amax[start:start+64,None]))
        lower=np.sum(sep*sep,axis=2)
        ai,bi=np.nonzero(lower<=best+1e-20)
        if not len(ai):continue
        dist=triangle_distances2(a[start+ai],b[bi]);tested+=len(ai)
        k=int(np.argmin(dist))
        if dist[k]<=best:
            best=float(dist[k]);best_pair=[int(group_a[start+ai[k]]),int(group_b[bi[k]])]
    return {'minimum_distance_m':float(np.sqrt(best)),'face_pair':best_pair,'exact_feature_pairs_tested':tested,'reason':'Nonintersecting triangles; vertex/triangle and all edge/edge distances after rigorous AABB lower-bound pruning'}


def synthetic_checks():
    a=np.array([[[0.,0,0],[1,0,0],[0,1,0]]])
    b=a+np.array([0,0,.025])
    assert abs(float(triangle_distances2(a,b)[0])-.025**2)<1e-12
    # Exercise the broad phase together with the narrow phase, including the
    # adversarial cases that Blender BVHTree's overlap method omits.
    checks=[]
    for name,other,expected in [
        ('coplanar_containment',np.array([[.1,.1,0],[.8,.1,0],[.1,.8,0]]),True),
        ('coplanar_duplicate',a[0].copy(),True),
        ('shared_edge_only',np.array([[0.,0,0],[1,0,0],[0,-1,0]]),False),
        ('separated_parallel',b[0],False),
        ('noncoplanar_cross',np.array([[.25,.25,-1],[.25,.25,1],[.75,.25,0.]]),True),
    ]:
        v=np.vstack([a[0],other]);f=np.array([[0,1,2],[3,4,5]])
        pairs=aabb_proposals(v,f,np.array([0]),np.array([1]))
        events,_=scan.narrow(v,f,pairs,np.ones(2,bool)) if len(pairs) else ({},{})
        assert bool(events)==expected,(name,events)
        checks.append({'case':name,'passed':True})
    return checks


def main():
    argv=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    ap=argparse.ArgumentParser()
    ap.add_argument('--out',type=Path,default=Path('/tmp/havenline-rig-current-evidence/full_surface'))
    ap.add_argument('--candidate',type=Path,default=scan.ROOT/'meshy_output/havenline-character-copy/adapted_candidate/Havenline-Character1-Img2-Adapted-Copy.glb')
    ap.add_argument('--expected-sha256',default=scan.CANDIDATE_HASH)
    ap.add_argument('--quick-phases',action='store_true')
    ap.add_argument('--clips',nargs='+',default=['Walk','Run'])
    args=ap.parse_args(argv);args.out.mkdir(parents=True,exist_ok=True)
    spec=importlib.util.spec_from_file_location('rig_cpu',scan.RENDERER)
    mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
    source_path=scan.ROOT/'source_assets/repo_Character1Fresh.glb'
    candidate_path=args.candidate
    assert scan.digest(source_path)==scan.SOURCE_HASH and scan.digest(candidate_path)==args.expected_sha256
    source,candidate=mod.GLB(source_path),mod.GLB(candidate_path)
    faces=source.faces.astype(int)
    names=[source.j['nodes'][i].get('name','') for i in source.skin['joints']]
    def weights_for(nameset):
        mask=np.array([name in nameset for name in names])
        return (mask[source.joints]*source.weights).sum(1)[faces].mean(1)
    pelvis=weights_for({'Pelvis'})
    torso=weights_for({'Pelvis','Spine','Chest'})
    groups={}
    for side in ['L','R']:
        limb={n for n in names if n.endswith('.'+side) and n.split('.')[0] in {'UpperArm','Forearm','Hand','Thumb1','Thumb2','Thumb3','Index1','Index2','Index3','Middle1','Middle2','Middle3','Ring1','Ring2','Ring3','Pinky1','Pinky2','Pinky3'}}
        groups[side]=np.flatnonzero(weights_for(limb)>.5)
    # Include the entire torso/pelvis, not only the original witness triangle.
    # High-confidence limb and torso sets are disjoint by the weight threshold.
    body=np.flatnonzero(torso>.75)
    cases=[('Walk',.5833333358168602,'R',94,25021),('Walk',.3500000014901161,'L',23332,3624),('Run',0.,'L',802,16140),('Run',.4583333432674408,'R',15668,1654)]
    if args.quick_phases:
        cases=[]
        for clip in args.clips:
            ai=next(i for i,a in enumerate(source.j['animations']) if a.get('name')==clip)
            for t in np.linspace(0,source.duration(ai),9):
                for side in ['L','R']:cases.append((clip,float(t),side,None,None))
    report={'source_sha256':scan.SOURCE_HASH,'candidate_sha256':args.expected_sha256,'candidate_path':str(candidate_path),'synthetic_checks':synthetic_checks(),'group_rule':'All faces averaging >0.5 total same-side arm/hand bone weight, versus all faces averaging >0.75 Pelvis+Spine+Chest weight. Same static source face sets in both assets; no geometric-nearness cutoffs.','body_faces':len(body),'limb_faces':{k:len(v) for k,v in groups.items()},'broadphase':'Conservative float64 closed AABB cross-product including coplanar/duplicate contacts','limitations':['Reported triangle-intersection segment length is not penetration depth.','Semantic groups exclude mixed shoulders; positive clearance statements apply only to the explicitly listed face sets.','A physical region may have pre-existing overlaps even when a face pair is new.','Focused samples do not establish complete-cycle clearance.'],'cases':[]}
    all_events=[]
    for clip,t,side,fa,fb in cases:
        item={'clip':clip,'time_seconds':t,'side':side,'witness_face_pair':[fa,fb],'models':{}}
        for label,model in [('source',source),('candidate',candidate)]:
            ai=next(i for i,a in enumerate(model.j['animations']) if a.get('name')==clip)
            vertices=model.pose(ai,t)[0]
            pairs=aabb_proposals(vertices,faces,groups[side],body)
            events,stats=scan.narrow(vertices,faces,pairs,np.ones(len(faces),bool)) if len(pairs) else ({},{'broadphase_pairs':0})
            worst=sorted(events.values(),key=lambda e:e['intersection_length_m'],reverse=True)
            metrics={'actual_intersections':len(events),'stats':stats,'max_intersection_length_m':worst[0]['intersection_length_m'] if worst else 0,'worst':worst[:5],'clearance':clearance(vertices,faces,groups[side],body,events)}
            item['models'][label]=metrics
            all_events.extend({'clip':clip,'time_seconds':t,'side':side,'model':label,**e} for e in events.values())
        report['cases'].append(item)
        print(json.dumps({'clip':clip,'time':t,'side':side,'source_intersections':item['models']['source']['actual_intersections'],'candidate_intersections':item['models']['candidate']['actual_intersections'],'source_clearance':item['models']['source']['clearance']}),flush=True)
        scan.write_json(args.out/'physical-region-diagnosis.json',report)
    scan.write_json(args.out/'physical-region-events.json',all_events)


if __name__=='__main__':main()
