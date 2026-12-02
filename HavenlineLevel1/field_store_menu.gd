extends Control
## ANVIL STORE. Test store screen. Fake billing only. The panel keeps its
## close button and banner on screen and scrolls the items, so the Fold7
## cover can open, read, and close it without a clip or a crash.

const ServiceScript = preload("res://store/store_service.gd")
const Catalog = preload("res://store/catalog.gd")
const Rules = preload("res://field_settlement.gd")
const Art = preload("res://field_snow_truck_art.gd")
const Paint = preload("res://store/cosmetic_apply.gd")
const JOURNAL_KEYS := ["rescued", "worker_deliveries", "served", "processed_wood", "processed_stone", "owl_hits", "level"]

var world
var service := ServiceScript.new()
var launcher := Button.new()
var panel := Panel.new()
var banner := Label.new()
var status := Label.new()
var scroll := ScrollContainer.new()
var list := VBoxContainer.new()
var confirm_box := VBoxContainer.new()
var confirm_label := Label.new()
var confirm_button := Button.new()
var cancel_button := Button.new()
var restore_button := Button.new()
var refunds_line := Label.new()
var close_button := Button.new()
var rows := {}
var pending_id := ""
var finger := -2
var _level_complete := false
var _k_level := -999
var _k_rescued := false
var _k_deliveries := -1
var _k_served := -1
var _k_wood := -1
var _k_stone := -1
var _k_owl := -1
var _k_paid := -1
var _k_phase := ""
var _raid_clock
var _coat_applied := false
var _truck_applied := false
var _garage_applied := false
var _applying := false
var showed_applying := false


static func launcher_visible(level_complete: bool, raid_phase: String) -> bool:
	# Visible once Level 1 is done. Hidden only while a raid attack is active.
	return level_complete and raid_phase != "attack"


func install(host) -> void:
	world = host
	name = "AnvilStore"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raid_clock = _find_raid_clock()
	service.boot(_store_path())
	_build_launcher()
	_build_panel()
	_build_rows()
	set_process(false)
	set_physics_process(false)
	_prewarm_store_ui()
	if world and world.opening_hud and world.opening_hud.has_method("place_store_launcher"):
		world.opening_hud.place_store_launcher(launcher)
	_sync_watch()
	apply_launcher_rule()
	# ANVIL STORE: equipped cosmetics, after player_wardrobe.setup.
	# The derived mask is built here only when a coat is already equipped, during boot.
	apply_equipped_looks()


func _ready() -> void:
	panel.visible = false
	resized.connect(_on_resized)
	set_process(false)
	set_physics_process(false)


func _find_raid_clock():
	if world == null or not ("encounters" in world) or world.encounters == null:
		return null
	var raids = world.encounters.raids if "raids" in world.encounters else null
	if raids == null or not ("clock" in raids):
		return null
	return raids.clock


func refresh_if_changed() -> void:
	# Idle camp ticks compare a few integers. No viewport, font, or layout work.
	if not is_instance_valid(launcher) or world == null:
		return
	var journal := _journal()
	var level := int(journal.get("level", 1))
	var rescued: bool = journal.get("rescued", false) == true
	var deliveries := int(journal.get("worker_deliveries", 0))
	var served := int(journal.get("served", 0))
	var wood := int(journal.get("processed_wood", 0))
	var stone := int(journal.get("processed_stone", 0))
	var owl := int(journal.get("owl_hits", 0))
	var paid := 0
	if world.inventory and "build_order" in world.inventory and world.inventory.build_order is Array:
		paid = world.inventory.build_order.size()
	var phase: String = _raid_clock.phase if _raid_clock != null else "quiet"
	if level == _k_level and rescued == _k_rescued and deliveries == _k_deliveries and served == _k_served and wood == _k_wood and stone == _k_stone and owl == _k_owl and paid == _k_paid and phase == _k_phase:
		return
	_k_level = level
	_k_rescued = rescued
	_k_deliveries = deliveries
	_k_served = served
	_k_wood = wood
	_k_stone = stone
	_k_owl = owl
	_k_paid = paid
	_k_phase = phase
	_level_complete = level_one_complete()
	_apply_visibility()


