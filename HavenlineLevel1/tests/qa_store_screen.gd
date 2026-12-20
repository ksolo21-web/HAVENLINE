extends SceneTree

const Menu = preload("res://store/menu.gd")
var failed := []

# Only this isolated test simulates the CI Debug preset on desktop.
class TestMenu:
	extends Menu
	func test_build() -> bool: return true

class PlainMenu:
	extends Menu
	func test_build() -> bool: return false

class FieldInput:
	extends Node
	var touches := 0
	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse:
			touches += 1

func outside() -> void:
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.position = Vector2(4,4)
		touch.pressed = down
		root.push_input(touch,true)

func check_promo() -> void:
	var field := FieldInput.new()
	root.add_child(field)
	var cover := CanvasLayer.new()
	cover.name = "BootWarmCover"
	cover.layer = 128
	root.add_child(cover)
	var promo := TestMenu.new()
	root.add_child(promo)
	promo.promo = true
	promo.start(null)
	outside()
	if promo.visible or promo.promo_timer or promo.shop.state.promo_shown!=-1 or promo.is_queued_for_deletion(): failed.append("hidden behind boot")
	cover.queue_free()
	for i in 3: await process_frame
	if not promo.visible or not promo.promo_timer or promo.promo_timer.time_left<=0 or promo.promo_timer.time_left>6 or promo.shop.state.promo_shown<0: failed.append("timer after cover")
	root.push_input(InputEventScreenDrag.new(),true)
	root.push_input(InputEventMouseMotion.new(),true)
	outside()
	if not promo.shop.state.promo_dismissed or not promo.is_queued_for_deletion() or field.touches: failed.append("promo leaked field input")
	await process_frame
	var direct := TestMenu.new()
	root.add_child(direct)
	direct.promo = true
	direct.start(null)
	if not direct.visible or not direct.promo_timer or direct.shop.state.promo_shown<0: failed.append("no cover")
	else:
		direct.promo_timer.timeout.emit()
		if direct.shop.state.promo_dismissed or not direct.is_queued_for_deletion(): failed.append("auto-close is not dismissal")
	await process_frame
	var back := TestMenu.new()
	var previous := quit_on_go_back
	root.add_child(back)
	back.promo = true
	back.start(null)
	if quit_on_go_back: failed.append("back exits instead of dismissing")
	back.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if not back.shop.state.promo_dismissed or not back.is_queued_for_deletion(): failed.append("Android back")
	await process_frame
	if quit_on_go_back != previous: failed.append("restore Android back")
	field.queue_free()
	await process_frame

func _initialize() -> void:
	run.call_deferred()

func check_renders(menu: Menu) -> void:
	var slots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://store/renders/manifest.json")).slots
	if slots.size()!=56 or slots.size()!=menu.renders.size() or not slots.has_all(menu.renders.keys()):
		failed.append("manifest and runtime slots differ")
		return
	var checked := 0
	for id: String in slots:
		var entry: Dictionary = slots[id]
		if id == "wave":
			if entry.file != null or menu.render(id) != null: failed.append("Wave text fallback")
			continue
		if id in ["character_1","character_2","character_3","character_4"]:
			var portrait := menu.render(id)
			if entry.file != null or not portrait or portrait.resource_path != entry.path: failed.append("portrait "+id)
			continue
		var path: String = menu.renders[id]
		if entry.file!=id+".png" or path!=entry.path or not FileAccess.file_exists(path):
			failed.append("missing render "+id)
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		var image := Image.new()
		if bytes.size() < 256 or bytes.slice(0,8).hex_encode()!="89504e470d0a1a0a" or image.load_png_from_buffer(bytes)!=OK:
			failed.append("not a PNG or unhydrated LFS pointer "+id)
			continue
		var banner := id.begins_with("banner_")
		var size := Vector2i(entry.width,entry.height) if banner else Vector2i(256,256)
		if image.get_size()!=size or image.get_format()!=(Image.FORMAT_RGB8 if banner else Image.FORMAT_RGBA8):
			failed.append("render format "+id)
		if FileAccess.get_sha256(path)!=entry.sha256: failed.append("approved render hash "+id)
		var texture := menu.render(id)
		if not texture or texture.resource_path!=path or Vector2i(texture.get_size())!=size: failed.append("imported slot "+id)
		checked += 1
	if checked!=51: failed.append("expected all 51 approved renders")
	print("STORE_RENDERS ",checked," files, ",slots.size()," slots")

func run() -> void:
	var directory := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--store-captures="): directory = arg.get_slice("=",1)
	await check_promo()
	for file in DirAccess.get_files_at("res://store/renders"):
		if file.ends_with(".png") and ResourceLoader.has_cached("res://store/renders/"+file):
			failed.append("launch loaded "+file)
	var plain := PlainMenu.new()
	var menu := TestMenu.new()
	for id in menu.shop.items:
		var item: Dictionary = menu.shop.items[id]
		if "Claim free" in plain.price_text(item): failed.append("release copy "+id)
		if item.usd and menu.price_text(item)!="Claim free · Future price "+plain.price_text(item): failed.append("test copy "+id)
	plain.free()
	if menu.gem_price(40)!="40 Gems (about $1.98)" or menu.gem_price(60)!="60 Gems (about $2.97)": failed.append("pocket rate")
	root.add_child(menu)
	menu.shop.level = 6
	menu.start(null)
	if ResourceLoader.has_cached("res://store/renders/banner_pets.png"): failed.append("eager pet banner")
	check_renders(menu)
	for i in Menu.Catalog.SECTIONS.size():
		if i==9:
			menu.shop.state.day=29
			menu.shop.claim()
		menu.go(i)
		for frame in 4: await process_frame
		if menu.list.size.x > menu.scroll.size.x+1 or menu.page.size.y*menu.page.scale.y+menu.page.position.y>root.get_visible_rect().size.y+1:
			failed.append(i)
		for id in menu.shop.items:
			var item: Dictionary = menu.shop.items[id]
			if item.section!=i or not item.gems: continue
			if not menu.buttons.any(func(b): return b.text == menu.gem_price(item.gems)): failed.append("hidden price "+id)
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
	menu.shop.restore({}) # Separate checkout from the day-30 reward wallet.
	menu.go(0)
	menu.review(menu.shop.quote("first_hearth"))
	for frame in 4: await process_frame
	if directory:
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(directory.path_join("10-review.png")) != OK: failed.append("review")
	if menu.shop.state.gems!=0: failed.append("before confirmation")
	menu.buy()
	if menu.shop.state.gems!=16: failed.append("after confirmation")
	menu.go(6)
	menu.shop.purchase("club",menu.shop.quote(Menu.Catalog.CLUB))
	menu.go(6)
	if not menu.buttons.any(func(b): return b.text=="32 Gems (about $1.58)"): failed.append("member price")
	menu.review(menu.shop.quote("cos_c1_coat_ember","gems"))
	if not menu.list.find_children("*","Label",true,false).any(func(l): return l.text=="Spend 32 Gems (about $1.58)"): failed.append("review price")
	menu.close()
	await process_frame
	print("STORE_SCREEN ",Menu.Catalog.SECTIONS.size()," sections, failures ",failed)
	quit(int(not failed.is_empty()))
