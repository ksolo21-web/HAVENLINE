"""Read-only Blender source/candidate views; does not write the model.

Example:
blender -b --python render_preflight.py -- MODEL.glb OUTPUT
Optional closeup center is in imported Blender world coordinates (Z up):
  --focus X Y Z --span S --label left-hand
View names encode actual camera axes until front direction is visually confirmed.
"""
import bpy, sys, pathlib, argparse, hashlib, json, math
from mathutils import Vector

parser=argparse.ArgumentParser()
parser.add_argument('model',type=pathlib.Path)
parser.add_argument('output',type=pathlib.Path)
parser.add_argument('--focus',type=float,nargs=3)
parser.add_argument('--span',type=float)
parser.add_argument('--label',default='source-rest')
parser.add_argument('--resolution',type=int,default=720)
parser.add_argument('--view-angles',type=float,nargs='+')
parser.add_argument('--elevation',type=float,default=3.4)
parser.add_argument('--no-floor',action='store_true')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
model=args.model.resolve(); output=args.output.resolve();output.mkdir(parents=True,exist_ok=True)
before=hashlib.sha256(model.read_bytes()).hexdigest()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(model))
imported=list(bpy.data.objects)
armatures=[o for o in imported if o.type=='ARMATURE']
for o in armatures:o.data.pose_position='REST'
bpy.context.view_layer.update()
visible_meshes=[o for o in imported if o.type=='MESH' and not o.hide_render and not o.hide_get()]
if not visible_meshes:raise RuntimeError('No visible imported mesh; cannot invent an inspection.')
dg=bpy.context.evaluated_depsgraph_get()
points=[]
for obj in visible_meshes:
    evaluated=obj.evaluated_get(dg)
    mesh=evaluated.to_mesh()
    points.extend(evaluated.matrix_world @ v.co for v in mesh.vertices)
    evaluated.to_mesh_clear()
lo=Vector(tuple(min(p[i] for p in points) for i in range(3)))
hi=Vector(tuple(max(p[i] for p in points) for i in range(3)))
center=Vector(args.focus) if args.focus else (lo+hi)/2
height=hi.z-lo.z
span=args.span if args.span else max(hi.x-lo.x,hi.y-lo.y,height)*1.2
if span<=0:raise RuntimeError('Invalid source dimensions')
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=True
scene.render.resolution_x=args.resolution;scene.render.resolution_y=args.resolution;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.world=bpy.data.worlds.new('ReviewWorld');scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.20,.24,.32,1)
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.45
scene.view_settings.view_transform='AgX'

def area(name,location,power,size):
    data=bpy.data.lights.new(name,'AREA');data.energy=power;data.shape='DISK';data.size=size
    obj=bpy.data.objects.new(name,data);scene.collection.objects.link(obj);obj.location=location
    obj.rotation_euler=(center-obj.location).to_track_quat('-Z','Y').to_euler()

light_scale=max(height,span)
area('ReviewKey',center+Vector((2,-3,4))*light_scale,600*light_scale**2,2*light_scale)
area('ReviewFill',center+Vector((-3,-1,2))*light_scale,300*light_scale**2,2*light_scale)
area('ReviewRim',center+Vector((1,3,3))*light_scale,500*light_scale**2,2*light_scale)
if not args.no_floor:
    bpy.ops.mesh.primitive_plane_add(size=8*max(height,span),location=((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z))
    floor=bpy.context.object;floor.name='ReviewOnly_SourceRestMinimum_Plane'
    mat=bpy.data.materials.new('ReviewOnly_Floor');mat.diffuse_color=(.12,.15,.20,1);floor.data.materials.append(mat)
camera_data=bpy.data.cameras.new('ReviewCamera');camera=bpy.data.objects.new('ReviewCamera',camera_data);scene.collection.objects.link(camera);scene.camera=camera
camera_data.type='ORTHO';camera_data.ortho_scale=span;camera_data.clip_start=max(span/1000,.000001);camera_data.clip_end=span*100
views=[('gltf_plus_z',0),('gltf_minus_z',180),('gltf_plus_x',90),('gltf_minus_x',-90),('gltf_plus_x_plus_z',40),('gltf_plus_x_minus_z',140)]
if args.view_angles is not None:views=[(f'az{angle:g}_el{args.elevation:g}',angle) for angle in args.view_angles]
files=[]
for name,degrees in views:
    a=math.radians(degrees)
    el=math.radians(args.elevation)
    camera.location=center+Vector((math.sin(a)*math.cos(el),-math.cos(a)*math.cos(el),math.sin(el)))*span*4
    camera.rotation_euler=(center-camera.location).to_track_quat('-Z','Y').to_euler()
    p=output/f'{args.label}_{name}.png';scene.render.filepath=str(p)
    bpy.ops.render.render(write_still=True);files.append({'view':name,'path':str(p)})
manifest={
 'model':{'path':str(model),'sha256':before},'label':args.label,
 'capture_mode':'Actual Blender imported rest/bind geometry, without source mutation',
 'blender_version':bpy.app.version_string,'renderer':'Cycles CPU 16 samples; native imported materials and images',
 'coordinate_note':'Imported Blender Z-up. glTF +Z camera is Blender -Y. Camera axis labels are not a front-identity assertion.',
 'world_bounds':[list(lo),list(hi)],'review_floor_z':lo.z,
 'floor_scope':'Plane at source rest minimum is for rest context only; not a motion-contact approval or export translation.',
 'camera_focus':list(center),'camera_span':span,
 'meshes':[{'object':o.name,'vertices':len(o.data.vertices),'polygons':len(o.data.polygons),'materials':[m.name if m else None for m in o.data.materials]} for o in visible_meshes],
 'armatures':[{'object':o.name,'joints':[b.name for b in o.data.bones]} for o in armatures],
 'actions':[{'name':a.name,'range_frames':list(a.frame_range)} for a in bpy.data.actions],
 'views':files,
 'source_hash_unchanged':hashlib.sha256(model.read_bytes()).hexdigest()==before
}
if not manifest['source_hash_unchanged']:raise RuntimeError('Source identity changed during read-only review')
(output/'manifest.json').write_text(json.dumps(manifest,indent=2))
print(json.dumps(manifest,indent=2))
