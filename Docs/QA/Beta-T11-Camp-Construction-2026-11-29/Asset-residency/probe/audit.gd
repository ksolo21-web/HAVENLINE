extends SceneTree
const MARK := "HAVENLINE-T11-ASSET-AUDIT-ONLY"
const SHA := {"starter":"78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151","final":"3321c9829bd4b4acf1425b36abdc3415295136c6a497c3bcb0a4125ff44620d8","phase":"0e899988cbbd58f733f036b40c88a54590eb9f0cc4ac67633a3df198e9b1bb1f"}
var paths:Dictionary = {}
var points:Array[Dictionary] = []
var imports:Array[Dictionary] = []
var audits:Dictionary = {}
var held:Dictionary = {}
var dropped:Array[Dictionary] = []

func _initialize() -> void:
	go.call_deferred()

func rss() -> int:
	var out:Array=[]
	if OS.execute("/bin/cat",["/proc/%d/status"%OS.get_process_id()],out)!=0 or out.is_empty():return -1
	for line:String in str(out[0]).split("\n"):
		if line.begins_with("VmRSS:"):
			return int(line.trim_prefix("VmRSS:").strip_edges().get_slice(" ",0))
	return -1

func settle() -> void:
	for _i in 4:await process_frame

func snap(label:String) -> void:
	points.append({"point":label,"rss_kib":rss(),"live_assets":held.keys(),"objects":Performance.get_monitor(Performance.OBJECT_COUNT),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)})

func ingest(role:String) -> bool:
	var before:int=Time.get_ticks_usec()
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	var result:=doc.append_from_file(paths[role],state)
	var parsed:int=Time.get_ticks_usec()
	if result!=OK:return false
	var scene:Node3D=doc.generate_scene(state) as Node3D
	if scene==null:return false
	var generated:int=Time.get_ticks_usec()
	root.add_child(scene)
	var entered:int=Time.get_ticks_usec()
	held[role]=scene
	imports.append({"role":role,"parse_ms":(parsed-before)/1000.,"generate_ms":(generated-parsed)/1000.,"attach_ms":(entered-generated)/1000.,"total_ms":(entered-before)/1000.,"preexisting_roles":held.keys().filter(func(v:String)->bool:return v!=role),"rss_immediately_kib":rss()})
	return true

func validate_geom(role:String)->void:
	var holder:Node3D=held[role]
	var tris:=0
	var surfaces:=0
	var vertices:=0
	var meshes:=holder.find_children("*","MeshInstance3D",true,false)
	for n:Node in meshes:
		var inst:=n as MeshInstance3D
		for s:int in inst.mesh.get_surface_count():
			surfaces+=1
			if inst.mesh is ArrayMesh:
				var array:=inst.mesh as ArrayMesh
				var idx:=array.surface_get_array_index_len(s)
				var verts:=array.surface_get_array_len(s)
				tris+=int((idx if idx>0 else verts)/3.0)
				vertices+=verts
	audits[role]={"triangles":tris,"nodes":meshes.size(),"surfaces":surfaces,"vertices":vertices}

func tracked_resources(node:Node3D)->Dictionary:
	var refs:Dictionary={}
	for n:Node in node.find_children("*","MeshInstance3D",true,false):
		var inst:=n as MeshInstance3D
		var mesh:=inst.mesh
		refs["mesh:"+str(mesh.get_instance_id())]=weakref(mesh)
		for slot:int in mesh.get_surface_count():
			var mat:=inst.get_active_material(slot) as StandardMaterial3D
			if mat==null:continue
			refs["material:"+str(mat.get_instance_id())]=weakref(mat)
			for name:String in ["albedo_texture","normal_texture","roughness_texture","metallic_texture","ao_texture","emission_texture"]:
				var tex:=mat.get(name) as Texture2D
				if tex!=null:refs["texture:"+str(tex.get_instance_id())]=weakref(tex)
	return refs

func release(role:String) -> void:
	var node:Node3D=held[role]
	var obj:WeakRef=weakref(node)
	var refs:=tracked_resources(node)
	held.erase(role)
	node.free()
	await settle()
	var live:Array[String]=[]
	for key:String in refs:
		if refs[key].get_ref()!=null:live.append(key)
	dropped.append({"role":role,"scene_dead":obj.get_ref()==null,"checked_resource_refs":refs.size(),"remaining_resource_refs":live})

func go() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=5 or DisplayServer.get_name()!="headless" or FileAccess.get_file_as_string(args[0]).strip_edges()!=MARK:
		quit(2)
		return
	var mode:String=args[1]
	if not mode in ["idle","starter","phase","final","overlap","retire"]:
		quit(2)
		return
	paths={"starter":args[2],"final":args[3],"phase":args[4]}
	# Validate only in the Python parent, once before collection: rehashing
	# binaries in child would warm OS cache and alter its startup high-water.
	for k:String in SHA:
		if not FileAccess.file_exists(paths[k]):quit(2);return
	await settle()
	snap("baseline")
	var order:Array[String]=[]
	match mode:
		"starter","phase","final":order=[mode]
		"overlap","retire":order=["phase","final"]
	for role:String in order:
		if not ingest(role):quit(3);return
		await settle()
		snap(role+"_resident")
		validate_geom(role)
		if role=="phase" and mode=="retire":
			await release(role)
			snap("phase_dropped_before_final")
	if mode=="overlap":
		await release("phase")
		snap("phase_dropped_after_final")
	for role:String in held.keys():
		await release(role)
	snap("all_released")
	print("T11_RESIDENCY "+JSON.stringify({"mode":mode,"snapshots":points,"imports":imports,"geometry":audits,"releases":dropped}))
	quit(0 if dropped.all(func(row:Dictionary)->bool:return row.scene_dead and row.remaining_resource_refs.is_empty()) else 4)
