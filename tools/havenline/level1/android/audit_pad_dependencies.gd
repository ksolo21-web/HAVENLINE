extends SceneTree
## Capture exported references before partitioning any resource payload.

func scan(directory: String, files: Array[String]) -> void:
	for item in DirAccess.get_directories_at(directory):
		if not item.begins_with(".") and item not in ["android", "docs", "tests", "tools"]:
			scan(directory.path_join(item), files)
	for item in DirAccess.get_files_at(directory):
		if item.get_extension() in ["tscn", "tres", "gd", "glb"] and not item.begins_with("qa_"):
			files.append(directory.path_join(item))

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var files: Array[String] = []
	scan("res://", files)
	var dependencies := {}
	var path_literals := {}
	var uid_aliases := {}
	var literals := RegEx.create_from_string('res://[A-Za-z0-9_./ -]+\\.(?:gd|tscn|tres|glb|jpg|png|wav|json)')
	var preloads := RegEx.create_from_string("\\bpreload\\s*\\(\\s*[\"']((?:res|uid)://[^\"']+)[\"']\\s*\\)")
	for path in files:
		var refs := PackedStringArray()
		for dependency in ResourceLoader.get_dependencies(path):
			var id: String = dependency.get_slice("::", 0)
			var resolved := dependency.get_slice("::", dependency.get_slice_count("::") - 1)
			if id.begins_with("uid://"):
				var uid := ResourceUID.text_to_id(id)
				if ResourceUID.has_id(uid):
					resolved = ResourceUID.get_id_path(uid)
					uid_aliases[id] = resolved
			if resolved.begins_with("res://") and not refs.has(resolved): refs.append(resolved)
		if path.ends_with(".gd"):
			var source := FileAccess.get_file_as_string(path)
			# The ResourceLoader dependency API omits GDScript preload edges.
			for m in preloads.search_all(source):
				var resolved := m.get_string(1)
				if resolved.begins_with("uid://"):
					var uid := ResourceUID.text_to_id(resolved)
					if not ResourceUID.has_id(uid):
						push_error("Unresolved preload UID in " + path)
						quit(1)
						return
					uid_aliases[resolved] = ResourceUID.get_id_path(uid)
					resolved = uid_aliases[resolved]
				if not refs.has(resolved): refs.append(resolved)
			var paths := PackedStringArray()
			for m in literals.search_all(source):
				if not paths.has(m.get_string()): paths.append(m.get_string())
			if not paths.is_empty(): path_literals[path] = paths
		dependencies[path] = refs
	var visited := {}
	var stack := ["res://field_opening.tscn"]
	while not stack.is_empty():
		var next: String = stack.pop_back()
		if visited.has(next): continue
		visited[next] = true
		for item in dependencies.get(next, []): stack.append(item)
	for optional in ["res://assets/snow_truck/snow_truck.glb", "res://assets/snow_truck/snow_garage.glb", "res://assets/station_kit/fuel_canister.glb"]:
		if visited.has(optional):
			push_error("Offline boot preloads optional asset: " + optional)
			quit(1)
			return
	var out := FileAccess.open(args[0], FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify({"scene_dependencies":dependencies,"literal_load_candidates":path_literals,
		"uid_aliases":uid_aliases,"offline_static_closure":visited.keys()}, "  ", true) + "\n")
	quit()
