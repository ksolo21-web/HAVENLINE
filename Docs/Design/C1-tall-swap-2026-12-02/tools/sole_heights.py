import bpy, sys
a = sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=a[0], bone_heuristic='BLENDER')
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]; me = [o for o in bpy.data.objects if o.type == 'MESH' and o.vertex_groups][0]
for tr in arm.animation_data.nla_tracks: tr.mute = True
for act in bpy.data.actions:
    arm.animation_data.action = act
    f0, f1 = [int(x) for x in act.frame_range]
    L = []; R = []
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
        dg = bpy.context.evaluated_depsgraph_get(); ev = me.evaluated_get(dg); m = ev.to_mesh()
        zl = min((me.matrix_world @ v.co).z for v in m.vertices if (me.matrix_world @ v.co).x > 0.03)
        zr = min((me.matrix_world @ v.co).z for v in m.vertices if (me.matrix_world @ v.co).x < -0.03)
        L.append(zl); R.append(zr); ev.to_mesh_clear()
    print(act.name, 'frames', f0, f1, 'L min/max %.4f %.4f  R min/max %.4f %.4f' % (min(L), max(L), min(R), max(R)))
