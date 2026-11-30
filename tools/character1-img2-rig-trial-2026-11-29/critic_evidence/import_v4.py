import bpy, sys, pathlib, json, hashlib
p=pathlib.Path(sys.argv[sys.argv.index('--')+1])
out=pathlib.Path(sys.argv[sys.argv.index('--')+2])
bpy.ops.wm.read_factory_settings(use_empty=True)
status=bpy.ops.import_scene.gltf(filepath=str(p))
data={'candidate':{'path':str(p.resolve()),'sha256':hashlib.sha256(p.read_bytes()).hexdigest()},'blender_version':bpy.app.version_string,'operator_status':sorted(status),'armatures':[],'meshes':[],'actions':[]}
for o in bpy.data.objects:
 if o.type=='ARMATURE':data['armatures'].append({'name':o.name,'bone_count':len(o.data.bones),'bones':[b.name for b in o.data.bones]})
 if o.type=='MESH' and o.data.materials:data['meshes'].append({'name':o.name,'vertices':len(o.data.vertices),'polygons':len(o.data.polygons),'materials':[x.name for x in o.data.materials],'skin_modifiers':[x.type for x in o.modifiers]})
for a in bpy.data.actions:data['actions'].append({'name':a.name,'frame_range':list(a.frame_range),'fcurves':len(a.fcurves)})
out.write_text(json.dumps(data,indent=2))
print(json.dumps(data))
