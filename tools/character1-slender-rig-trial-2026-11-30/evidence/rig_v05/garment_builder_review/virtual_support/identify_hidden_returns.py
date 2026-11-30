"""Blender read-only BVH test for proximal returns covered by the source coat."""
from pathlib import Path
import json
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT=Path(__file__).resolve().parent
ROOT=OUT.parents[3]
bind=np.load(ROOT/'local_rig/repaired_rig_v03_correctives/bind_mesh.npz')
mask=np.load(ROOT/'evidence/garment_fit/garment-mask-v01.npz')
p=bind['positions'];tri=bind['triangles'];control=mask['control_weight']
tree=BVHTree.FromPolygons(p.tolist(),tri.tolist(),all_triangles=True,epsilon=0)
candidates=np.flatnonzero((np.abs(p[:,0])<.30)&(p[:,1]>-.18)&(p[:,1]<.13)&(np.abs(p[:,2])<.25)&(control==0))
hidden=np.zeros(len(p),bool);hit_face=np.full(len(p),-1,np.int64);hit_distance=np.zeros(len(p))
for i in candidates:
    direction=np.array([float(p[i,0])/.25**2,0,float(p[i,2])/.18**2]);length=np.linalg.norm(direction)
    if length<1e-9:continue
    direction/=length
    point,normal,face,distance=tree.ray_cast(Vector((p[i].astype(float)+direction*.0001).tolist()),Vector(direction.tolist()),.7)
    if face is not None and distance>.003 and control[tri[face]].max()>.15:
        hidden[i]=True;hit_face[i]=face;hit_distance[i]=distance
np.savez_compressed(OUT/'hidden_return_visibility.npz',positions=p,hidden=hidden,hit_face=hit_face,hit_distance=hit_distance)
(OUT/'hidden_return_visibility.json').write_text(json.dumps({'method':'Outward horizontal elliptical-radial ray from each zero-mask proximal surface vertex; first hit must be >3mm away and on a triangle with coat control >.15.','tested':len(candidates),'hidden_vertices':int(hidden.sum()),'bounds':[p[hidden].min(0).tolist(),p[hidden].max(0).tolist()],'limits':'Occluded along the outward radial ray at source rest, not a claim of invisibility from every oblique or underside camera. No geometry or weights edited.'},indent=2)+'\n')
print('SOURCE_RETURN_VISIBILITY',len(candidates),int(hidden.sum()),flush=True)
