extends SceneTree
## Headless checks for the fake store: four prices, purchase, field-store.cfg,
## restore, refund, the free 18617 look, and the settings-corner button.

const Catalog = preload("res://store/catalog.gd")
const Service = preload("res://store/store_service.gd")
const Store = preload("res://field_store_menu.gd")
const HUD = preload("res://field_hud.gd")
const Rules = preload("res://field_settlement.gd")

const EMBER := "cos_c1_coat_ember"
const SPRUCE := "cos_c1_coat_spruce"
const TRUCK := "cos_truck_paint_aurora"
const GARAGE := "cos_garage_paint_aurora"
const FREE := "look_18617"
const PRICES := {
	EMBER: "$1.99",
	SPRUCE: "$1.99",
	TRUCK: "$2.99",
	GARAGE: "$0.99",
}
const PAID := [
	"center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat",
	"expansion_2", "watchtower", "orbit_upgrade", "camp_cooker", "saw_bench", "quarry_drill",
]

var checks := {}


class SaveStub:
	extends RefCounted
	var native_profile := false
	var directory := ""


class InventoryStub:
	extends RefCounted
	var settlement := {"level": 2}
	var build_order: Array = []


class ClockStub:
	extends RefCounted
	var phase := "quiet"


class RaidsStub:
	extends RefCounted
	var clock
	func _init() -> void:
		clock = ClockStub.new()


class EncountersStub:
	extends RefCounted
	var raids
	func _init() -> void:
		raids = RaidsStub.new()


class WorldStub:
	extends Node
	var field_ready := true
	var field_save
	var inventory
	var encounters
	var opening_hud: Control
	var persist_blocked := false
	func _init() -> void:
		field_save = SaveStub.new()
		inventory = InventoryStub.new()
		encounters = EncountersStub.new()


func _initialize() -> void:
	run.call_deferred()


func check(key: String, passed: bool) -> void:
	checks[key] = passed
	if not passed:
		push_error(key)


func run() -> void:
	test_catalog()
	test_purchase_restore_refund()
	test_adapter_edges()
	test_release_blocks_fake()
	await test_screen()
	print("STORE_FAKE_BILLING ", JSON.stringify(checks))
	quit(1 if checks.values().has(false) else 0)


func test_catalog() -> void:
	var catalog := Catalog.new()
	check("shipped catalog loads", catalog.load_file())
	check("catalog lists four cosmetics", catalog.items.size() == 4)
	var ids: Array = []
	for item in catalog.items:
		ids.append(item.id)
		check(item.id + " keeps its price", item.price_usd == PRICES[item.id].trim_prefix("$"))
		check(item.id + " is cosmetic only", item.cosmetic_only == true and item.non_consumable == true and item.placeholder == true)
	check("catalog order is ember, spruce, truck, garage", ids == [EMBER, SPRUCE, TRUCK, GARAGE])
	check("default 18617 look is not a sku", not catalog.has_id(FREE))
	var raw := FileAccess.get_file_as_string(Catalog.PATH)
	check("catalog has no campfire item", not raw.contains("campfire") and not raw.contains("flame"))
	var parsed: Dictionary = JSON.parse_string(raw)
	var extra: Dictionary = parsed.duplicate(true)
	extra.items.append({"id": "cos_campfire_flame", "name": "Campfire", "kind": "flame", "price_usd": "0.99", "cosmetic_only": true, "non_consumable": true, "placeholder": true})
	var dropped := Catalog.new()
	check("unknown ids are dropped", dropped.load_data(extra) and dropped.items.size() == 4 and not dropped.has_id("cos_campfire_flame"))
	var wrong: Dictionary = parsed.duplicate(true)
	wrong.items[0] = wrong.items[0].duplicate(true)
	wrong.items[0]["price_usd"] = "9.99"
	var closed := Catalog.new()
	check("a wrong price fails closed", not closed.load_data(wrong) and closed.items.is_empty())


