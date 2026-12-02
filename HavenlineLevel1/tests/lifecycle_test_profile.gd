extends RefCounted
const Profile=preload("res://opening_save.gd")

# Godot's Dummy renderer allocates materials without a thread-safe RID owner.
# Main-thread cache hits let the normal boot and quality passes run in order.
static func prepare_headless_fields(tree: SceneTree) -> void:
	if DisplayServer.get_name() != "headless": return
	if tree.root.child_entered_tree.is_connected(_headless_field_added): return
	tree.root.child_entered_tree.connect(_headless_field_added)
	for field in tree.root.get_children():
		_headless_field_added(field)

static func _headless_field_added(field: Node) -> void:
	if field.scene_file_path == "res://field_opening.tscn":
		# BootWarmup is installed in the field's _ready, after tree entry.
		_prime_headless_models.call_deferred(field.get_instance_id())

static func _prime_headless_models(field_id: int) -> void:
	if not is_instance_id_valid(field_id): return
	var warmup = instance_from_id(field_id).get_node_or_null("BootWarmup")
	if not warmup: return
	var models: Array[Resource] = []
	for path: String in warmup.queue:
		models.append(ResourceLoader.load(path))
	warmup.set_meta(&"qa_cached_boot_models", models)

static func make_directory() -> String:
	var directory := "/tmp/havenline-l1-v3-lifecycle-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(directory)!=OK:return ""
	var marker := FileAccess.open(directory.path_join(Profile.SENTINEL),FileAccess.WRITE)
	if not marker:return ""
	marker.store_string(Profile.MARK)
	marker.close()
	return directory

static func child(script:String,directory:String,step:String) -> int:
	var out: Array=[]
	var args:=PackedStringArray(["--headless","--fixed-fps","60","--path",ProjectSettings.globalize_path("res://project.godot").get_base_dir(),"--script",script,"--",Profile.FLAG+directory,step])
	var code:=OS.execute(OS.get_executable_path(),args,out,true)
	for message in out: print(String(message).strip_edges())
	return code

static func remove_owned(directory:String) -> void:
	var guard:=Profile.new()
	if not guard.configure(PackedStringArray([Profile.FLAG+directory])):return
	for filename in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(filename))
	DirAccess.remove_absolute(directory)

static func isolated(tree: SceneTree, script:String) -> bool:
	prepare_headless_fields(tree)
	if "--lifecycle-fixture" in OS.get_cmdline_user_args():
		var guard:=Profile.new()
		if guard.configure(OS.get_cmdline_user_args()):return false
		tree.quit(2)
		return true
	var directory:=make_directory()
	if directory.is_empty():
		tree.quit(2)
		return true
	var code:=child(script,directory,"--lifecycle-fixture")
	remove_owned(directory)
	tree.quit(code)
	return true

## Fixed-FPS test frames can outrun the audio driver, which releases queued WAV
## playback on its own thread. Let the mixer finish before freeing the scene.
static func drain_field_audio(tree: SceneTree, field: Node) -> void:
	field.sound.stop_playback()
	for tick in 12:
		OS.delay_msec(20)
		await tree.process_frame
	# A short-lived scene can close with BootWarmup still holding threaded loads.
	# Join requests it already owns without advancing gameplay or requesting more.
	var warmup = field.get_node_or_null("BootWarmup")
	if warmup:
		warmup.set_process(false)
		for path: String in warmup.pending:
			ResourceLoader.load_threaded_get(path)
		warmup.pending.clear()
