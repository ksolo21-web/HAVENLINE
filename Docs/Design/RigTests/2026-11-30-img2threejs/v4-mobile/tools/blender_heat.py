"""Blender 4.2 LTS (free, no account) bone-heat ('Automatic Weights') rebind of the mobile mesh on the SAME 66-bone
skeleton. Run: blender -b --python blender_heat.py -- in.glb out.npz
Exports per-vertex positions (glTF axes, mesh-local) and the heat weights per bone name. Coincident vertices are merged
first (UV-seam splits would otherwise be solved as separate islands and tear)."""
import bpy, bmesh, sys, numpy as np
argv=sys.argv[sys.argv.index('--')+1:]; inp,out=argv[0],argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=inp)
arm=[o for o in bpy.context.scene.objects if o.type=='ARMATURE'][0]
me=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
# drop existing skinning
for md in list(me.modifiers): me.modifiers.remove(md)
me.vertex_groups.clear()
mw=me.matrix_world.copy(); me.parent=None; me.matrix_world=mw
bm=bmesh.new(); bm.from_mesh(me.data); n0=len(bm.verts)
bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6); bm.to_mesh(me.data); n1=len(me.data.vertices); bm.free()
bpy.ops.object.select_all(action='DESELECT'); me.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active=arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
names=[g.name for g in me.vertex_groups]
Wm=np.zeros((n1,len(names)),np.float32)
for v in me.data.vertices:
    for g in v.groups: Wm[v.index,g.group]=g.weight
co=np.array([(mw@v.co)[:] for v in me.data.vertices])
co_gltf=np.c_[co[:,0],co[:,2],-co[:,1]]
np.savez(out,co=co_gltf,W=Wm,names=np.array(names),n_before_merge=n0,n_after_merge=n1,unweighted=int((Wm.sum(1)==0).sum()))
print('HEAT_DONE',n0,n1,len(names),'unweighted',int((Wm.sum(1)==0).sum()))
