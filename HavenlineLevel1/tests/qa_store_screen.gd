extends SceneTree

const Menu = preload("res://store/menu.gd")
var failed := []
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var directory := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--store-captures="): directory = arg.get_slice("=",1)
	var menu := Menu.new()
	root.add_child(menu)
	menu.shop.level = 6
	menu.start(null)
	for i in Menu.Catalog.SECTIONS.size():
		menu.go(i)
		for frame in 4: await process_frame
		if menu.list.size.x > menu.scroll.size.x+1 or menu.page.size.y*menu.page.scale.y+menu.page.position.y>root.get_visible_rect().size.y+1:
			failed.append(i)
		if i==0:
			var heading = menu.list.find_child("FirstHearthTitle",true,false)
			if not heading or not heading.is_visible_in_tree() or not heading.get_parent().get_global_rect().encloses(heading.get_global_rect()) or heading.size.y<heading.get_minimum_size().y or heading.size.x<heading.get_minimum_size().x:
				failed.append("missing or clipped title")
		if menu.wide:
			var rail = menu.page.find_child("Categories",true,false)
			if not rail or rail.get_child_count()!=10 or rail.get_global_rect().intersects(menu.scroll.get_global_rect()):
				failed.append("category rail")
		if directory:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(directory.path_join("%02d.png"%i)) != OK: failed.append(i)
	menu.go(0)
	menu.review(menu.shop.quote("first_hearth"))
	for frame in 4: await process_frame
	if directory:
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(directory.path_join("10-review.png")) != OK: failed.append("review")
	if menu.shop.state.gems!=0: failed.append("before confirmation")
	menu.buy()
	if menu.shop.state.gems!=16: failed.append("after confirmation")
	menu.close()
	await process_frame
	print("STORE_SCREEN ",Menu.Catalog.SECTIONS.size()," sections, failures ",failed)
	quit(int(not failed.is_empty()))
