#!/usr/bin/env python3
"""COPY-ONLY subtraction of six narrow hand slots, with closed inner walls.

The original GLB is read and hash checked, never written. Every original accessor
row remains unchanged. Output is an append-only repair contract for the separate
GLB exporter. Original non-hand faces are retained byte-for-byte/in order.
"""
import hashlib
import json
from pathlib import Path
import sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'pipeline_tools'))
from inspect_glb_source import SourceGLB

TASK='01a011c7-d13a-74a3-aff4-45e8890012d9'
EXPECTED='a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634'
OUT=ROOT/'evidence/hand_repair/v02'
SLOT_WIDTH=.0030
EPS=1e-11


def clean_polygon(poly,tolerance=1e-10):
    result=[]
    for v in poly:
        if not result or np.linalg.norm(v[:3]-result[-1][:3])>tolerance:result.append(v)
    if len(result)>1 and np.linalg.norm(result[0][:3]-result[-1][:3])<=tolerance:result.pop()
    return result


def clip(poly,normal,offset,keep_inside=True):
    """Interpolate all columns; coordinate plane inequality is dot(p,n)>=d."""
    if not poly:return []
    n=np.array(normal);sgn=1 if keep_inside else -1;result=[]
    for a,b in zip(poly,poly[1:]+poly[:1]):
        da=(a[:3]@n-offset)*sgn;db=(b[:3]@n-offset)*sgn
        ina=da>=-EPS;inb=db>=-EPS
        if ina:result.append(a)
        if ina!=inb:
            alpha=da/(da-db);result.append(a+(b-a)*alpha)
    return clean_polygon(result)


def polygon_area3(poly):
    if len(poly)<3:return 0.
    p=np.array(poly)[:,:3];return np.linalg.norm(np.cross(p[1:-1]-p[0],p[2:]-p[0]).sum(0))*.5


def subtract_convex(poly,planes):
    inside=poly;outside=[]
    for n,d in planes:
        piece=clip(inside,n,d,False)
        if polygon_area3(piece)>1e-14:outside.append(piece)
        inside=clip(inside,n,d,True)
        if len(inside)<3:break
    return outside


def triangulate_simple(poly2):
    """Ear clipping of a simple 2D polygon, retaining boundary rows for healing."""
    q=np.array(poly2,float)
    area=np.sum(q[:,0]*np.roll(q[:,1],-1)-q[:,1]*np.roll(q[:,0],-1))/2
    ids=list(range(len(q)))
    if area<0:ids.reverse()
    triangles=[]
    def cross(a,b):return a[0]*b[1]-a[1]*b[0]
    attempts=0
    while len(ids)>3:
        found=False
        for k in range(len(ids)):
            ia,ib,ic=ids[k-1],ids[k],ids[(k+1)%len(ids)];a,b,c=q[[ia,ib,ic]]
            turn=cross(b-a,c-b)
            if turn<=1e-13:continue
            others=[i for i in ids if i not in [ia,ib,ic]]
            p=q[others]
            ab=b-a;bc=c-b;ca=a-c
            t1=ab[0]*(p[:,1]-a[1])-ab[1]*(p[:,0]-a[0])
            t2=bc[0]*(p[:,1]-b[1])-bc[1]*(p[:,0]-b[0])
            t3=ca[0]*(p[:,1]-c[1])-ca[1]*(p[:,0]-c[0])
            if np.any((t1>1e-13)&(t2>1e-13)&(t3>1e-13)):continue
            triangles.append([ia,ib,ic]);ids.pop(k);found=True;break
        if not found:
            # A redundant collinear contour point is restored by the final
            # conforming-edge pass; it is not discarded from the vertex pool.
            turns=[abs(cross(q[ids[k]]-q[ids[k-1]],q[ids[(k+1)%len(ids)]]-q[ids[k]])) for k in range(len(ids))]
            k=int(np.argmin(turns))
            if turns[k]>1e-10:raise RuntimeError('Cap polygon is not demonstrably simple; refusing an arbitrary triangulation.')
            ids.pop(k)
        attempts+=1
        if attempts>len(q)*3:raise RuntimeError('Ear clipping did not converge.')
    if len(ids)==3 and abs(cross(q[ids[1]]-q[ids[0]],q[ids[2]]-q[ids[0]]))>1e-13:triangles.append(ids)
    return triangles


