"""Compute heat weights on exact-position welded geometry, then restore UV rows.

Run: blender -b --python bind_blender.py -- payload_dir
Geometry is never exported from Blender by this script.
"""
import bpy, json, sys, time
from pathlib import Path
import numpy as np
from mathutils import Vector

out=Path(sys.argv[sys.argv.index('--')+1]); rig=json.loads((out/'rig.json').read_text())
data=np.load(out/'bind_mesh.npz'); p=data['positions']; tri=data['triangles']; inv=data['original_to_unique']
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
mesh=bpy.data.meshes.new('welded_source_for_heat_only');mesh.from_pydata(p.tolist(),[],tri.tolist());mesh.update()
obj=bpy.data.objects.new('CharacterHeatCopy',mesh);bpy.context.collection.objects.link(obj)
arm_data=bpy.data.armatures.new('FittedSkeleton');arm=bpy.data.objects.new('FittedSkeleton',arm_data);bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active=arm;arm.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
for j in rig['joints']:
    b=arm_data.edit_bones.new(j['name']);b.head=Vector(j['rest_translation']);b.tail=Vector(j['bone_tail']);b.use_deform=j['deform']
    if j['parent'] is not None:b.parent=arm_data.edit_bones[rig['joints'][j['parent']]['name']]
bpy.ops.object.mode_set(mode='OBJECT');bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);arm.select_set(True);bpy.context.view_layer.objects.active=arm
started=time.time();bpy.ops.object.parent_set(type='ARMATURE_AUTO')
weights=np.zeros((len(p),len(rig['joints'])),np.float64);names={j['name']:i for i,j in enumerate(rig['joints'])}
groups={v.index:names[v.name] for v in obj.vertex_groups if v.name in names}
for v in mesh.vertices:
    for g in v.groups:
        if g.group in groups:weights[v.index,groups[g.group]]=g.weight
total=weights.sum(1);missing=np.flatnonzero(total<1e-9)
if len(missing):
    np.savez_compressed(out/'heat_failure.npz',missing=missing,positions=p[missing],weights=weights)
    raise RuntimeError(f'Heat weighting left {len(missing)} vertices unbound; needs repair, not a silent fallback.')
np.savez_compressed(out/'heat_weights_dense.npz',weights=weights,positions=p,original_to_unique=inv)
indices=np.argsort(weights,axis=1)[:,-4:][:,::-1];w=np.take_along_axis(weights,indices,axis=1);w/=w.sum(1,keepdims=True)
safe=np.maximum(inv,0);full_indices=indices[safe].astype(np.uint16);full_w=w[safe].astype(np.float32)
unused=inv<0;full_indices[unused]=names['Hips'];full_w[unused]=[1,0,0,0]
np.savez_compressed(out/'weights.npz',joints=full_indices,weights=full_w)
report={'method':'Blender automatic heat on referenced exact-coincidence welded source; top four weights normalized; UV/normals preserved in separate exporter','seconds':time.time()-started,'source_sha256':rig['source_sha256'],'source_vertices':len(inv),'unique_referenced_vertices':len(p),'unreferenced_accessor_rows_assigned_hips':int(unused.sum()),'unbound_referenced_vertices':len(missing),'max_discarded_weight':float(np.max(1-np.take_along_axis(weights,indices,axis=1).sum(1)/total)),'bone_weight_coverage':{j['name']:int(np.count_nonzero(weights[:,i]>.01)) for i,j in enumerate(rig['joints']) if j['deform']}}
(out/'bind-report.json').write_text(json.dumps(report,indent=2)+'\n');bpy.ops.wm.save_as_mainfile(filepath=str(out/'heat_binding.blend'));print(json.dumps(report))
