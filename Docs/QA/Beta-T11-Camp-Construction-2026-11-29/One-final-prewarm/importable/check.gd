extends SceneTree
const C:=preload("res://one_final.gd")
const FINAL:="res://reinforced.glb"
const PHASE:="res://phase.glb"
const MARK:="HAVENLINE-T11-PREWARM-DISPOSABLE"
var checks:Dictionary={}
var info:Dictionary={}
var controller:C
var anchor:Node3D

func _initialize()->void:
	main.call_deferred()

func assertion(label:String, value:bool)->void:
	checks[label]=value

func digest(data:PackedByteArray)->String:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	return hash.finish().hex_encode()

func store(path:String, data:PackedByteArray)->void:
	var out:=FileAccess.open(path,FileAccess.WRITE)
	if out!=null:out.store_buffer(data)

func texture_samples(tex:Texture2D)->Array:
	var im:=tex.get_image()
	if im==null or im.is_empty():return []
	if im.is_compressed() and im.decompress()!=OK:return []
	var result:Array=[]
	for y:int in range(1,16):
		for x:int in range(1,16):
			var c:=im.get_pixel(im.get_width()*x/16,im.get_height()*y/16)
			result.append_array([c.r,c.g,c.b,c.a])
	return result

func identity(node:Node3D, outdir:String="")->Array:
	var sig:Array=[]
	for x:Node in node.find_children("*","MeshInstance3D",true,false):
		var mesh_node:=x as MeshInstance3D
		var mesh:=mesh_node.mesh
		for j:int in mesh.get_surface_count():
			var arrays:Array=mesh.surface_get_arrays(j)
			var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var ix:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
			var mat:=mesh_node.get_active_material(j) as StandardMaterial3D
			var maps:Dictionary={}
			var pixels:Dictionary={}
			for key:String in ["albedo_texture","normal_texture","roughness_texture","metallic_texture","ao_texture","emission_texture"]:
				var tx:=mat.get(key) as Texture2D if mat else null
				if tx!=null:
					maps[key]=str(tx.get_size())
					if not outdir.is_empty():pixels[key]=texture_samples(tx)
			var prefix:=str(sig.size())
			if not outdir.is_empty():
				var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
				store(outdir.path_join(prefix+".pos"),v.to_byte_array())
				store(outdir.path_join(prefix+".norm"),normals.to_byte_array())
				store(outdir.path_join(prefix+".uv"),uv.to_byte_array())
				store(outdir.path_join(prefix+".ind"),ix.to_byte_array())
			sig.append({"id":prefix,"pixels":pixels,"triangle_count":int((ix.size() if not ix.is_empty() else v.size())/3.0),"v":digest(v.to_byte_array()),"i":digest(ix.to_byte_array()),"uv":digest(uv.to_byte_array()),"material":str(mat.albedo_color) if mat else "none","roughness":mat.roughness if mat else -1.0,"metallic":mat.metallic if mat else -1.0,"maps":maps,"relative":str(node.global_transform.affine_inverse()*mesh_node.global_transform)})
	sig.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.v<b.v)
	return sig

func oracle()->Node3D:
	var d:=GLTFDocument.new()
	var s:=GLTFState.new()
	if d.append_from_file(ProjectSettings.globalize_path(FINAL),s)!=OK:return null
	return d.generate_scene(s) as Node3D

func empty()->bool:
	var interim_live:bool=controller.interim!=null and controller.interim.is_visible_in_tree()
	var final_live:bool=controller.final!=null and controller.final.is_visible_in_tree()
	return not (interim_live or final_live)