func test_purchase_restore_refund() -> void:
	var path := _prepare("user://anvil-store-qa/billing")
	var service := Service.new()
	service.boot(path)
	var listed: Array = service.listed_products()
	check("store lists the four adapter prices", listed.size() == 4)
	for item in listed:
		check(item.id + " shows " + PRICES[item.id], item.price_label == PRICES[item.id])
	check("free look selects with nothing owned", service.select_look(FREE) and service.equipped() == FREE and service.billing.query_owned().is_empty())
	check("an unowned coat cannot be selected", not service.select_look(EMBER) and service.equipped() == FREE)
	var bought: Dictionary = service.purchase(EMBER)
	var token: String = service.billing.token_for(EMBER)
	check("fake purchase grants ember", bought.granted and bought.state == "PURCHASED" and service.owns(EMBER))
	check("purchase is acknowledged once", service.billing.acknowledge_count(token) == 1)
	check("buying ember again does not acknowledge twice", service.purchase(EMBER).granted and service.billing.acknowledge_count(token) == 1)
	service.restore()
	service.restore()
	check("restore does not grant a second ember", service.entitlements.owned.size() == 1 and service.billing.acknowledge_count(token) == 1)
	check("field-store.cfg records the ember coat", _file_has_product(path, EMBER))
	var revived := Service.new()
	revived.boot(path)
	check("restore after a restart keeps ember", revived.owns(EMBER) and revived.billing.token_for(EMBER) == token)
	check("restart does not acknowledge again", revived.billing.acknowledge_count(token) == 1)
	check("owned coat can be selected", revived.select_look(EMBER) and revived.equipped() == EMBER)
	var removed: Dictionary = revived.refund(EMBER)
	check("refund removes ember", not removed["removed"].is_empty() and not revived.owns(EMBER))
	check("refund returns to the free 18617 look", revived.equipped() == FREE)
	check("field-store.cfg drops the refunded coat", _file_lacks_product(path, EMBER))
	var after := Service.new()
	after.boot(path)
	check("restart after a refund stays empty", not after.owns(EMBER) and after.equipped() == FREE and after.billing.query_owned().is_empty())


func test_adapter_edges() -> void:
	var path := _prepare("user://anvil-store-qa/edges")
	var service := Service.new()
	service.boot(path)
	service.billing.next_outcome = "PENDING"
	var pending: Dictionary = service.purchase(SPRUCE)
	check("pending grants nothing", pending.state == "PENDING" and not pending.granted and not service.owns(SPRUCE))
	var settled: Dictionary = service.settle_pending(SPRUCE)
	check("pending then purchased grants once", settled.granted and service.owns(SPRUCE) and service.billing.acknowledge_count(service.billing.token_for(SPRUCE)) == 1)
	service.billing.next_outcome = "PURCHASED"
	service.billing.next_outcome = "CANCELLED"
	var cancelled: Dictionary = service.purchase(TRUCK)
	check("cancel grants nothing", cancelled.state == "CANCELLED" and not cancelled.granted and not service.owns(TRUCK))
	service.billing.next_outcome = "ERROR"
	var failed: Dictionary = service.purchase(TRUCK)
	check("error grants nothing", failed.state == "ERROR" and not failed.granted and not service.owns(TRUCK))
	service.billing.next_outcome = "BAD_SIGNATURE"
	var bad: Dictionary = service.purchase(TRUCK)
	check("bad signature grants nothing", bad.state == "REJECTED" and not bad.granted and not service.owns(TRUCK))
	service.billing.next_outcome = "WRONG_PRODUCT"
	var wrong: Dictionary = service.purchase(GARAGE)
	check("wrong product grants nothing", wrong.state == "REJECTED" and not wrong.granted and not service.owns(GARAGE))
	service.billing.next_outcome = "PURCHASED"
	var unknown: Dictionary = service.purchase("cos_campfire_flame")
	check("unknown id grants nothing", unknown.state == "UNKNOWN_ID" and not unknown.granted and not service.owns("cos_campfire_flame"))
	var empty_path := _prepare("user://anvil-store-qa/empty")
	var empty := Service.new()
	empty.boot(empty_path)
	empty.billing.set_empty_catalog(true)
	check("empty catalog lists nothing and grants nothing", empty.listed_products().is_empty() and not empty.purchase(EMBER).granted and not empty.owns(EMBER))


func test_release_blocks_fake() -> void:
	check("debug builds may use fake billing", Service.fake_billing_allowed(true, false))
	check("the debug feature tag may use fake billing", Service.fake_billing_allowed(false, true))
	check("release builds cannot select fake billing", not Service.fake_billing_allowed(false, false))
	var path := _prepare("user://anvil-store-qa/release")
	var service := Service.new()
	service.boot(path, false)
	check("release selects the play stub", service.billing != null and str(service.billing.get_script().resource_path).ends_with("play_billing_stub.gd"))
	var attempt: Dictionary = service.purchase(EMBER)
	check("release purchase grants nothing", attempt.state == "UNAVAILABLE" and not attempt.granted and not service.owns(EMBER))
	check("release purchase writes no grant", _file_lacks_product(path, EMBER))
	var shown: Array = service.shelf()
	var unavailable := shown.size() == 4
	for item in shown:
		unavailable = unavailable and item.get("unavailable", false) == true and item.price_label == PRICES[item.id]
	check("release lists the four items as unavailable", unavailable)
	var debug_path := _prepare("user://anvil-store-qa/release-from-debug")
	var debug := Service.new()
	debug.boot(debug_path, true)
	check("debug purchase still grants", debug.purchase(EMBER).granted and debug.owns(EMBER))
	var released := Service.new()
	released.boot(debug_path, false)
	check("release boot does not keep a debug grant", not released.owns(EMBER) and not released.purchase(SPRUCE).granted and _file_has_product(debug_path, EMBER))