func _sync_watch() -> void:
	var journal := _journal()
	_k_level = int(journal.get("level", 1))
	_k_rescued = journal.get("rescued", false) == true
	_k_deliveries = int(journal.get("worker_deliveries", 0))
	_k_served = int(journal.get("served", 0))
	_k_wood = int(journal.get("processed_wood", 0))
	_k_stone = int(journal.get("processed_stone", 0))
	_k_owl = int(journal.get("owl_hits", 0))
	_k_paid = 0
	if world and world.inventory and "build_order" in world.inventory and world.inventory.build_order is Array:
		_k_paid = world.inventory.build_order.size()
	_k_phase = String(_raid_clock.phase) if _raid_clock != null else "quiet"


func apply_launcher_rule() -> void:
	_level_complete = level_one_complete()
	_k_phase = String(_raid_clock.phase) if _raid_clock != null else raid_phase()
	_apply_visibility()


func _apply_visibility() -> void:
	if not is_instance_valid(launcher):
		return
	var show := launcher_visible(_level_complete, _k_phase if not _k_phase.is_empty() else "quiet")
	if not show and panel.visible:
		close_store()
	if launcher.visible != show:
		launcher.visible = show


func level_one_complete() -> bool:
	var journal := _journal()
	if int(journal.get("level", 1)) > 1:
		return true
	for key in JOURNAL_KEYS:
		if not journal.has(key):
			return false
	var order: Array = []
	if world and world.inventory and "build_order" in world.inventory and world.inventory.build_order is Array:
		order = world.inventory.build_order
	return Rules.ready_to_continue(journal, order)


func raid_phase() -> String:
	if world == null or not ("encounters" in world) or world.encounters == null:
		return "quiet"
	var raids = world.encounters.raids if "raids" in world.encounters else null
	if raids == null or not ("clock" in raids) or raids.clock == null:
		return "quiet"
	return String(raids.clock.phase)


func open_store() -> void:
	if not launcher.visible:
		return
	pending_id = ""
	confirm_box.hide()
	panel.show()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_filter = Control.MOUSE_FILTER_STOP
	_update_rows()
	_layout_panel()


func close_store() -> void:
	pending_id = ""
	confirm_box.hide()
	panel.hide()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func request_buy(product_id: String) -> void:
	if not service.billing_open():
		status.text = "Billing is unavailable. No charge."
		return
	if not service.catalog.has_id(product_id) or service.owns(product_id):
		return
	var item := service.catalog.get_item(product_id)
	pending_id = product_id
	confirm_label.text = "Confirm fake purchase of %s for $%s. No real charge." % [item.name, item.price_usd]
	confirm_box.show()
	status.text = "Price shown before the fake purchase. No real charge."
	_layout_panel()


func confirm_buy() -> void:
	if pending_id.is_empty():
		return
	var product_id := pending_id
	pending_id = ""
	confirm_box.hide()
	var result: Dictionary = service.purchase(product_id)
	_show_result(result)
	_update_rows()
	_layout_panel()


func cancel_buy() -> void:
	pending_id = ""
	confirm_box.hide()
	status.text = "Cancelled. No charge."
	_layout_panel()


func restore_purchases() -> void:
	var result: Dictionary = service.restore()
	apply_equipped_looks()
	if result.get("saved", false) != true:
		status.text = "Restore could not be saved."
	elif result.get("removed", []).is_empty():
		status.text = "Purchases restored."
	else:
		status.text = "Refunded items were removed. The free 18617 look stays available."
	_update_rows()
	_layout_panel()


func select_product(product_id: String) -> void:
	if _applying:
		return
	if product_id != Catalog.FREE_LOOK_ID and service.wearing(product_id):
		if service.unequip(product_id):
			apply_equipped_looks()
			status.text = "Unequipped. Cosmetic only, no gameplay effect."
		_update_rows()
		return
	if not service.select_look(product_id):
		_update_rows()
		return
	var building := _coat_needs_build(product_id)
	if building:
		_applying = true
		showed_applying = true
		status.text = "applying..."
		if is_inside_tree():
			_layout_panel()
			await get_tree().process_frame
	apply_equipped_looks()
	_applying = false
	status.text = "Selected. Cosmetic only, no gameplay effect." if product_id != Catalog.FREE_LOOK_ID else "Character 1 18617 selected. Always free."
	_update_rows()