func main()->void:
	var a:=OS.get_cmdline_user_args()
	if a.size()!=2 or FileAccess.get_file_as_string(a[0]).strip_edges()!=MARK or DisplayServer.get_name()!="headless":
		quit(2);return
	var mode:String=a[1]
	anchor=Node3D.new()
	root.add_child(anchor)
	var phase_pack:=ResourceLoader.load(PHASE,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if phase_pack==null:quit(3);return
	var station:=phase_pack.instantiate() as Node3D
	phase_pack=null
	if station==null:quit(3);return
	controller=C.new()
	controller.configure(anchor,station)
	assertion("authored intermediate loaded as a real packed scene",station.find_children("*","MeshInstance3D",true,false).size()==2)
	assertion("both cache paths cold before request",not ResourceLoader.has_cached(FINAL) and not ResourceLoader.has_cached(PHASE))
	info["deps"]=ResourceLoader.get_dependencies(FINAL)
	if mode=="cold":
		assertion("receipt reveals the authored stand immediately",controller.confirm(1) and not empty())
		var t:=Time.get_ticks_usec()
		var scene:=ResourceLoader.load(FINAL,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
		info["packed_load_usec"]=Time.get_ticks_usec()-t
		var instantiate_started:=Time.get_ticks_usec()
		assertion("cold packed scene loads",scene!=null)
		if scene==null:quit(3);return
		var finished:=scene.instantiate() as Node3D
		anchor.add_child(finished)
		info["cold_confirm_to_mount_usec"]=Time.get_ticks_usec()-t
		info["cold_instantiate_mount_usec"]=Time.get_ticks_usec()-instantiate_started
		controller.final=finished
		scene=null
		station.free()
		controller.interim=null
		if finished==null:quit(3);return
	elif mode in ["identity","identity_parity"]:
		var raw:=oracle()
		var packed:=ResourceLoader.load(FINAL,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
		if raw==null or packed==null:quit(3);return
		var imported:=packed.instantiate() as Node3D
		if imported==null:quit(3);return
		anchor.add_child(raw)
		anchor.add_child(imported)
		var ld:=""
		var rd:=""
		if mode=="identity_parity":
			ld=a[0].get_base_dir().path_join("oracle-source")
			rd=a[0].get_base_dir().path_join("oracle-cooked")
			DirAccess.make_dir_recursive_absolute(ld)
			DirAccess.make_dir_recursive_absolute(rd)
		var left:=identity(raw,ld)
		var right:=identity(imported,rd)
		info["source"]=left
		info["cooked"]=right
		assertion("exact 12-surface 124440-triangle source binding",left.size()==12 and left.map(func(p:Dictionary)->int:return p.triangle_count).reduce(func(x:int,y:int)->int:return x+y,0)==124440)
		if mode=="identity":assertion("cooked surface signature matches raw geometry, transform, UV and PBR tint / map dimensions",left==right)
		raw.free()
		imported.free()
	else:
		if mode=="failed":
			assertion("named missing candidate cannot be armed",not controller.request("res://known-absent-final.glb") or controller.state=="loading")
		else:assertion("one asynchronous request authorized",controller.request(FINAL))
		assertion("second final prewarm cannot be requested in same slot",not controller.request(FINAL) and controller.request_count==1)
		var prepare:=Time.get_ticks_usec()
		var frames:=0
		if mode=="prewarm":
			while ResourceLoader.load_threaded_get_status(FINAL)==ResourceLoader.THREAD_LOAD_IN_PROGRESS and frames<2400:
				controller.poll(true)
				frames+=1
				await process_frame
				OS.delay_usec(1000)
			assertion("exact final is ready off-tree before confirmation",ResourceLoader.load_threaded_get_status(FINAL)==ResourceLoader.THREAD_LOAD_LOADED and controller.final==null)
		if mode=="cancel":
			assertion("withdrawn request is drained, not mounted",controller.withdraw() and not controller.confirm(1))
		else:
			info["status_at_confirm"]=ResourceLoader.load_threaded_get_status(FINAL)
			assertion("accepted receipt publishes interim, duplicate rejected",controller.confirm(1) and not controller.confirm(1) and not empty())
		if mode=="pending":
			# Minimum authored duration applies even if threaded read finishes fast.
			# Poll while swap not allowed, but leave intermediate mounted.
			controller.poll(false)
			await process_frame
			assertion("pending/minimum-duration frame remained visibly authored",not empty() and controller.final==null and controller.commits==0)
		var mark:=Time.get_ticks_usec()
		frames=0
		var blank:=false
		while controller.state=="loading" and frames<2400:
			controller.poll(true)
			if mode!="cancel":blank=blank or empty()
			if controller.state!="loading":break
			frames+=1
			await process_frame
			OS.delay_usec(1000)
		info["preload_wall_usec_through_commit"]=Time.get_ticks_usec()-prepare
		info["post_confirm_to_resolution_usec"]=Time.get_ticks_usec()-mark
		info["post_confirm_poll_frames"]=frames
		if mode=="failed":
			assertion("failed load leaves exact interim visible with no replacement",controller.state=="failed" and not empty() and controller.commits==0 and controller.final==null)
		elif mode=="cancel":
			assertion("cancelled background slot resolves without final attach",controller.state=="cancelled" and controller.final==null and controller.commits==0)
		else:
			assertion("only one exact final replaced interim with no blank tick",controller.state=="confirmed" and not blank and not empty() and controller.commits==1 and controller.interim==null)
		await process_frame
		assertion("loaded PackedScene wrapper is no longer retained",controller.pack_weak==null or controller.pack_weak.get_ref()==null)
		info["timers_usec"]=controller.timers
		info["status_trace"]=controller.status_seen
	var mounted_sig:=[]
	if controller.final!=null:
		mounted_sig=identity(controller.final)
		controller.final.free()
		controller.final=null
	anchor.free()
	await process_frame
	assertion("no cached scene entries survive teardown",not ResourceLoader.has_cached(FINAL) and not ResourceLoader.has_cached(PHASE))
	info["mounted_surface_sha"]=digest(JSON.stringify(mounted_sig).to_utf8_buffer()) if not mounted_sig.is_empty() else ""
	print("T11_PREWARM "+JSON.stringify({"mode":mode,"checks":checks,"info":info}))
	quit(0 if checks.values().all(func(v:bool)->bool:return v) else 1)
