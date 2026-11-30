"""Blender Eevee inspection of the actual GLB and imported animation actions."""
import bpy,json,sys,hashlib,math
from pathlib import Path
from mathutils import Vector

source=Path(sys.argv[sys.argv.index('--')+1]).resolve();out=Path(sys.argv[sys.argv.index('--')+2]).resolve();out.mkdir(parents=True,exist_ok=True)
sha=hashlib.sha256(source.read_bytes()).hexdigest();bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);bpy.ops.import_scene.gltf(filepath=str(source))
arm=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE');mesh=next(o for o in bpy.context.scene.objects if o.type=='MESH');scene=bpy.context.scene
for track in arm.animation_data.nla_tracks:track.mute=True
arm.data.pose_position='POSE';scene.render.engine='BLENDER_EEVEE_NEXT';scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG'
scene.view_settings.view_transform='Standard';scene.world.use_nodes=True;bg=scene.world.node_tree.nodes.get('Background');bg.inputs['Color'].default_value=(.07,.09,.13,1);bg.inputs['Strength'].default_value=.6
height=1.901645;center=Vector((0,0,-.02))
for name,offset,energy in [('Key',(-2,-3,3),1200),('Fill',(3,-1,1.5),700),('Rim',(0,3,2.5),1100)]:
    data=bpy.data.lights.new(name,'AREA');data.energy=energy*height*height/4;data.shape='DISK';data.size=height*2.5;obj=bpy.data.objects.new(name,data);scene.collection.objects.link(obj);obj.location=center+Vector(offset)*height;obj.rotation_euler=(center-obj.location).to_track_quat('-Z','Y').to_euler()
camdata=bpy.data.cameras.new('ReviewCamera');cam=bpy.data.objects.new('ReviewCamera',camdata);scene.collection.objects.link(cam);camdata.type='ORTHO';scene.camera=cam
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.9519140124320984));plane=bpy.context.object;plane.name='ReviewFloor_OriginalSourceY';mat=bpy.data.materials.new('ReviewGround');mat.diffuse_color=(.075,.09,.12,1);mat.use_nodes=True;mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.075,.09,.12,1);mat.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.8;plane.data.materials.append(mat)
manifest={'candidate_sha256':sha,'renderer':bpy.app.version_string+' Eevee, actual imported source PBR materials and animation','fps':scene.render.fps,'bones':len(arm.data.bones),'mesh_vertices':len(mesh.data.vertices),'mesh_polygons':len(mesh.data.polygons),'actions':[a.name for a in bpy.data.actions],'views':[],'floor_gltf_y':-.9519140124320984}
def capture(name,clip,t,angle,target,span,el=5):
    arm.animation_data.action=next(a for a in bpy.data.actions if a.name==clip+'_OfflineRigRoot');frame=t*scene.render.fps;scene.frame_set(math.floor(frame),subframe=frame%1);bpy.context.view_layer.update()
    x,y,z=target;target=Vector((x,-z,y));az=math.radians(angle);e=math.radians(el);direction=Vector((math.sin(az)*math.cos(e),-math.cos(az)*math.cos(e),math.sin(e)));cam.location=target+direction*height*4;cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler();camdata.ortho_scale=span;scene.render.resolution_x=800;scene.render.resolution_y=960 if span>1 else 800
    path=out/(name+'.png');scene.render.filepath=str(path);bpy.ops.render.render(write_still=True);manifest['views'].append({'file':path.name,'clip':clip,'seconds':t,'angle':angle,'elevation':el,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()});(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');print(json.dumps({'rendered':name}),flush=True)
for clip,t in [('Walk',.30),('Run',.20)]:
    for angle in [0,35,90,145]:capture(clip+'_'+str(angle),clip,t,angle,[0,-.02,0],2.2)
for side,sg in [('L',1),('R',-1)]:
    for title,el in [('palm',-80),('back',80),('edge',0)]:capture(side+'_grip_'+title,'HandRanges',2.7,0,[sg*.755,.43,0],.35,el)
assert hashlib.sha256(source.read_bytes()).hexdigest()==sha
manifest['source_unchanged']=True;(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
