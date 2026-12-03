extends SceneTree
func _initialize():
	for p in OS.get_cmdline_user_args():
		var s = load(p)
		print("LOAD ", p, " ", s != null and s.can_instantiate())
	quit()