func handle(event: InputEvent) -> bool:
	if not is_inside_tree():
		return false
	if event is InputEventKey and event.pressed and not event.echo and panel.visible:
		if event.keycode in [KEY_ESCAPE, KEY_BACK]:
			close_store()
			return true
	if not (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventScreenDrag):
		return panel.visible
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return panel.visible
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return panel.visible
	var idx := int(event.index) if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	if finger == idx:
		if not event is InputEventScreenDrag and not event.pressed:
			finger = -2
		return true
	if event is InputEventScreenDrag or not event.pressed or finger != -2:
		return panel.visible
	var point: Vector2 = event.position
	if panel.visible:
		finger = idx
		if _hit(close_button, point):
			close_store()
		elif confirm_box.visible and _hit(confirm_button, point):
			confirm_buy()
		elif confirm_box.visible and _hit(cancel_button, point):
			cancel_buy()
		elif _hit(restore_button, point):
			restore_purchases()
		else:
			for id in rows:
				var action: Button = rows[id].action
				if _hit(action, point):
					_on_row_action(String(id))
					break
		return true
	if launcher.visible and _hit(launcher, point):
		finger = idx
		open_store()
		return true
	return false


func _on_resized() -> void:
	if is_instance_valid(panel) and panel.visible:
		_layout_panel()


func _prewarm_store_ui() -> void:
	# Shape the banner, footer, and button text once at boot, not on a camp tick.
	_layout_panel()
	_wrap_label(confirm_label, maxf(48.0, panel.size.x - 16.0), 3)
	if is_instance_valid(launcher):
		launcher.get_minimum_size()
	for id in rows:
		var price = rows[id].get("price")
		if price is Label:
			price.get_minimum_size()
		var mark = rows[id].get("mark")
		if mark is Label:
			mark.get_minimum_size()


func _build_launcher() -> void:
	launcher.name = "StoreLauncher"
	launcher.text = "Store"
	launcher.accessibility_name = "Store. Test store, fake billing, no real charge."
	launcher.focus_mode = Control.FOCUS_NONE
	launcher.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(launcher)
	_style_button(launcher)


func _build_panel() -> void:
	panel.name = "StorePanel"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.clip_contents = true
	add_child(panel)
	var hud = world.opening_hud if world else null
	if hud and hud.has_method("_skin"):
		panel.add_theme_stylebox_override("panel", hud._skin(hud.NAVY, hud.AMBER, 16))
	banner.name = "StoreBanner"
	banner.text = Catalog.BANNER
	banner.accessibility_name = Catalog.BANNER
	_style_label(banner, 22, _amber())
	panel.add_child(banner)
	status.name = "StoreStatus"
	status.text = "Cosmetic only, no gameplay effect."
	_style_label(status, 18, _white())
	panel.add_child(status)
	scroll.name = "StoreList"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_child(scroll)
	list.name = "StoreRows"
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(confirm_label, 18, _white())
	confirm_button.text = "Confirm"
	cancel_button.text = "Cancel"
	_style_button(confirm_button)
	_style_button(cancel_button)
	confirm_box.add_child(confirm_label)
	confirm_box.add_child(confirm_button)
	confirm_box.add_child(cancel_button)
	confirm_box.hide()
	panel.add_child(confirm_box)
	restore_button.name = "RestorePurchases"
	restore_button.text = "Restore purchases"
	_style_button(restore_button)
	panel.add_child(restore_button)
	refunds_line.name = "PurchasesAndRefunds"
	refunds_line.text = "Purchases & refunds: this test store uses fake billing. Nothing is sent to Google Play."
	_style_label(refunds_line, 16, _ice())
	panel.add_child(refunds_line)
	confirm_button.pressed.connect(confirm_buy)
	cancel_button.pressed.connect(cancel_buy)
	restore_button.pressed.connect(restore_purchases)
	close_button_setup()


func close_button_setup() -> void:
	close_button.name = "CloseStore"
	close_button.text = "Close"
	close_button.accessibility_name = "Close the test store"
	_style_button(close_button)
	panel.add_child(close_button)
	close_button.pressed.connect(close_store)


func _build_rows() -> void:
	_add_default_row()
	for item in service.shelf():
		_add_product_row(item)


func _add_default_row() -> void:
	var row := _row_root(Catalog.FREE_LOOK_ID)
	var title := Label.new()
	title.text = Catalog.FREE_LOOK_NAME
	_style_label(title, 20, _white())
	var price := Label.new()
	price.name = "Price"
	price.text = "Free"
	price.custom_minimum_size = Vector2(0, 24)
	_style_label(price, 20, _amber())
	var note := Label.new()
	note.text = "Default look. Always free and selectable."
	_style_label(note, 16, _ice())
	var action := _make_action(Catalog.FREE_LOOK_ID)
	row.add_child(title)
	row.add_child(price)
	row.add_child(note)
	row.add_child(action)
	list.add_child(row)
	rows[Catalog.FREE_LOOK_ID] = {"root": row, "price": price, "action": action, "mark": null}


