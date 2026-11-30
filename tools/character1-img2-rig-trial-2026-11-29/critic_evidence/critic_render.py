import bpy, math, json, sys, pathlib, hashlib, time
from mathutils import Vector
args=sys.argv[sys.argv.index('--')+1:]
asset=pathlib.Path(args[0]).resolve()
out=pathlib.Path(args[1]).resolve();out.mkdir(parents=True,exist_ok=True)
mode=args[2] if len(args)>2 else 'rest'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(asset))
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=16
scene.cycles.use_denoising=False
scene.render.resolution_x=768;scene.render.resolution_y=768;scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False
scene.world=bpy.data.worlds.new('ReviewWorld');scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.16,.19,.24,1)
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.45
scene.view_settings.view_transform='Standard'
scene.view_settings.look='Medium High Contrast' if 'Medium High Contrast' in [] else 'None'
meshes=[o for o in scene.objects if o.type=='MESH' and not o.hide_render and len(o.data.materials)>0]
armatures=[o for o in scene.objects if o.type=='ARMATURE']
for o in armatures:
    if o.animation_data:
        o.animation_data.action=None
        for t in o.animation_data.nla_tracks:t.mute=True
    o.data.pose_position='REST'
bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get()
coords=[]
for o in meshes:
    ev=o.evaluated_get(deps);me=ev.to_mesh()
    coords.extend(ev.matrix_world@v.co for v in me.vertices)
    ev.to_mesh_clear()
lo=Vector(tuple(min(c[i] for c in coords) for i in range(3)))
hi=Vector(tuple(max(c[i] for c in coords) for i in range(3)))
center=(lo+hi)/2;h=hi.z-lo.z
mesh_manifest=[]
for o in meshes:
    mesh_manifest.append({'name':o.name,'vertices':len(o.data.vertices),'polygons':len(o.data.polygons),'materials':[m.name if m else None for m in o.data.materials]})
manifest={'asset':str(asset),'sha256':hashlib.sha256(asset.read_bytes()).hexdigest(),'bounds':[list(lo),list(hi)],'height':h,'mesh':mesh_manifest,'armatures':[{'name':o.name,'bones':[b.name for b in o.data.bones]} for o in armatures],'actions':[{'name':a.name,'range':list(a.frame_range)} for a in bpy.data.actions],'renderer':'Blender '+bpy.app.version_string+' Cycles 16 samples','frames':[]}
floor_mat=bpy.data.materials.new('floor');floor_mat.diffuse_color=(.12,.15,.20,1);floor_mat.use_nodes=True
floor_mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.12,.15,.20,1)
floor_mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.85
bpy.ops.mesh.primitive_plane_add(size=h*12,location=(center.x,center.y,lo.z-.003))
floor=bpy.context.object;floor.name='REVIEW_GROUND';floor.data.materials.append(floor_mat)
def area(name,xyz,power,size):
    d=bpy.data.lights.new(name,'AREA');o=bpy.data.objects.new(name,d);scene.collection.objects.link(o);o.location=xyz;d.energy=power;d.shape='DISK';d.size=size;o.rotation_euler=(center-o.location).to_track_quat('-Z','Y').to_euler()
area('Key',(h*2,-h*3,h*4),800,h*3)
area('Fill',(-h*2,-h,h*2),500,h*3)
area('Rim',(0,h*3,h*3),700,h*2)
cam_data=bpy.data.cameras.new('ReviewCamera');cam=bpy.data.objects.new('ReviewCamera',cam_data);scene.collection.objects.link(cam);scene.camera=cam
cam_data.type='ORTHO';cam_data.ortho_scale=h*1.16;cam_data.lens=55
views={'front':(0,-1,.07),'back':(0,1,.07),'left':(1,0,.07),'right':(-1,0,.07),'front_three_quarter':(.75,-1,.12),'rear_three_quarter':(-.75,1,.12)}
def render_view(name,v,target=None,scale=None,tag='rest'):
    tar=target or center
    cam.location=tar+Vector(v).normalized()*h*4
    cam.rotation_euler=(tar-cam.location).to_track_quat('-Z','Y').to_euler()
    cam_data.ortho_scale=scale or h*1.16
    fn=out/(tag+'_'+name+'.png');scene.render.filepath=str(fn);bpy.ops.render.render(write_still=True)
    manifest['frames'].append({'path':str(fn),'view':name,'tag':tag,'frame':scene.frame_current,'camera':list(cam.location),'target':list(tar)})
if mode=='rest':
    for name,v in views.items():render_view(name,v)
    for name in ['front','back','left','right']:render_view('legs_'+name,views[name],Vector((center.x,center.y,lo.z+h*.23)),h*.55)
elif mode=='pose':
    t=float(args[3]) if len(args)>3 else 0
    for o in armatures:
        o.data.pose_position='POSE'
        if not o.animation_data:o.animation_data_create()
        if bpy.data.actions:o.animation_data.action=bpy.data.actions[0]
    action=bpy.data.actions[0]
    frame=float(action.frame_range[0])+t*scene.render.fps/scene.render.fps_base
    scene.frame_set(int(frame),subframe=frame-int(frame));bpy.context.view_layer.update()
    for name in ['front','right','left']:
        render_view(name,views[name],tag=f'pose_{t:.3f}')
    for name in ['front','back','left','right']:
        render_view('legs_'+name,views[name],Vector((center.x,center.y,lo.z+h*.28)),h*.78,tag=f'pose_{t:.3f}')
(out/'manifest.json').write_text(json.dumps(manifest,indent=2))
print('CRITIC_MANIFEST '+str(out/'manifest.json'))