func test_screen() -> void:
	var world := WorldStub.new()
	world.field_save.directory = "user://anvil-store-qa/ui"
	_prepare(world.field_save.directory)
	root.add_child(world)
	var canvas := CanvasLayer.new()
	world.add_child(canvas)
	var hud := HUD.new()
	world.opening_hud = hud
	canvas.add_child(hud)
	hud.thumbstick.set_process(false)
	hud.camp_dock.set_process(false)
	var quality := Button.new()
	hud.add_child(quality)
	root.content_scale_size = Vector2i(720, 720)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var menu := Store.new()
	hud.add_child(menu)
	menu.install(world)
	for pass_name in ["cover", "inner", "landscape"]:
		root.size = {"cover": Vector2i(360, 840), "inner": Vector2i(492, 546), "landscape": Vector2i(840, 360)}[pass_name]
		for i in 2:
			await process_frame
		hud.field_status({"wood": 4, "stone": 2}, "Level 1 complete · Continue to Level 2.")
		hud.position_quality_button(quality, true)
		hud.level_continue.visible = true
		hud.reflow()
		menu.open_store()
		for i in 2:
			await process_frame
		var viewport := menu.get_viewport_rect()
		var panel: Rect2 = menu.panel.get_global_rect()
		check(pass_name + " store panel stays on screen", _fits(viewport, panel))
		check(pass_name + " banner is the fake-billing warning", menu.banner.text == Catalog.BANNER and _fits(panel, menu.banner.get_global_rect()))
		check(pass_name + " close stays on screen", _fits(panel, menu.close_button.get_global_rect()) and menu.close_button.size.y >= 48.0)
		check(pass_name + " restore stays on screen", _fits(panel, menu.restore_button.get_global_rect()))
		check(pass_name + " refunds line stays on screen", _fits(panel, menu.refunds_line.get_global_rect()))
		check(pass_name + " restore bottom is inside the panel", menu.restore_button.visible and menu.restore_button.size.y >= 48.0 and menu.restore_button.get_global_rect().end.y <= panel.end.y + 1.0)
		check(pass_name + " refunds bottom is inside the panel", menu.refunds_line.visible and menu.refunds_line.size.y >= 20.0 and menu.refunds_line.text.contains("fake billing") and menu.refunds_line.get_global_rect().end.y <= panel.end.y + 1.0)
		var safe: Rect2 = hud._safe_rect()
		var launcher: Rect2 = menu.launcher.get_global_rect()
		check(pass_name + " store button stays in the safe area", menu.launcher.visible and _fits(safe, launcher) and launcher.size.y >= 56.0)
		check(pass_name + " store button clears the graphics switch", not launcher.intersects(quality.get_global_rect()))
		check(pass_name + " store button clears the goal and continue", not launcher.intersects(hud.objective.get_global_rect()) and not launcher.intersects(hud.level_continue.get_global_rect()))
		var readable := true
		for id in PRICES:
			var price: Label = menu.rows[id].price
			var mark: Label = menu.rows[id].mark
			menu.scroll.ensure_control_visible(price)
			await process_frame
			readable = readable and price.text == PRICES[id] and price.get_global_rect().intersects(menu.scroll.get_global_rect().grow(1.0))
			readable = readable and price.get_global_rect().end.x <= menu.scroll.get_global_rect().end.x + 2.0
			menu.scroll.ensure_control_visible(mark)
			await process_frame
			readable = readable and mark.text == "placeholder" and mark.get_global_rect().intersects(menu.scroll.get_global_rect().grow(1.0))
		check(pass_name + " four prices and placeholder marks can be read", readable)
		var free_price: Label = menu.rows[FREE].price
		menu.scroll.ensure_control_visible(free_price)
		await process_frame
		check(pass_name + " default 18617 look is free", free_price.text == "Free" and free_price.get_global_rect().intersects(menu.scroll.get_global_rect().grow(1.0)))
		check(pass_name + " store has no pressure copy", not _screen_text(menu).contains("limited") and not _screen_text(menu).contains("loot") and not _screen_text(menu).contains("energy") and not _screen_text(menu).contains("countdown"))
	menu.close_store()
	check("close hides the store", not menu.panel.visible)
	var open_click := _click(menu.launcher, true)
	check("store button opens the screen", menu.handle(open_click) and menu.panel.visible)
	menu.handle(_click(menu.launcher, false))
	var close_click := _click(menu.close_button, true)
	check("close button closes the screen", menu.handle(close_click) and not menu.panel.visible)
	menu.handle(_click(menu.close_button, false))
	menu.open_store()
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.keycode = KEY_ESCAPE
	check("escape closes the screen", menu.handle(escape) and not menu.panel.visible)
	menu.open_store()
	menu.request_buy(EMBER)
	check("confirm shows the ember price before buying", menu.confirm_box.visible and menu.confirm_label.text.contains("$1.99") and menu.confirm_label.text.contains("No real charge"))
	menu.cancel_buy()
	check("cancel leaves ember unowned", not menu.service.owns(EMBER) and not menu.confirm_box.visible)
	menu.request_buy(EMBER)
	menu.confirm_buy()
	check("confirm grants ember through the fake adapter", menu.service.owns(EMBER))
	check("screen purchase is saved in field-store.cfg", _file_has_product(menu.service.path, EMBER))
	menu.service.billing.revoke(EMBER)
	menu.restore_purchases()
	check("restore drops a refunded coat and keeps the free look", not menu.service.owns(EMBER) and menu.service.equipped() == FREE)
	var early := {
		"level": 1, "rescued": false, "worker_deliveries": 0, "served": 0,
		"processed_wood": 0, "processed_stone": 0, "owl_hits": 0,
	}
	var done := {
		"level": 1, "rescued": true, "worker_deliveries": 1, "served": 1,
		"processed_wood": 1, "processed_stone": 1, "owl_hits": 1,
	}
	check("button rule is hidden before level 1 and during an attack", not Store.launcher_visible(false, "quiet") and not Store.launcher_visible(true, "attack") and Store.launcher_visible(true, "quiet") and Store.launcher_visible(true, "warning"))
	world.inventory.settlement = early
	world.inventory.build_order = []
	world.encounters.raids.clock.phase = "quiet"
	menu.apply_launcher_rule()
	await process_frame
	check("store button hides before level 1 is complete", not Rules.ready_to_continue(early, []) and not menu.launcher.visible)
	world.inventory.settlement = done
	world.inventory.build_order = PAID
	menu.apply_launcher_rule()
	await process_frame
	check("store button shows when level 1 is complete", Rules.ready_to_continue(done, PAID) and menu.launcher.visible)
	menu.open_store()
	world.encounters.raids.clock.phase = "attack"
	menu.apply_launcher_rule()
	await process_frame
	check("store button hides only during an active raid", not menu.launcher.visible and not menu.panel.visible)
	world.encounters.raids.clock.phase = "warning"
	menu.apply_launcher_rule()
	await process_frame
	check("store button returns during a raid warning and does not pop open", menu.launcher.visible and not menu.panel.visible)
	world.encounters.raids.clock.phase = "quiet"
	menu.apply_launcher_rule()
	await process_frame
	check("store button is back after the attack", menu.launcher.visible)
	var left: Dictionary = early.duplicate()
	left.level = 2
	world.inventory.settlement = left
	menu.apply_launcher_rule()
	await process_frame
	check("store button stays after the player has left level 1", menu.launcher.visible)
	menu.queue_free()
	hud.queue_free()
	world.queue_free()
	await process_frame