func _add_product_row(item: Dictionary) -> void:
	var id := String(item.id)
	var row := _row_root(id)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	var swatch := ColorRect.new()
	swatch.custom_minimum_size = Vector2(36, 36)
	swatch.color = Color(String(item.tint))
	swatch.accessibility_name = "placeholder tint"
	header.add_child(swatch)
	var title := Label.new()
	title.text = String(item.name)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 20, _white())
	header.add_child(title)
	var price := Label.new()
	price.name = "Price"
	price.text = String(item.price_label)
	price.custom_minimum_size = Vector2(0, 24)
	_style_label(price, 20, _amber())
	var mark := Label.new()
	mark.name = "Placeholder"
	mark.text = "placeholder"
	mark.custom_minimum_size = Vector2(0, 22)
	_style_label(mark, 16, _ice())
	var note := Label.new()
	note.text = "Cosmetic only — no gameplay effect"
	_style_label(note, 16, _white())
	var action := _make_action(id)
	if item.get("placeholder", false) != true:
		mark.text = ""
		mark.visible = false
	row.add_child(header)
	row.add_child(price)
	row.add_child(mark)
	row.add_child(note)
	row.add_child(action)
	list.add_child(row)
	rows[id] = {"root": row, "price": price, "action": action, "mark": mark}


func _row_root(id: String) -> VBoxContainer:
	var row := VBoxContainer.new()
	row.name = "Row_" + id
	row.add_theme_constant_override("separation", 4)
	row.custom_minimum_size = Vector2(0, 132)
	return row


func _make_action(id: String) -> Button:
	var action := Button.new()
	action.name = "Action"
	action.custom_minimum_size = Vector2(0, 56)
	_style_button(action)
	action.pressed.connect(_on_row_action.bind(id))
	return action


func _on_row_action(id: String) -> void:
	if id == Catalog.FREE_LOOK_ID or service.owns(id):
		select_product(id)
		return
	if service.pending.has(id):
		return
	request_buy(id)


func _update_rows() -> void:
	for id in rows:
		var action: Button = rows[id].action
		var product_id := String(id)
		if product_id == Catalog.FREE_LOOK_ID:
			var selected := service.equipped() == Catalog.FREE_LOOK_ID
			action.text = "Selected" if selected else "Select"
			action.disabled = false
			continue
		if not service.billing_open():
			action.text = "Unavailable"
			action.disabled = true
			continue
		if service.pending.has(product_id):
			action.text = "Pending"
			action.disabled = true
		elif service.owns(product_id):
			action.text = "Unequip" if service.wearing(product_id) else "Wear"
			action.disabled = false
		else:
			action.text = "Buy"
			action.disabled = false


func _show_result(result: Dictionary) -> void:
	match String(result.get("state", "")):
		"PURCHASED":
			status.text = "Owned. Cosmetic only, no gameplay effect."
		"PENDING":
			status.text = "Pending. Not granted yet."
		"CANCELLED":
			status.text = "Cancelled. No charge."
		"REJECTED":
			status.text = "Purchase could not be verified. No charge."
		"UNKNOWN_ID", "EMPTY_CATALOG":
			status.text = "That item is not in the store."
		"UNAVAILABLE":
			status.text = "Billing is unavailable. No charge."
		_:
			status.text = "Purchase failed. No charge."


