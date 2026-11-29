import bpy, json, sys
from pathlib import Path
from mathutils import Vector
src, out = sys.argv[sys.argv.index('--')+1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
objects=[o for o in bpy.context.scene.objects if o.type=="MESH"]
assert len(objects)==1, "expected a single source mesh"
o=objects[0]
def stats():
    o.data.calc_loop_triangles()
    pts=[o.matrix_world @ v.co for v in o.data.vertices]
    return dict(triangles=len(o.data.loop_triangles), vertices=len(pts), uv_layers=len(o.data.uv_layers), materials=len(o.data.materials),
        bounds=[[f(p[i] for p in pts) for i in range(3)] for f in (min,max)])
before=stats()
bpy.context.view_layer.objects.active=o
mod=o.modifiers.new("Game mesh reduction","DECIMATE")
mod.decimate_type='COLLAPSE'
mod.ratio=108000/before['triangles']
mod.use_collapse_triangulate=True
bpy.ops.object.modifier_apply(modifier=mod.name)
after=stats()
assert 107000 <= after['triangles'] <= 108000 and after['uv_layers']==before['uv_layers'] and after['materials']==before['materials']
dest=Path(out)/'Havenline-T11-Starter-Shelter-Game.glb'
bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',export_animations=False,export_cameras=False,export_lights=False,export_image_format='AUTO')
(Path(out)/'reduction.json').write_text(json.dumps(dict(source=before,game=after),indent=2)+'\n')