func _prepare(dir: String) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("field-store.cfg")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return path


func _file_has_product(path: String, product_id: String) -> bool:
	var found := _product_flags(path, product_id)
	return path.ends_with("field-store.cfg") and found.grants and found.history


func _file_lacks_product(path: String, product_id: String) -> bool:
	var found := _product_flags(path, product_id)
	return path.ends_with("field-store.cfg") and not found.grants and not found.history


func _product_flags(path: String, product_id: String) -> Dictionary:
	var prefs := ConfigFile.new()
	if prefs.load(path) != OK:
		return {"grants": false, "history": false}
	var token := String(prefs.get_value("grants", product_id, ""))
	var signature := String(prefs.get_value("signatures", product_id, ""))
	return {
		"grants": prefs.has_section_key("grants", product_id) and not token.is_empty(),
		"history": not token.is_empty() and not signature.is_empty(),
	}


func _fits(outer: Rect2, inner: Rect2) -> bool:
	return inner.size.x > 8.0 and inner.size.y > 8.0 and outer.grow(1.5).encloses(inner)


func _screen_text(menu: Control) -> String:
	var text := ""
	for label in menu.panel.find_children("*", "Label", true, false):
		text += " " + label.text
	for button in menu.panel.find_children("*", "Button", true, false):
		text += " " + button.text
	return text.to_lower()


func _click(control: Control, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = control.get_global_rect().get_center()
	return event