func _layout_panel() -> void:
	if not is_instance_valid(panel):
		return
	var safe := _safe()
	panel.position = safe.position
	panel.size = safe.size
	var pad := 8.0
	var inner_w := maxf(48.0, panel.size.x - pad * 2.0)
	var close_w := minf(96.0, maxf(72.0, inner_w * 0.28))
	var close_h := 56.0
	close_button.position = Vector2(panel.size.x - pad - close_w, pad)
	close_button.size = Vector2(close_w, close_h)
	var banner_w := maxf(48.0, close_button.position.x - pad - 8.0)
	var banner_h := _wrap_label(banner, banner_w, 3)
	banner.position = Vector2(pad, pad)
	banner.size = Vector2(banner_w, banner_h)
	var header_bottom := maxf(close_button.position.y + close_h, banner.position.y + banner_h)
	var status_h := _wrap_label(status, inner_w, 2)
	status.position = Vector2(pad, header_bottom + 6.0)
	status.size = Vector2(inner_w, status_h)
	var restore_h := 56.0
	var refunds_h := _wrap_label(refunds_line, inner_w, 3)
	var confirm_h := 0.0
	if confirm_box.visible:
		confirm_h = _wrap_label(confirm_label, inner_w, 3) + 56.0 + 56.0 + 8.0
	var footer_h := confirm_h + restore_h + refunds_h + 12.0
	var scroll_y := status.position.y + status_h + 8.0
	var limit := panel.size.y - pad
	var footer_y := limit - footer_h
	if footer_y < scroll_y + 48.0:
		footer_y = minf(scroll_y + 48.0, maxf(scroll_y, limit - restore_h - 28.0))
		footer_h = maxf(restore_h + 24.0, limit - footer_y)
		refunds_h = maxf(24.0, footer_h - confirm_h - restore_h - 12.0)
	scroll.position = Vector2(pad, scroll_y)
	scroll.size = Vector2(inner_w, maxf(40.0, footer_y - scroll_y - 6.0))
	var cursor := footer_y
	if confirm_box.visible:
		confirm_box.position = Vector2(pad, cursor)
		confirm_box.size = Vector2(inner_w, minf(confirm_h, maxf(24.0, limit - cursor)))
		cursor = minf(limit - restore_h - refunds_h - 8.0, cursor + confirm_box.size.y)
	restore_button.position = Vector2(pad, cursor)
	restore_button.size = Vector2(inner_w, restore_h)
	cursor += restore_h + 4.0
	refunds_line.position = Vector2(pad, cursor)
	refunds_line.size = Vector2(inner_w, refunds_h)
	for control in [close_button, banner, status, scroll, restore_button, refunds_line]:
		_fit_inside(control, limit)
	if confirm_box.visible:
		_fit_inside(confirm_box, limit)
	list.custom_minimum_size = Vector2(maxf(40.0, inner_w - 12.0), 0)
	for child in list.get_children():
		child.custom_minimum_size.x = list.custom_minimum_size.x


func _fit_inside(control: Control, limit: float) -> void:
	if control.position.y < 0.0:
		control.position.y = 0.0
	if control.position.y >= limit:
		control.position.y = maxf(0.0, limit - 24.0)
	if control.position.y + control.size.y > limit:
		control.size.y = maxf(22.0, limit - control.position.y)
	var edge := panel.size.x - 8.0
	if control.position.x < 0.0:
		control.position.x = 0.0
	if control.position.x + control.size.x > edge:
		control.size.x = maxf(24.0, edge - control.position.x)


func _wrap_label(label: Label, width: float, max_lines: int) -> float:
	# Godot 4.7 autowrap grows a Label to about the viewport height. Keep it off
	# and size the line from the real string width so the control stays in the panel.
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	var points := int(label.get_theme_font_size("font_size"))
	if points < 10 or points > 40:
		points = 20
	var line_h := float(points) + 8.0
	var lines := 1
	var font := label.get_theme_font("font")
	if font != null and width >= 32.0 and not label.text.is_empty():
		var wide := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		if wide > width and width > 0.0:
			lines = mini(max_lines, int(ceil(wide / maxf(width, 1.0))))
	return float(maxi(lines, 1)) * line_h


func _safe() -> Rect2:
	if world and world.opening_hud and world.opening_hud.has_method("_safe_rect"):
		return world.opening_hud._safe_rect()
	var area := get_viewport_rect()
	return area.grow(-16.0) if area.size.x > 64.0 else area


func _store_path() -> String:
	var save = world.field_save if world and ("field_save" in world) else null
	if save and ("native_profile" in save) and save.native_profile:
		return "user://field-store.cfg"
	if save and ("directory" in save) and not String(save.directory).is_empty():
		return String(save.directory).path_join("field-store.cfg")
	return "user://field-store.cfg"


