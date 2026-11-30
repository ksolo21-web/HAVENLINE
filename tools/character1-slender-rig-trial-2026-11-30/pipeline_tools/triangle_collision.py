"""Verified triangle intersection core extracted without legacy source-specific CLI.

Two-sided segment tests, coplanar clipping, and shared-boundary-only handling.
Extraction provenance is recorded in triangle-collision-provenance.json.
"""
import numpy as np
import conservative_aabb
EPS=1e-8
BARY_EPS=1e-8
BVH_EPS=2e-6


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
    # GLB accessor storage is float32, while the documented geometric
    # tolerances and narrowphase arithmetic require float64. Convert once at
    # this public entry so a caller cannot silently use lower precision.
    vertices = np.asarray(vertices, dtype=np.float64)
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


def scan(vertices, faces, affected):
    assert np.isfinite(vertices).all()
    pairs=conservative_aabb.proposals(vertices,faces,affected,eps=EPS)
    events, stats = narrow(vertices,faces,pairs,affected)
    stats['broadphase']='conservative_float64_AABB_BVH'
    return events, stats