def topology(positions,faces):
    unique,inv=np.unique(np.asarray(positions,dtype=np.float32),axis=0,return_inverse=True)
    f=inv[np.asarray(faces,int)];edges=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]])
    ordered=np.sort(edges,axis=1);ue,labels,counts=np.unique(ordered,axis=0,return_inverse=True,return_counts=True)
    signs=np.where(edges[:,0]<edges[:,1],1,-1);balance=np.bincount(labels,weights=signs,minlength=len(ue))
    used=np.unique(f)
    return {'used_welded_vertices':len(used),'faces':len(f),'unique_edges':len(ue),'boundary_edges':int((counts==1).sum()),'nonmanifold_edges':int((counts>2).sum()),'inconsistently_oriented_two_face_edges':int(((counts==2)&(balance!=0)).sum()),'degenerate_faces':int(((f[:,0]==f[:,1])|(f[:,1]==f[:,2])|(f[:,0]==f[:,2])).sum()),'euler_characteristic':int(len(used)-len(ue)+len(f))},(unique,ue,counts)


class Repair:
    def __init__(self):
        self.source=ROOT/'source'/(TASK+'.glb');assert hashlib.sha256(self.source.read_bytes()).hexdigest()==EXPECTED
        m=SourceGLB(self.source);p=m.j['meshes'][0]['primitives'][0]
        self.P=m.acc(p['attributes']['POSITION']).astype(np.float32);self.N=m.acc(p['attributes']['NORMAL']).astype(np.float32);self.UV=m.acc(p['attributes']['TEXCOORD_0']).astype(np.float32);self.F=m.acc(p['indices']).reshape(-1,3).astype(np.int64)
        self.tri=self.P[self.F].astype(float);self.nbase=len(self.P)
        self.welded_positions,self.original_to_welded=np.unique(self.P,axis=0,return_inverse=True)
        self.welded_faces=self.original_to_welded[self.F]
        self.positions=[v.astype(float) for v in self.P];self.normals=[v.astype(float) for v in self.N];self.uvs=[v.astype(float) for v in self.UV]
        self.source_faces=[-2]*self.nbase;self.bary=[np.zeros(3)]*self.nbase
        self.newfaces=[];self.newface_source=[];self.removed=set();self.slots=[];self.cap_stats=[]
        # A geometric cache unifies cut intersections across UV seams. It never
        # changes an original row. New hand-only coordinates may snap <=1e-7.
        self.geo={};self.snap_max=0.
        for p0 in self.P:self.geo.setdefault(tuple(np.round(p0.astype(float),7)),p0.astype(float))
        self.rowcache={}
        self.handmask=np.zeros(len(self.F),bool)
        self.regions=[{'name':'left_hand','bounds_min':[.63,.35,-.13],'bounds_max':[.89,.51,.095]},{'name':'right_hand','bounds_min':[-.89,.35,-.13],'bounds_max':[-.63,.51,.095]}]
        for box in self.regions:self.handmask|=((self.tri>=box['bounds_min'])&(self.tri<=box['bounds_max'])).all((1,2))

    def add_row(self,p,n,uv,source_face=-1,bary=None):
        p=np.asarray(p,float);key=tuple(np.round(p,7))
        if key in self.geo:
            canonical=self.geo[key];distance=np.linalg.norm(canonical-p);self.snap_max=max(self.snap_max,float(distance));p=canonical
        else:
            p=np.array(p,dtype=np.float32).astype(float);self.geo[key]=p
        normal=np.asarray(n,float);normal/=max(np.linalg.norm(normal),1e-30);uv=np.asarray(uv,float)
        keyrow=(tuple(p),tuple(np.asarray(normal,dtype=np.float32)),tuple(np.asarray(uv,dtype=np.float32)))
        if keyrow in self.rowcache:return self.rowcache[keyrow]
        index=len(self.positions);self.positions.append(p);self.normals.append(normal);self.uvs.append(uv);self.source_faces.append(source_face);self.bary.append(np.zeros(3) if bary is None else np.asarray(bary,float));self.rowcache[keyrow]=index;return index

    def row_from_original(self,face,bary):
        b=np.asarray(bary,float);ids=self.F[face]
        if np.max(b)>1-1e-10 and np.min(b)>-1e-10:return int(ids[np.argmax(b)])
        return self.add_row(b@self.P[ids],b@self.N[ids],b@self.UV[ids],face,b)

    def bary_in_source(self,row,source):
        """Convert a cached shared-edge row into the current source face basis."""
        target_ids=self.F[source];target_geom=self.original_to_welded[target_ids]
        if row<self.nbase:
            matches=np.flatnonzero(target_geom==self.original_to_welded[row])
            if len(matches):return np.eye(3)[matches[0]]
        elif self.source_faces[row]>=0:
            donor=self.source_faces[row]
            if donor==source:return np.array(self.bary[row])
            donor_geom=self.welded_faces[donor];result=np.zeros(3);valid=True
            for geo,weight in zip(donor_geom,self.bary[row]):
                if abs(weight)<1e-9:continue
                matches=np.flatnonzero(target_geom==geo)
                if not len(matches):valid=False;break
                result[matches[0]]+=weight
            if valid:return result
        # This branch is diagnostic, not permission to invent donor metadata.
        raise RuntimeError(f'Row {row} cannot be traced into source face {source}.')

    def add_outer_polygon(self,face,poly):
        if polygon_area3(poly)<1e-14:return
        ids=[self.row_from_original(face,v[3:6]) for v in poly]
        if len(ids)==3:self.newfaces.append(ids);self.newface_source.append(face);return
        b=np.mean(np.array(poly)[:,3:6],axis=0);middle=self.row_from_original(face,b)
        for a,c in zip(ids,ids[1:]+ids[:1]):
            self.newfaces.append([middle,a,c]);self.newface_source.append(face)

    def make_slots(self):
        report=json.loads((ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json').read_text())
        for web in report['digit_web_analysis']:
            sign=1 if web['side']=='L' else -1;first,second=web['adjacent_digits'];digits=report['hands'][web['side']]['digits']
            start=web['MCP_station_used']+.003
            z=(digits[first]['joints']['MCP']['position'][2]+digits[second]['joints']['MCP']['position'][2])/2
            cleft=np.array(web['exact_distal_cleft_surface_witness']['position'])[[0,2]]
            q0=np.array([sign*start,z]);direction=cleft-q0;direction/=np.linalg.norm(direction)
            across=np.array([-direction[1],direction[0]])
            radius=SLOT_WIDTH/2;end=.94-abs(q0[0]);local=[np.array([end,-radius]),np.array([end,radius])]
            # Polygon is counter-clockwise in the local (outward, across) plane.
            for theta in np.linspace(np.pi/2,3*np.pi/2,9):local.append(radius*np.array([np.cos(theta),np.sin(theta)]))
            polygon=[q0+direction*p[0]+across*p[1] for p in local]
            signed=sum(polygon[i][0]*polygon[(i+1)%len(polygon)][1]-polygon[i][1]*polygon[(i+1)%len(polygon)][0] for i in range(len(polygon)))
            if signed<0:polygon.reverse()
            planes=[]
            for a,b in zip(polygon,polygon[1:]+polygon[:1]):
                d=b-a;n2=np.array([-d[1],d[0]]);n2/=np.linalg.norm(n2);n=np.array([n2[0],0,n2[1]]);planes.append((n,float(n2@a)))
            planes+=[(np.array([0.,1.,0.]),.34),(np.array([0.,-1.,0.]),-.52)]
            # The sidewall samples the original nearby brown glove atlas pixel.
            anchor=np.array([sign*.78,.475,(digits[first]['observed_branch_center_z']+z)/2]);vertex=int(np.argmin(np.linalg.norm(self.P-anchor,axis=1)))
            stations=list(np.arange(.75,.951,.005))
            for digit in [first,second]:stations.extend(abs(np.array(v['position'])[0]) for v in digits[digit]['joints'].values())
            stations=sorted(set(float(v) for v in stations))
            self.slots.append({'name':web['side']+'_'+first+'_'+second,'side':web['side'],'polygon':polygon,'planes':planes,'uv':self.UV[vertex].astype(float),'uv_sample_original_vertex':vertex,'width':SLOT_WIDTH,'root_center':q0,'direction':direction,'longitudinal_stations':stations})

    def cut_outer_faces(self):
        for face in np.flatnonzero(self.handmask):
            original=[np.r_[p,b] for p,b in zip(self.tri[face],np.eye(3))]
            polygons=[original];changed=False
            for slot in self.slots:
                if (slot['side']=='L')!=(self.tri[face,:,0].mean()>0):continue
                nextpolys=[]
                for poly in polygons:
                    inside=poly
                    for n,d in slot['planes']:
                        inside=clip(inside,n,d)
                        if len(inside)<3:break
                    if polygon_area3(inside)<=1e-14:nextpolys.append(poly)
                    else:changed=True;nextpolys.extend(subtract_convex(poly,slot['planes']))
                polygons=nextpolys
            if changed:
                self.removed.add(int(face))
                for poly in polygons:self.add_outer_polygon(int(face),poly)
        print('Outer source faces cut:',len(self.removed),'replacement triangles:',len(self.newfaces),flush=True)

    def section_loops(self,normal,offset,cap_origin,cap_direction,cap_length):
        distances=self.tri@normal-offset;chosen=(distances.min(1)<=EPS)&(distances.max(1)>=-EPS)
        tri=self.tri[chosen];dist=distances[chosen];geom=self.welded_faces[chosen]
        cache={};coords=[];edges=[]
        def node(key,point):
            if key not in cache:cache[key]=len(coords);coords.append(point)
            return cache[key]
        for p,d,g in zip(tri,dist,geom):
            cut=[]
            for a,b in [(0,1),(1,2),(2,0)]:
                if abs(d[a])<=EPS:cut.append(node(('v',int(g[a])),p[a]))
                if d[a]*d[b]<-EPS*EPS:
                    ia,ib=sorted([int(g[a]),int(g[b])]);pa=self.welded_positions[ia].astype(float);pb=self.welded_positions[ib].astype(float)
                    da=pa@normal-offset;db=pb@normal-offset;point=pa+(pb-pa)*(da/(da-db))
                    cut.append(node(('e',ia,ib),point))
            cut=list(dict.fromkeys(cut))
            if len(cut)==2:edges.append(sorted(cut))
            elif len(cut)>2:raise RuntimeError('Coplanar source triangle needs a separate exact treatment.')
        if not edges:return []
        coords=np.array(coords);edges=np.unique(np.array(edges),axis=0)
        adjacency={i:[] for i in range(len(coords))}
        for a,b in edges:adjacency[a].append(b);adjacency[b].append(a)
        graph=coo_matrix((np.ones(len(edges)*2),(np.r_[edges[:,0],edges[:,1]],np.r_[edges[:,1],edges[:,0]])),shape=(len(coords),len(coords)))
        count,labels=connected_components(graph,directed=False);loops=[]
        for label in range(count):
            ids=np.flatnonzero(labels==label)
            if len(ids)<3:continue
            if any(len(adjacency[i])!=2 for i in ids):
                # Global tangent contours away from hands are immaterial. Never
                # silently repair an ambiguous relevant contour.
                bounds=coords[ids];u=(bounds-cap_origin)@cap_direction
                if bounds[:,1].max()>.34 and bounds[:,1].min()<.52 and u.max()>0 and u.min()<cap_length:
                    raise RuntimeError('Non-cycle source-plane contour in possible hand region.')
                continue
            start=int(ids[0]);order=[start];previous=None;current=start
            while True:
                following=next(v for v in adjacency[current] if v!=previous)
                if following==start:break
                order.append(following);previous,current=current,following
                if len(order)>len(ids)+1:raise RuntimeError('Contour ordering failed.')
            loops.append([p for p in coords[order]])
        return loops

    def cap_walls(self):
        for slot in self.slots:
            start_count=len(self.newfaces);poly=slot['polygon']
            for edge,(a,b) in enumerate(zip(poly,poly[1:]+poly[:1])):
                delta=b-a;length=np.linalg.norm(delta);direction=delta/length
                normal=np.array([-direction[1],0,direction[0]]);offset=normal[[0,2]]@a
                udir=np.array([direction[0],0,direction[1]]);origin=np.array([a[0],0,a[1]])
                loops=self.section_loops(normal,offset,origin,udir,length)
                for loop in loops:
                    q=[np.r_[p] for p in loop]
                    # Restrict the infinite section to the finite cutter side.
                    for n,d in [(udir,udir@origin),(-udir,-udir@origin-length),(np.array([0.,1.,0.]),.34),(np.array([0.,-1.,0.]),-.52)]:q=clip(q,n,d)
                    if polygon_area3(q)<1e-13:continue
                    # Short strips prevent a single animated sidewall triangle
                    # from spanning several finger joints. Every measured joint
                    # station of both neighboring digits is an explicit cut.
                    sign=1 if slot['side']=='L' else -1
                    axis=np.array([float(sign),0,0])
                    for lo,hi in zip(slot['longitudinal_stations'],slot['longitudinal_stations'][1:]):
                        strip=clip(q,axis,lo);strip=clip(strip,-axis,-hi)
                        if polygon_area3(strip)<1e-14:continue
                        positions=np.array(strip);coords=np.column_stack(((positions-origin)@udir,positions[:,1]))
                        indices=[self.add_row(p,normal,slot['uv'],-1) for p in positions]
                        for tri in triangulate_simple(coords):
                            self.newfaces.append([indices[i] for i in tri]);self.newface_source.append(-1)
            self.cap_stats.append({'name':slot['name'],'triangles':len(self.newfaces)-start_count})
            print('Capped',slot['name'],'triangles',len(self.newfaces)-start_count,flush=True)

    def conform_edges(self):
        """Split incidental T-junctions without moving any retained source row."""
        # Canonicalize newly-authored geometric rows by proximity, giving exact
        # original positions precedence. This is restricted to new hand rows.
        p=np.array(self.positions,dtype=np.float32).astype(float)
        unique,first,inv=np.unique(p,axis=0,return_index=True,return_inverse=True)
        tree=cKDTree(unique);parent=np.arange(len(unique))
        def find(x):
            while parent[x]!=x:parent[x]=parent[parent[x]];x=parent[x]
            return x
        for a,b in tree.query_pairs(2.5e-7):
            a=find(a);b=find(b)
            if a==b:continue
            # Avoid coalescing distinct immutable original coordinates.
            if first[a]<self.nbase and first[b]<self.nbase:continue
            if first[a]<=first[b]:parent[b]=a
            else:parent[a]=b
        canonical=np.array([find(i) for i in range(len(unique))]);target=unique[canonical[inv]]
        for i in range(self.nbase,len(p)):
            self.snap_max=max(self.snap_max,float(np.linalg.norm(target[i]-p[i])));self.positions[i]=target[i]
        # The row cache must describe the canonical positions too; otherwise a
        # later interpolation can reintroduce the pre-snap near-duplicate.
        self.geo={};self.rowcache={}
        for i,point in enumerate(self.positions):
            self.geo.setdefault(tuple(np.round(point,7)),point)
            self.rowcache.setdefault((tuple(point),tuple(np.asarray(self.normals[i],np.float32)),tuple(np.asarray(self.uvs[i],np.float32))),i)
        p=np.array(self.positions,float);geo,first=np.unique(p,axis=0,return_index=True);tree=cKDTree(geo)
        tasks=[(self.F[f].tolist(),int(f),True) for f in np.flatnonzero(self.handmask) if int(f) not in self.removed]
        tasks.extend((f,s,False) for f,s in zip(self.newfaces,self.newface_source))
        result=[];sources=[];healed=0
        for face,source,is_original in tasks:
            v=p[face];boundary=[];split=False
            for ia,ib in [(0,1),(1,2),(2,0)]:
                a,b=v[ia],v[ib];d=b-a;length=np.linalg.norm(d)
                boundary.append((face[ia],np.eye(3)[ia]))
                if length<1e-10:continue
                ids=tree.query_ball_point((a+b)/2,length/2+1e-7)
                q=geo[ids];t=((q-a)@d)/(length*length);nearest=a+t[:,None]*d
                good=(t>1e-6)&(t<1-1e-6)&(np.linalg.norm(q-a,axis=1)>2.5e-7)&(np.linalg.norm(q-b,axis=1)>2.5e-7)&(np.linalg.norm(q-nearest,axis=1)<1.01e-7)
                candidates=sorted(zip(t[good],np.array(ids)[good]))
                for fraction,index in candidates:
                    bary=np.eye(3)[ia]*(1-fraction)+np.eye(3)[ib]*fraction
                    normal=bary@np.array([self.normals[i] for i in face]);uv=bary@np.array([self.uvs[i] for i in face])
                    if source>=0:
                        src_bary=bary@np.array([self.bary_in_source(i,source) for i in face])
                        row=self.add_row(geo[index],normal,uv,source,src_bary)
                    else:row=self.add_row(geo[index],normal,uv,-1)
                    boundary.append((row,bary));split=True
            if not split:
                if not is_original:result.append(face);sources.append(source)
                continue
            healed+=1
            if is_original:self.removed.add(source)
            ids=[i for i,b in boundary]
            center=np.mean(p[face],axis=0);normal=np.mean([self.normals[i] for i in face],axis=0);uv=np.mean([self.uvs[i] for i in face],axis=0)
            if source>=0:
                src_bary=np.mean([self.bary_in_source(i,source) for i in face],axis=0)
                middle=self.add_row(center,normal,uv,source,src_bary)
            else:middle=self.add_row(center,normal,uv,-1)
            for a,b in zip(ids,ids[1:]+ids[:1]):result.append([middle,a,b]);sources.append(source)
        self.newfaces=result;self.newface_source=sources
        print('Conforming edge splits:',healed,flush=True)

    def save(self):
        positions=np.array(self.positions,np.float32);normals=np.array(self.normals,np.float32);uvs=np.array(self.uvs,np.float32);newfaces=np.array(self.newfaces,np.int64)
        # Remove only numerically zero-area new faces; no source triangle is
        # silently discarded by this cleanup.
        triangle=positions[newfaces].astype(float);areas=np.linalg.norm(np.cross(triangle[:,1]-triangle[:,0],triangle[:,2]-triangle[:,0]),axis=1)
        keep=areas>1e-13;dropped=int((~keep).sum());newfaces=newfaces[keep];newface_source=np.array(self.newface_source,np.int64)[keep]
        # Two source hand faces have sub-micrometre altitudes. Float32 storage
        # can make their subdivided polygon retrace itself. Cancel only exact
        # opposite new-triangle pairs from the same original face, then restore
        # only a three-edge microscopic patch traceable to one removed source
        # triangle. This is not a general hole-filling fallback.
        microscopic={'opposite_new_triangle_pairs_cancelled':[],'source_surface_patches_restored':[]}
        unique,inv=np.unique(positions,axis=0,return_inverse=True);nf=inv[newfaces]
        _,labels,counts=np.unique(np.sort(nf,axis=1),axis=0,return_inverse=True,return_counts=True);cancel=np.zeros(len(newfaces),bool)
        for group in np.flatnonzero(counts==2):
            ids=np.flatnonzero(labels==group);pts=positions[newfaces[ids]].astype(float);cross=np.cross(pts[:,1]-pts[:,0],pts[:,2]-pts[:,0])
            if newface_source[ids[0]]==newface_source[ids[1]] and np.dot(cross[0],cross[1])<0 and np.linalg.norm(cross[0])<1e-8:
                cancel[ids]=True;microscopic['opposite_new_triangle_pairs_cancelled'].append({'source_face_id':int(newface_source[ids[0]]),'twice_triangle_area':float(np.linalg.norm(cross[0]))})
        newfaces=newfaces[~cancel];newface_source=newface_source[~cancel]
        retained=np.ones(len(self.F),bool);retained[list(self.removed)]=False;faces=np.vstack([self.F[retained],newfaces])
        unique,inv=np.unique(positions,axis=0,return_inverse=True);f=inv[faces]
        oriented=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);edges,labels,counts=np.unique(np.sort(oriented,axis=1),axis=0,return_inverse=True,return_counts=True)
        boundary=edges[counts==1]
        if len(boundary):
            graph=coo_matrix((np.ones(len(boundary)*2),(np.r_[boundary[:,0],boundary[:,1]],np.r_[boundary[:,1],boundary[:,0]])),shape=(len(unique),len(unique)))
            number,components=connected_components(graph,directed=False)
            active=np.unique(boundary)
            for component in np.unique(components[active]):
                nodes=active[components[active]==component];local=boundary[components[boundary[:,0]]==component]
                if len(nodes)!=3 or len(local)!=3:continue
                pts=unique[nodes].astype(float);area=np.linalg.norm(np.cross(pts[1]-pts[0],pts[2]-pts[0]))/2
                if area>1e-8:continue
                candidate=None
                for source in sorted(self.removed):
                    target_ids=self.F[source];target_pos=self.P[target_ids];barys=[]
                    for node in nodes:
                        rows=np.flatnonzero(inv==node);best=None
                        for row in rows:
                            if row<self.nbase:
                                donor_positions=self.P[row:row+1];weights=np.ones(1)
                            elif self.source_faces[row]>=0:
                                donor_positions=self.P[self.F[self.source_faces[row]]];weights=self.bary[row]
                            else:continue
                            mapped=np.zeros(3);valid=True
                            for p0,w in zip(donor_positions,weights):
                                if abs(w)<1e-9:continue
                                matches=np.flatnonzero(np.all(target_pos==p0,axis=1))
                                if not len(matches):valid=False;break
                                mapped[matches[0]]+=w
                            if valid and mapped.min()>-1e-8 and mapped.max()<1+1e-8:
                                residual=np.linalg.norm(mapped@target_pos-unique[node])
                                if residual<2.6e-7 and (best is None or residual<best[0]):best=(residual,mapped)
                        if best is None:break
                        barys.append(best[1])
                    if len(barys)==3:candidate=(source,barys);break
                if candidate is None:continue
                source,barys=candidate
                # Orient the replacement opposite its existing boundary edges.
                existing={(int(a),int(b)) for a,b in oriented}
                order=[0,1,2]
                if (int(nodes[0]),int(nodes[1])) in existing:order=[1,0,2]
                rows=[]
                for k in order:
                    b=barys[k];rows.append(self.add_row(unique[nodes[k]],b@self.N[self.F[source]],b@self.UV[self.F[source]],source,b))
                newfaces=np.vstack([newfaces,rows]);newface_source=np.r_[newface_source,source]
                microscopic['source_surface_patches_restored'].append({'source_face_id':source,'triangle_area':float(area),'positions':pts.tolist(),'barycentric':np.array(barys).tolist()})
        positions=np.array(self.positions,np.float32);normals=np.array(self.normals,np.float32);uvs=np.array(self.uvs,np.float32)
        faces=np.vstack([self.F[retained],newfaces])
        before,_=topology(self.P,self.F);after,details=topology(positions,faces)
        arrays=ROOT/'local_rig/hand_repair_append_arrays_v02.npz'
        np.savez_compressed(arrays,removed_face_ids=np.array(sorted(self.removed),np.int64),new_positions=positions[self.nbase:],new_normals=normals[self.nbase:],new_uvs=uvs[self.nbase:],new_faces=newfaces,new_vertex_source_face_ids=np.array(self.source_faces[self.nbase:],np.int64),new_vertex_barycentric=np.array(self.bary[self.nbase:],np.float64),new_face_source_ids=newface_source,new_face_is_inner_wall=newface_source<0)
        slots=[{'name':s['name'],'polygon_xz':[p.tolist() for p in s['polygon']],'width':s['width'],'rounded_root_center_xz':s['root_center'].tolist(),'axis_xz':s['direction'].tolist(),'uv_sample_original_vertex':s['uv_sample_original_vertex'],'authored_cap_uv':s['uv'].tolist(),'longitudinal_stations':s['longitudinal_stations']} for s in self.slots]
        scope={'source_sha256':EXPECTED,'regions':self.regions,'method':'Explicit local triangle subtraction of six 3mm rounded-root polygonal slots; original rows retained, outer cut intersections barycentrically interpolated, closed inner sidewalls sampled from original brown glove atlas.','notes':['Original source untouched. Geometry parity is intentionally changed at hands only.','Generated hand points may snap by at most the reported numerical residual to close matching intersections.','Caps use authored normals and UV samples from the original texture; this is not unchanged hand texturing.'],'slots':slots}
        scope['method']+=' Revision2 subdivides inner walls at5mm intervals and both neighboring digits\' measured MCP/PIP/DIP/tip stations.'
        (ROOT/'local_rig/hand_repair_scope_v02.json').write_text(json.dumps(scope,indent=2)+'\n')
        status='TOPOLOGY_PASS_PENDING_VISUAL' if all(after[k]==0 for k in ['boundary_edges','nonmanifold_edges','inconsistently_oriented_two_face_edges','degenerate_faces']) else 'TOPOLOGY_FAIL_DO_NOT_USE'
        cap_triangles=positions[newfaces[newface_source<0]]
        cap_span=np.ptp(cap_triangles[:,:,0],axis=1)
        report={'status':status,'source_sha256':EXPECTED,'source_unchanged':hashlib.sha256(self.source.read_bytes()).hexdigest()==EXPECTED,'source_topology':before,'candidate_topology':after,'removed_original_faces':len(self.removed),'retained_original_faces':int(retained.sum()),'appended_rows':len(positions)-self.nbase,'new_triangles':len(newfaces),'numerically_zero_area_new_faces_dropped':dropped,'max_new_point_canonicalization_source_units':self.snap_max,'microscopic_source_sliver_handling':microscopic,'cap_stats':self.cap_stats,'cap_triangle_max_longitudinal_span':float(cap_span.max()),'cap_triangles_exceeding_6mm':int((cap_span>.006).sum()),'arrays':str(arrays.relative_to(ROOT)),'scope':'local_rig/hand_repair_scope_v02.json'}
        (OUT/'build-report.json').write_text(json.dumps(report,indent=2)+'\n')
        unique,edges,counts=details
        bad=counts!=2
        np.savez_compressed(OUT/'edge-incidence-diagnostics.npz',bad_edge_positions=unique[edges[bad]],bad_edge_incidence=counts[bad])
        print(json.dumps(report),flush=True)


def main():
    OUT.mkdir(parents=True,exist_ok=True);r=Repair();r.make_slots();r.cut_outer_faces();r.cap_walls();r.conform_edges();r.save()


if __name__=='__main__':main()