func _style_button(button: Button) -> void:
	var hud = world.opening_hud if world else null
	if hud and hud.has_method("_action"):
		hud._action(button, hud.NAVY, hud.AMBER, hud.WHITE)
		for state in ["normal", "pressed", "hover", "hover_pressed"]:
			var skin := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			if skin == null:
				continue
			skin.expand_margin_top = 0
			skin.expand_margin_bottom = 0
			skin.expand_margin_left = 0
			skin.expand_margin_right = 0
			skin.content_margin_left = 8
			skin.content_margin_right = 8
			skin.content_margin_top = 4
			skin.content_margin_bottom = 4
			button.add_theme_stylebox_override(state, skin)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _style_label(label: Label, points: int, tint: Color) -> void:
	var hud = world.opening_hud if world else null
	if hud and hud.has_method("_type"):
		hud._type(label, points, tint)
	else:
		label.add_theme_font_size_override("font_size", points)
		label.add_theme_color_override("font_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _hit(control: Control, point: Vector2) -> bool:
	return is_instance_valid(control) and control.visible and control.get_global_rect().has_point(point)


func _amber() -> Color:
	return world.opening_hud.AMBER if world and world.opening_hud else Color("#ffcb76")


func _white() -> Color:
	return world.opening_hud.WHITE if world and world.opening_hud else Color("#f5f6ed")


func _ice() -> Color:
	return world.opening_hud.ICE if world and world.opening_hud else Color("#7396a9")


func apply_equipped_looks() -> void:
	_apply_hero_coat()
	_apply_vehicle("truck", service.truck_paint(), "_truck_applied")
	_apply_vehicle("garage", service.garage_paint(), "_garage_applied")


func _apply_hero_coat() -> void:
	var hero := _hero()
	var id := service.equipped()
	var item := service.catalog.get_item(id)
	var wear := not item.is_empty() and String(item.kind) == "coat" and service.owns(id)
	if not wear:
		if _coat_applied:
			if _wardrobe() != null:
				_wardrobe().apply_coat("")
			else:
				Paint.clear_coat(hero)
			_coat_applied = false
		return
	var shell := Color(String(item.get("shell", item.tint)))
	var accent := Color(String(item.get("accent", item.tint)))
	var value_scale := float(item.get("value_scale", 1.0))
	var value_min := float(item.get("value_min", 0.0))
	var value_max := float(item.get("value_max", 1.0))
	var mask := Paint.prepare_coat_mask(Paint.resolve_coat_mask(item), _albedo_tex(hero))
	if mask == null:
		return
	if _wardrobe() != null:
		_coat_applied = _wardrobe().apply_coat(id, shell, accent, mask, value_scale, value_min, value_max)
	else:
		_coat_applied = Paint.apply_coat(hero, shell, accent, mask, value_scale, value_min, value_max)


func _apply_vehicle(variant: String, product_id: String, flag: String) -> void:
	var model := _vehicle_model(variant)
	var item := service.catalog.get_item(product_id)
	var wear := model != null and not item.is_empty() and service.owns(product_id)
	if not wear:
		if bool(get(flag)) and model != null:
			Art.clear_paint(model, variant)
			set(flag, false)
		return
	set(flag, Art.apply_paint(model, variant, Color(String(item.tint))) > 0)


func _coat_needs_build(product_id: String) -> bool:
	if Paint.has_derived_mask():
		return false
	var item := service.catalog.get_item(product_id)
	if item.is_empty() or String(item.get("kind", "")) != "coat" or not service.owns(product_id):
		return false
	return _albedo_tex(_hero()) != null


func _albedo_tex(hero: Node) -> Texture2D:
	var mesh_node := Paint.coat_mesh(hero)
	if mesh_node == null or mesh_node.mesh == null or mesh_node.mesh.get_surface_count() < 1:
		return null
	var base := mesh_node.mesh.surface_get_material(0)
	if base is StandardMaterial3D:
		return (base as StandardMaterial3D).albedo_texture
	return null


func _hero() -> Node:
	if world != null and "hero_model" in world and is_instance_valid(world.hero_model):
		return world.hero_model
	return null


func _wardrobe():
	if world != null and "player_wardrobe" in world and world.player_wardrobe != null and world.player_wardrobe.has_method("apply_coat"):
		return world.player_wardrobe
	return null


func _vehicle_model(variant: String) -> Node3D:
	if world == null or not ("snow_truck" in world) or world.snow_truck == null:
		return null
	var truck = world.snow_truck
	if variant == "truck" and "art" in truck and is_instance_valid(truck.art):
		return truck.art
	if variant == "garage" and "garage" in truck and is_instance_valid(truck.garage):
		return truck.garage
	return null


func _journal() -> Dictionary:
	if world == null or not ("inventory" in world) or world.inventory == null:
		return {}
	var journal: Variant = world.inventory.settlement if "settlement" in world.inventory else {}
	return journal if journal is Dictionary else {}
