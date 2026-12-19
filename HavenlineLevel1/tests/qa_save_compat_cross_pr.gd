extends SceneTree
## The runner discovers this alongside the local tests. A missing historical
## build or Python interpreter is a visible test failure, never a silent skip.
func _initialize() -> void:
	var root := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var script := root.path_join("tools/havenline/level1/save_compat/make_cross_pr_saves.py")
	var output := []
	var status := OS.execute("python3", [script, "--godot", OS.get_executable_path()], output, true)
	for part in output: print(String(part).strip_edges())
	quit(0 if status == 0 else 1)
