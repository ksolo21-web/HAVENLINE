extends SceneTree
## Export imported position floats into a marked disposable QA profile,
## for offline convex hull authoring. This does not boot gameplay.
const Profile=preload("res://opening_save.gd")
const EXPECTED_SHA:="78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151"

func _initialize()->void:
	call_deferred("_export")

func _export()->void:
	var args:=OS.get_cmdline_user_args()
	var guard:=Profile.new()
	var asset:=""
	for arg:String in args:
		if arg.begins_with("--t11-shelter-asset="): asset=arg.trim_prefix("--t11-shelter-asset=")
	if not guard.configure(args) or asset.is_empty() or FileAccess.get_sha256(asset)!=EXPECTED_SHA:
		quit(2)
		return
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file(asset,state)!=OK:
		quit(2)
		return
	var model:=doc.generate_scene(state)
	var matches:=model.find_children("*","MeshInstance3D",true,false)
	if matches.size()!=1:
		model.free()
		quit(2)
		return
	var mesh:Mesh=matches[0].mesh
	var vertices:=PackedVector3Array()
	for surface in mesh.get_surface_count():
		vertices.append_array(mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
	var basename:="starter-imported-vertices.f32"
	var folder:=DirAccess.open(guard._dir)
	if not folder or folder.file_exists(basename) or folder.is_link(basename):
		model.free()
		quit(2)
		return
	var output:=guard._dir.path_join(basename)
	var file:=FileAccess.open(output,FileAccess.WRITE)
	if not file:
		model.free()
		quit(2)
		return
	file.store_buffer(vertices.to_byte_array())
	file.close()
	print("T11_VERTEX_EXPORT "+JSON.stringify({"source_sha256":EXPECTED_SHA,"vertex_count":vertices.size(),"vertex_sha256":FileAccess.get_sha256(output)}))
	model.free()
	quit(0)
