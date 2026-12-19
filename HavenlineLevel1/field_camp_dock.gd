extends Control


const Account = preload("res://account/account_session.gd")
const Replica = preload("res://account/account_replica.gd")
var camp_tips
var sound_panel: PopupPanel
var planning_panel: PopupPanel

func planning_open() -> bool:
	return is_instance_valid(planning_panel) and planning_panel.visible

func sound_settings_open() -> bool:
	return is_instance_valid(sound_panel) and sound_panel.visible

var account_notice := ""
var replica
const P = preload("res://field_progression.gd")
const Crew = preload("res://field_crew.gd")
const Aurora = preload("res://field_aurora.gd")
const TYPE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const PAPER = Color("#fbf1e8")
const INK = Color("#142236")
const MUTED = Color("#5b656e")
const ORANGE = Color("#ff6907")


const GLYPHS = {
	"Camp": preload("res://assets/field_ui/modern/camp.png"), 
	"Storage": preload("res://assets/field_ui/modern/storage.png"), 
	"Survivors": preload("res://assets/field_ui/modern/survivors.png")}
const WORKSHOPS: = {"meat": ["Cooker", "raw meat", "cooked meat"], "wood": ["Saw bench", "wood", "planks"], "stone": ["Quarry drill", "stone", "stone blocks"]}
var world
var hud
var tab: = ""
var active_tab: = "Camp"
var tracking: = ""
var tracking_name: = ""
var workshop_kind: = ""
var nav: = Panel.new()
var build: = TextureButton.new()
var pack_button: = Button.new()
var sheet: = Panel.new()
var title: = Label.new()
var subtitle: = Label.new()
var close: = Button.new()
var actions: = VBoxContainer.new()
var tabs: Dictionary = {}
var commands: Array = []
var finger: = -2
var sheet_key: = ""
var list_page: = 0
var replay_tip := 0
var poll_time: = 0.0
var colors: Dictionary = Aurora.LIGHT
var build_panel: = Panel.new()
var build_caption: = Label.new()
var build_icon: = Polygon2D.new()

func face(fill: Color, edge: Color, r: = 13) -> StyleBoxFlat:
	var skin: = StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(r)
	skin.shadow_color = Color("#16253626")
	skin.shadow_size = 3
	skin.shadow_offset = Vector2(0, 2)
	return skin

func configure(host, owner_hud) -> void :
	world = host
	hud = owner_hud
	camp_tips = preload("res://tips/camp_tips.gd").new()
	camp_tips.install(self)
	name = "CampNavigation"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(nav)
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_theme_stylebox_override("panel", face(PAPER, Color("#c5bdbe")))
	for key: String in GLYPHS:
		var button: = Button.new()
		button.name = key
		button.text = ""
		button.icon = null
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 31)
		button.add_theme_constant_override("h_separation", 8)
		button.add_theme_font_override("font", TYPE)
		button.add_theme_font_size_override("font_size", 24)
		button.add_theme_color_override("font_color", INK)
		button.add_theme_color_override("font_hover_color", INK)
		button.add_theme_color_override("icon_normal_color", Color.WHITE)
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		button.accessibility_name = key
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nav.add_child(button)
		button.pressed.connect(toggle.bind(key))
		tabs[key] = button
		var group: = HBoxContainer.new()
		group.name = "TabLabel"
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.alignment = BoxContainer.ALIGNMENT_CENTER
		group.add_theme_constant_override("separation", 9)
		button.add_child(group)
		var glyph: = TextureRect.new()
		glyph.texture = GLYPHS[key]
		glyph.custom_minimum_size = Vector2(30.0, 32.0)
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_child(glyph)
		var caption: = Label.new()
		caption.text = key
		caption.add_theme_font_override("font", TYPE)
		caption.add_theme_font_size_override("font_size", 24)
		caption.add_theme_color_override("font_color", INK)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_child(caption)
		group.minimum_size_changed.connect(reflow, CONNECT_DEFERRED)
		if key != "Camp":
			var divider: = ColorRect.new()
			divider.name = "Divider"
			divider.color = Color("#c5bcbc")
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(divider)
		var active: = ColorRect.new()
		active.name = "Active"
		active.color = ORANGE
		active.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(active)
	add_child(build)
	build.name = "Build"
	build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build.add_child(build_panel)
	build_caption.text = "Build"
	build_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	build_caption.add_theme_font_override("font", TYPE)
	build_caption.add_theme_font_size_override("font_size", 28)
	build_caption.add_theme_color_override("font_color", Aurora.BUILD_INK)
	build_panel.add_child(build_caption)

	build_icon.polygon = PackedVector2Array([Vector2(-12, -5), Vector2(10, -5), Vector2(10, 4), Vector2(1, 4), 
		Vector2(1, 16), Vector2(-4, 16), Vector2(-4, 4), Vector2(-12, 4)])
	build_icon.rotation = - 0.73
	build_icon.color = Aurora.BUILD_INK
	build_panel.add_child(build_icon)
	build.ignore_texture_size = true
	build.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	build.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build.accessibility_name = "Build. View available plots and camp equipment."
	build.pressed.connect(toggle.bind("Build"))
	add_child(pack_button)
	pack_button.name = "ViewResourceBalances"
	pack_button.accessibility_name = "View carried resources and workshop stock"
	pack_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for state: String in ["normal", "hover", "pressed", "disabled"]: pack_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pack_button.pressed.connect(toggle.bind("Pack"))
	add_child(sheet)
	sheet.name = "CampContext"
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_theme_stylebox_override("panel", face(PAPER, Color("#c7babb")))
	sheet.add_child(title)
	title.add_theme_font_override("font", TYPE)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", INK)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(subtitle)
	subtitle.add_theme_font_override("font", TYPE)
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", MUTED)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet.add_child(actions)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_theme_constant_override("separation", 5)
	sheet.add_child(close)
	close.name = "Close"
	close.text = "×"
	close.accessibility_name = "Close details"
	close.add_theme_font_size_override("font_size", 31)
	close.add_theme_color_override("font_color", INK)
	close.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	close.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close.pressed.connect(dismiss)
	sheet.hide()
	apply_aurora(colors)
	reflow()

func apply_aurora(palette: Dictionary) -> void :
	colors = palette
	nav.add_theme_stylebox_override("panel", face(colors.panel, colors.edge))
	sheet.add_theme_stylebox_override("panel", face(colors.solid, colors.edge))
	title.add_theme_color_override("font_color", colors.ink)
	subtitle.add_theme_color_override("font_color", colors.muted)
	close.add_theme_color_override("font_color", colors.ink)
	build_panel.add_theme_stylebox_override("panel", face(Aurora.BUILD, Color("#b4683c")))
	for button: Button in tabs.values():
		var group: = button.get_node("TabLabel")
		group.get_child(1).add_theme_color_override("font_color", colors.ink)
		Aurora.tint_icon(group.get_child(0), colors.ink)
		button.get_node("Active").color = colors.accent
	for pair in commands: Aurora.button(pair[0], colors)

func dismiss(offer_choice: = true) -> void :
	var focus: = get_viewport().gui_get_focus_owner()
	var leaving_roster: = tab == "Characters" and is_instance_valid(focus) and sheet.is_ancestor_of(focus)
	var leaving_pack: = tab == "Pack" and offer_choice
	tab = ""
	sheet.hide()
	reflow()
	if leaving_roster: tabs.Camp.grab_focus()
	if leaving_pack:
		var compass = hud.get_node_or_null("HomeCompass")
		if compass and compass.can_offer_cargo_choice(): compass.show_cargo_choice()

func toggle(key: String) -> void :
	if tab == key:
		dismiss()
		return
	if camp_tips and camp_tips.card: camp_tips.dismiss()
	active_tab = key
	list_page = 0
	tab = key
	# The paged Camp sheet must cover the Storehouse compass on short covers.
	sheet.z_index = 1 if key == "Camp" else 0
	sheet_key = ""
	sheet.show()
	refresh()
	reflow()

func _entry(label: String, id: String) -> Array: return [label, id]

func offer_copy(id: String) -> String:
	var price := P.price_text(world.inventory.remaining(id))
	return P.offer_title(id) if price.is_empty() else P.offer_title(id) + "  ·  " + price

func _plot_options(list: Array) -> void:
	for plot: Dictionary in world.plot_purchase.offers():
		var label: String = world.plot_purchase.Plots.title(plot.offer_id)
		list.append(_entry(label + "  ·  " + world.CampCatalog.LOCKED_COPY, "plot_gems:" + str(plot.offer_id)))


static func counted_goods(amount: int, one: String, many: String) -> String:
	return "%d %s" % [amount, one if amount == 1 else many]

func _raw_balance_lines(book, balances: Dictionary, width: = INF) -> PackedStringArray:
	var lines: = PackedStringArray()
	var counts: = PackedStringArray()
	var point_size: = subtitle.get_theme_font_size("font_size")
	for kind: String in book.KINDS:
		var amount := int(balances.get(kind, 0))
		if kind not in book.ORIGINAL_KINDS and amount == 0: continue
		var entry: = "%d %s" % [book.display_units(kind, amount), str(book.TITLES[kind]).to_lower()]
		var row: = "   ·   ".join(counts) + "   ·   " + entry
		if not counts.is_empty() and (counts.size() == 3 or TYPE.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x > width):
			lines.append("   ·   ".join(counts))
			counts.clear()
		counts.append(entry)
	if not counts.is_empty(): lines.append("   ·   ".join(counts))
	return lines

func refresh() -> void :
	if tab.is_empty() or not world.field_ready: return
	var book = world.inventory
	var journal: Dictionary = book.settlement
	var description: = ""
	var list: Array = []
	match tab:
		"Pets":
			title.text = "Pets"
			description = "Choose one companion."
			for id in ["pet_dog","pet_owl"]:
				var label: String = world.Pets.catalog.pets[id].name
				if world.pets.is_owned(id):
					var active: bool = id==world.pets.active_pet()
					list.append(_entry(("Unequip " if active else "Equip ")+label,"pet_none" if active else id))
				else:
					var level := 3 if id=="pet_dog" else 7
					var waiting: bool = book.world_state.get("pending_level_rewards",{}).has(str(level))
					var status := "Cache pending" if waiting else "Level %d Cache" % level
					description += "\n%s  ·  %s" % [label,status]
		"Pack":
			title.text = "Carried resources"
			var available_width: = minf(465.0, hud._safe_rect().size.x - 8.0) - 40.0
			var lines: = _raw_balance_lines(book, world.carry.carried_raw(), available_width)
			var hand: Dictionary = book.hand_goods()
			lines.append("%s   ·   %s" % [counted_goods(hand.planks, "plank", "planks"), counted_goods(hand.blocks, "block", "blocks")])
			# No currency symbol. A zero balance is omitted so the sheet never reads as a store price.
			var meal_line := "%d cooked meat" % hand.meal
			if int(hand.money) != 0:
				meal_line += "   ·   %d marks" % int(hand.money)
			lines.append(meal_line)
			lines.append("Axe damage %d" % P.axe_hit_damage(book.equipped_axes()))
			var truck: Dictionary = world.snow_truck.visible_cargo()
			if not truck.is_empty():
				lines.append("Truck cargo")
				lines.append_array(_raw_balance_lines(book, truck, available_width))
			var compass = hud.get_node_or_null("HomeCompass")
			if compass and compass.can_offer_cargo_choice(): lines.append(compass.CARGO_CHOICE)
			description = "\n".join(lines)
			list.append(_entry("Storage details", "storage_details"))
			list.append(_entry("Store", "store"))
			list.append(_entry("Missions", "Missions"))
		"Accessibility":
			title.text = "Accessibility"
			var commit := str(ProjectSettings.get_setting("havenline/build/commit", ""))
			var date := str(ProjectSettings.get_setting("havenline/build/date", ""))
			description = "build %s · %s" % [commit,date] if commit.length() == 7 and date.length() == 10 else "build dev"
			list.append(_entry("Sound & accessibility","sound_settings"))
			list.append(_entry("HUD size  ·  " + ("Large" if world.access.values.large_ui else "Standard"), "access:large_ui"))
			list.append(_entry("Reduced motion  ·  " + ("On" if world.access.values.reduced_motion else "Off"), "access:reduced_motion"))
			list.append(_entry("Gameplay captions  ·  " + ("On" if world.access.values.captions else "Off"), "access:captions"))
			list.append(_entry("Joystick side  ·  " + ("Right" if world.access.values.right_stick else "Left"), "access:right_stick"))
			list.append(_entry("Appearance  ·  " + world.access.appearance, "appearance"))
			list.append(_entry("Camp tips","tips_open"))
			list.append(_entry("Replay tips", "tutorial_replay"))
			if Account.shared().config.can_link(): list.append(_entry("Account", "account"))
		"Account":
			title.text = "Account"
			var account = Account.shared()
			description = account_notice
			if description.is_empty() and _cloud_choice_pending(account):
				description = "Cloud progress found. Restore it, or keep this device."
			list.append_array(_account_entries(account))
		"Delete account":
			title.text = "Delete online account?"
			description = "Permanently delete the online account and cloud progress. Local progress stays on this device."
			list.append(_entry("Cancel", "account"))
			list.append(_entry("Delete permanently", "account_confirm"))
		"Tutorial skip":
			title.text = "Skip tutorial?"
			description = "You can replay tips in Accessibility."
			list.append(_entry("Keep tips", "tutorial_keep"))
			list.append(_entry("Skip tips", "tutorial_confirm"))
		"Camp tips":
			title.text = "Camp tips"
			description = "Short hints during Levels 3–10."
			list.append(_entry("Camp tips  ·  "+("On" if camp_tips.enabled else "Off"),"tips_toggle"))
			list.append(_entry("Replay camp tips","tips_reset"))
			list.append(_entry("Back","accessibility"))
		"Tutorial replay":
			title.text = "Replay tips"
			var tips: Array = world.tutorial.PROMPTS.values()
			description = str(tips[replay_tip])
			if replay_tip > 0:
				list.append(_entry("Previous tip", "tutorial_previous"))
			if replay_tip < tips.size() - 1:
				list.append(_entry("Next tip", "tutorial_next"))
			list.append(_entry("Done", "accessibility"))
		"Camp":
			title.text = "Snow camp" if world.camp_active else "Found your camp"
			description = "Level %d  •  %d camp purchases" % [journal.level, book.build_order.size()]
			list.append(_entry("Guide to camp" if world.camp_active else "Find the hearth plot", "home"))
			list.append(_entry("Accessibility", "accessibility"))
			if world.camp_active: list.append(_entry("Move equipment", "move"))
			if world.shore_catch.working(): list.append(_entry("Fishing dock", "fishing"))
			_plot_options(list)
			if book.complete(P.SECOND):
				list.append(_entry("Workshops", "workshops"))
				for id in [P.GARAGE, P.TRUCK]:
					if book.offer_open(id): list.append(_entry(offer_copy(id), id))
			if not world.player_wardrobe.CHARACTERS.is_empty():
				list.append(_entry("Choose character", "character_open"))
			list.append(_entry("Camp overview", "overview"))
		"Gems":
			title.text = world.plot_purchase.Plots.title(world.plot_purchase.selected_offer)
			description = world.CampCatalog.LOCKED_COPY + "\n" + world.plot_purchase.message
			if world.plot_purchase.quote.is_empty(): list.append(_entry("Check Gem price", "plot_gems_retry"))
			else: list.append(_entry("Confirm Gem purchase", "plot_gems_confirm"))
		"Fishing":
			title.text = "Fishing dock"
			var catch_run = world.shore_catch
			description = "%d carried · %d in the crate · %d at the cooker" % [catch_run.carried_count, catch_run.ready_count, catch_run.raw_inlet]
			if catch_run.in_transit: description += "\nCatch on the belt to the cooker’s west inlet"
			if catch_run.can_cast(): list.append(_entry("Cast from the rack", "fish_cast"))
			else: list.append(_entry("Guide to the rack", "fish_rack"))
			if catch_run.can_unload(): list.append(_entry("Load the catch crate", "fish_unload"))
			else: list.append(_entry("Guide to the crate", "fish_crate"))
		"Workshops":
			title.text = "Workshops"
			for raw: String in WORKSHOPS:
				if book.is_machine_owned(raw): list.append(_entry(WORKSHOPS[raw][0], "workshop:" + raw))
				elif book.offer_open(P.MACHINES[raw]):
					var id: String = P.MACHINES[raw]
					list.append(_entry(offer_copy(id), id))
		"Workshop":
			var names: Array = WORKSHOPS[workshop_kind]
			title.text = names[0]
			if world.encounters.is_machine_down(workshop_kind):
				description = "Damaged. Rebuild before operating."
			else:
				description = "Load %s at the input. Collect %s at the output." % [names[1], names[2]]
				var operator = world.settlement_loop.works
				var here: bool = operator.can_operate(workshop_kind)
				var mode: = "Switch to manual handoff" if operator.automatic_handoff(workshop_kind) else "Switch to walk-up handoff"
				list.append(_entry(mode, "machine_mode:" + workshop_kind))
				var rules = world.settlement_loop.Rules
				var ready: int = rules.waiting_roasts(journal) if workshop_kind == "meat" else rules.Logistics.rack(journal, workshop_kind)
				if here and world.carry.available_to_station(workshop_kind) > 0 and world.settlement_loop.available_to_feeder(workshop_kind):
					list.append(_entry("Load from pack", "machine_load:" + workshop_kind))
				else: list.append(_entry("Guide to input", "machine_input:" + workshop_kind))
				if here and ready > 0:
					list.append(_entry("Collect output  ·  %d" % ready, "machine_take:" + workshop_kind))
				else: list.append(_entry("Guide to output", "machine_output:" + workshop_kind))
			list.append(_entry("All workshops", "workshops"))
		"Characters":
			title.text = "Choose character"
			var current: int = world.player_character()
			for number in world.player_wardrobe.choices():
				var label: String = world.player_wardrobe.display_name(number)
				if number == current: label += "  ·  Active"
				list.append(_entry(label, "character_" + str(number)))
		"Storage":
			var tier: int = P.house_tier(book)
			title.text = ["Storage house", "Starter storehouse", "Reinforced storehouse", "Advanced storehouse"][clampi(tier, 0, 3)]
			if tier:
				var summary_width: = minf(465.0, hud._safe_rect().size.x - 8.0) - 40.0
				description = "\n".join(_raw_balance_lines(book, book.stored, summary_width))
				var stock: Dictionary = book.house_goods()
				description += "\n%d planks   ·   %d blocks   ·   %d meals   ·   $%d" % [stock.planks, stock.blocks, stock.meal, stock.money]
				description += "\nStop beside a stocked shelf to collect."
				list.append(_entry("Guide to loading apron", "depot"))
			else: description = "A camp expansion opens the first storage purchase."
			var stage: = P.next_storage(book)
			if not stage.is_empty() and book.offer_open(stage): list.append(_entry(P.TITLES[stage] + "  ·  " + P.price_text(book.remaining(stage)), stage))
			if list.is_empty(): list.append(_entry("Find next camp purchase", "project"))
		"Survivors":
			title.text = "Camp crew"
			if journal.rescued:
				var duty: = str(world.survivor.phase).replace("_", " ").capitalize()
				description = duty + "  •  " + str(journal.worker_deliveries) + " deliveries"
				list.append(_entry("Find survivor", "worker"))
				if world.player_character() != 1 and world.survivor.can_defend():
					var selected: bool = world.player_wardrobe.companion_selected
					list.append(_entry("Use forester" if selected else "Use Character 1", "companion_0" if selected else "companion_1"))
			elif journal.survivor_paid:
				description = "Rescue is funded. Meet the survivor in the field."
				list.append(_entry("Find survivor", "worker"))
			elif world.camp_active:
				var due: = maxi(0, int(book.survivor_cost) - int(journal.survivor_wood))
				description = "Rescue plot  ·  " + str(P.units(due)) + " wood left"
				list.append(_entry("Find the rescue plot", "rescue"))
			else:
				description = "Found the camp to open the rescue plot."
				list.append(_entry("Find the hearth plot", "home"))
			if world.camp_active and Crew.owns_owl(journal):
				description += "\nOwl companion · " + str(journal.owl_hits) + " hits"
		"Build":
			title.text = "Build"
			description = ""
			for id: String in [P.GARAGE, P.TRUCK]:
				if book.offer_open(id):
					list.append(_entry(offer_copy(id), id))
			if not list.is_empty(): description = "Stand by the vehicle plot to pay from your pack or storehouse."
			if book.campaign and journal.level >= 11:
				list.push_front(_entry("Daily goals", "daily_goals"))
				list.push_front(_entry("Level %d work orders" % journal.level, "world_01_works"))
			for id: String in book.costs:
				if not book.offer_open(id): continue
				if id in P.STORAGE and id != P.next_storage(book): continue
				if id in P.LINES or id in P.ADDITIONAL_AXES or id in [P.GARAGE, P.TRUCK]: continue
				list.append(_entry(offer_copy(id), id))
				if list.size() >= 3: break
			if world.camp_active and not journal.survivor_paid and list.size() < 3:
				list.append(_entry("Rescue survivor  ·  " + str(P.units(maxi(0, int(book.survivor_cost) - int(journal.survivor_wood)))) + " wood", "rescue"))
			var inside: bool = world.camp_active and world.field_env.is_inside_camp(world.actor.global_position)
			if inside:
				for id: String in P.ADDITIONAL_AXES:
					if book.offer_open(id):
						list.append(_entry(offer_copy(id), id))
				for line: String in P.LINES:
					if book.offer_open(line): list.append(_entry(P.TITLES[line] + "  ·  " + P.price_text(book.remaining(line)), line))
			if world.camp_active: list.append(_entry("Move equipment", "move"))
			if world.shore_catch.working(): list.append(_entry("Fishing dock", "fishing"))
			_plot_options(list)
			if list.is_empty(): description = "All available camp purchases are complete."

	var safe: Rect2 = hud._safe_rect()
	var target: = touch_height(safe)
	if tab == "Pack": list.append(_entry("Pets","pets"))
	var description_height: = 0.0 if description.is_empty() else 30.0 * description.split("\n").size() + 7.0
	if description.length() > 45 and not description.contains("\n"): description_height += 24.0
	var usable: float = hud.dock_pane(safe).size.y - target - 30.0 - maxf(63.0, target) - description_height
	var slots: = maxi(2, floori(usable / (maxf(57.0, target) + 5.0)))
	if list.size() > slots:
		var per_page: = slots - 1
		var pages: = ceili(float(list.size()) / per_page)
		list_page = posmod(list_page, pages)
		list = list.slice(list_page * per_page, (list_page + 1) * per_page)
		list.append(_entry("More  ·  %d of %d" % [list_page + 1, pages], "list_next"))
	else:
		list_page = 0
	var state: = str([tab, title.text, description, list])
	if sheet_key == state: return
	var preferred_focus: = ""
	if tab == "Characters":
		var prior: = get_viewport().gui_get_focus_owner()
		for pair in commands:
			if pair[0] == prior and pair[1] != "list_next": preferred_focus = pair[1]
	sheet_key = state
	if tab in ["Pack", "Storage"]:
		subtitle.size.x = minf(465.0, safe.size.x - 8.0) - 40.0
	subtitle.text = description
	subtitle.accessibility_name = description if tab in ["Pack", "Pets", "Storage", "Tutorial skip", "Tutorial replay"] else ""
	subtitle.visible = not description.is_empty()
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	commands.clear()
	for item in list:
		var row: = Button.new()
		row.text = str(item[0]) + "   ›"
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.clip_text = true
		row.custom_minimum_size = Vector2(0, 57)
		row.accessibility_name = item[0]
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_font_override("font", TYPE)
		row.add_theme_font_size_override("font_size", 23)
		Aurora.button(row, colors)
		actions.add_child(row)
		commands.append([row, item[1]])
		row.pressed.connect(choose.bind(str(item[1])))
	reflow()
	if tab == "Characters" and not commands.is_empty():
		var focus_row: Button = commands[0][0]
		var focus_loop: Array[Control] = [close]
		for command in commands:
			focus_loop.append(command[0])
			if command[1] == preferred_focus: focus_row = command[0]
		for index in focus_loop.size():
			var row: = focus_loop[index]
			row.focus_previous = row.get_path_to(focus_loop[posmod(index - 1, focus_loop.size())])
			row.focus_next = row.get_path_to(focus_loop[(index + 1) % focus_loop.size()])
			row.focus_neighbor_top = row.focus_previous
			row.focus_neighbor_bottom = row.focus_next
		focus_row.grab_focus()

func _account_entries(account) -> Array:
	var rows: Array = []
	if account.state() == "linked_google":
		if account.replica_adapter != null:
			if _cloud_choice_pending(account):
				rows.append(_entry("Restore cloud progress", "account_restore_cloud"))
				rows.append(_entry("Keep this device", "account_keep_device"))
			else:
				rows.append(_entry("Sync progress", "account_sync"))
		rows.append(_entry("Sign out", "account_out"))
		rows.append(_entry("Delete online account", "account_delete"))
	elif account.signed_out:
		rows.append(_entry("Play as guest", "account_guest"))
	else:
		rows.append(_entry("Link Google", "account_link"))
	rows.append(_entry("Back", "accessibility"))
	return rows

func _replica():
	var account = Account.shared()
	if not replica and account.replica_adapter != null:
		replica = Replica.new(account, account.replica_adapter)
	return replica

## A cloud copy was staged and the player has not chosen yet.
func _cloud_choice_pending(account) -> bool:
	return account.state() == "linked_google" and _replica() != null and _replica().pending_choice(account.user_id()) > 0

func _sync_progress() -> void:
	var account = Account.shared()
	if account.replica_adapter == null or account.state() != "linked_google": return
	_replica().sync(world.inventory, _account_reply)

func _resolve_cloud(choice: String) -> void:
	var account = Account.shared()
	if account.state() != "linked_google" or _replica() == null: return
	_replica().resolve(world.inventory, choice, _apply_cloud_state, _account_reply)

## Writes the verified cloud state through the normal save and migration path
## and reloads the camp from it. The running scene holds the old state, so its
## autosave is switched off first.
func _apply_cloud_state(state: Dictionary) -> bool:
	if not world.persist_requested or world.persist_blocked: return false
	if world.has_method("flush_saves"): world.flush_saves()
	if not Replica.commit_to_save(world.field_save, world.inventory.configured_costs, state): return false
	world.persist_requested = false
	var tree = world.get_tree()
	if tree != null and tree.current_scene != null: tree.reload_current_scene.call_deferred()
	return true

func _account_reply(reply: Dictionary) -> void:
	account_notice = {"deleted":"Online account and cloud progress deleted.", "deleted_cleanup_failed":"Account deleted. Clear app data to remove stored credentials.", "synced":"Progress synced.", "conflict":"Cloud and this device differ. Choose which to keep.", "restore_ready":"Cloud progress found. Choose which to keep.", "restored":"Cloud progress restored.", "kept_device":"Keeping this device. Next sync replaces the cloud copy.", "stale_remote":"Cloud progress changed. Sync again to choose.", "invalid_staged":"Cloud copy could not be verified. Sync again.", "restore_failed":"Could not restore. Local progress is unchanged.", "signed_out":"Signed out on this device.", "linked":"Google linked.", "opened":"Finish in your browser.", "requested":"Deletion request received.", "ready":"Guest session ready.", "unsupported":"Deletion requests are unavailable. No request was sent."}.get(reply.result, "Could not finish. Local progress is unchanged.")
	if tab == "Account": refresh()
	if reply.result == "linked": _sync_progress()

func show_return(report: Dictionary) -> void:
	if world.closing or world.persist_blocked or not is_same(report,world.get_meta("away_report",{})): return
	if is_instance_valid(world.boot_warmup) and is_instance_valid(world.boot_warmup.cover):
		world.boot_warmup.cover.tree_exited.connect(show_return.bind(report), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	# If the field needs control, the receipt remains in Work orders.
	if planning_open() or not tab.is_empty() or get_tree().paused or world.world_map.expanded: return
	if world.settlement_loop.completion.active() or world.encounters.raids.clock.phase != "quiet": return
	for enemy in world.enemies:
		if enemy.active and enemy.hp > 0 and (enemy.raid_member or enemy.pursuing): return
	choose("away_report")

func choose(id: String) -> void :
	if id == "overview" or (id in ["world_01_works","daily_goals","away_report"] and world.inventory.campaign and world.inventory.settlement.level >= 11):
		if planning_open(): return
		dismiss(false)
		world._release_field_gestures()
		var scene = load("res://camp_overview/panel.gd") if id == "overview" else load("res://levels/world_orders_panel.gd")
		planning_panel = scene.new()
		if id != "overview": planning_panel.page = id
		planning_panel.open(self)
		return
	if id == "store":
		dismiss(false)
		load("res://store/menu.gd").open_store(world)
		return
	if id == "sound_settings":
		if sound_settings_open(): return
		dismiss(false)
		world._release_field_gestures()
		sound_panel = load("res://settings/settings_panel.gd").new()
		sound_panel.open(self)
		return
	if id == "Missions":
		dismiss(false)
		preload("res://mission_panel.gd").new().open(self, world.inventory)
		return
	if id == "account" or id.begins_with("account_"):
		var account = Account.shared()
		if not account.config.can_link(): return
		if not account.flow_finished.is_connected(_account_reply): account.flow_finished.connect(_account_reply)
		match id:
			"account": toggle("Account")
			"account_link": account.begin_link_google(_account_reply)
			"account_sync": _sync_progress()
			"account_restore_cloud": _resolve_cloud(Replica.CLOUD)
			"account_keep_device": _resolve_cloud(Replica.KEEP_DEVICE)
			"account_guest": account.resume_guest(_account_reply)
			"account_out": _account_reply(account.sign_out())
			"account_delete": toggle("Delete account")
			"account_confirm":
				if tab != "Delete account": return
				toggle("Account")
				account.request_deletion(true, _account_reply)
		return
	if id.begins_with("plot_gems:"):
		world.plot_purchase.request_quote(id.get_slice(":", 1))
		toggle("Gems")
		active_tab = "Camp"
		return
	if id == "plot_gems_retry":
		world.plot_purchase.request_quote()
		refresh()
		return
	if id == "plot_gems_confirm":
		if world.plot_purchase.confirm(): dismiss()
		else: refresh()
		return
	if id == "fishing":
		toggle("Fishing")
		active_tab = "Camp"
		return
	if id in ["fish_cast", "fish_unload"]:
		match id:
			"fish_cast": world.shore_catch.cast_line()
			"fish_unload": world.shore_catch.unload()
		refresh()
		return
	if id in ["tutorial_keep", "tutorial_confirm"] and tab == "Tutorial skip":
		if id == "tutorial_confirm": world.tutorial.finish()
		dismiss()
		world.tutorial.refresh()
		return
	if id == "tutorial_replay" and tab == "Accessibility":
		if world.tutorial.replay_live():
			dismiss()
			world.tutorial.refresh()
		else:
			replay_tip = 0
			toggle("Tutorial replay")
			active_tab = "Camp"
		return
	if id in ["tutorial_previous", "tutorial_next"] and tab == "Tutorial replay":
		replay_tip += 1 if id == "tutorial_next" else -1
		refresh()
		return
	if id == "pets":
		toggle("Pets")
		return
	if tab=="Pets" and id in ["pet_none","pet_dog","pet_owl"]:
		if id=="pet_none": world.pets.unequip()
		else: world.pets.equip(id)
		refresh()
		return
	if id=="tips_open":
		toggle("Camp tips")
		return
	if tab=="Camp tips" and id in ["tips_reset","tips_toggle"]:
		camp_tips.change(id=="tips_reset")
		refresh()
		return
	if id == "appearance":
		if world.change_appearance(): refresh()
		else: hud.show_event_caption("Appearance could not be saved")
		return
	if id == "accessibility":
		toggle("Accessibility")
		active_tab = "Camp"
		world.clear_touch()
		reflow()
		return
	if id.begins_with("access:"):
		if world.change_accessibility(id.get_slice(":", 1)):
			refresh()
		else:
			hud.show_event_caption("Settings could not be saved")
		return
	if id in ["companion_0", "companion_1"]:
		if world.set_companion_character(id == "companion_1"): refresh()
		return
	if id == "list_next":
		list_page += 1
		refresh()
		return
	if id == "workshops":
		if tab != "Workshops": toggle("Workshops")
		active_tab = "Camp"
		return
	if id.begins_with("workshop:"):
		workshop_kind = id.get_slice(":", 1)
		toggle("Workshop")
		active_tab = "Camp"
		return
	if id.begins_with("machine_mode:"):
		world.settlement_loop.works.toggle_handoff(id.get_slice(":", 1))
		refresh()
		return
	if id.begins_with("machine_load:") or id.begins_with("machine_take:"):
		var raw: = id.get_slice(":", 1)
		if id.begins_with("machine_load:"):
			if world.settlement_loop.works.request_machine(raw): dismiss()
		elif world.settlement_loop.exchange.collect_station(raw):
			dismiss()
		return
	if id == "character_open":
		toggle("Characters")
		active_tab = "Camp"
		return
	if id.begins_with("character_"):
		if world.set_player_character(id.trim_prefix("character_").to_int()):
			dismiss()
		return
	dismiss(false)
	if id == "storage_details":
		toggle("Storage")
		return
	if id == "move":
		world.camp_layout.open()
		return
	if id == "project": id = world.next_project if not str(world.next_project).is_empty() else "home"
	if id in P.LINES:
		var automation = world.settlement_loop.conveyors.menu
		if automation.selected != id: automation.select(id)
	var update_orbit_plot: = id in P.ADDITIONAL_AXES or tracking in P.ADDITIONAL_AXES
	tracking_name = {"home": "Camp", "depot": "Storehouse", "worker": "Survivor", "rescue": "Rescue plot", "fish_rack": "Fishing rack", "fish_crate": "Catch crate"}.get(id, P.TITLES.get(id, "Camp"))
	if id.begins_with("machine_"):
		var raw: = id.get_slice(":", 1)
		tracking_name = WORKSHOPS[raw][0] + (" input" if id.begins_with("machine_input:") else " output")
	if not world.camp_active and id == "home": tracking_name = "Camp plot"
	tracking = id
	if update_orbit_plot: world._refresh_field()
	if world.has_method("_refresh_hud_field"): world._refresh_hud_field(false)

func tracked_point() -> Vector3:
	if tracking.begins_with("machine_"):
		var raw: = tracking.get_slice(":", 1)
		if not world.inventory.is_machine_owned(raw): return Vector3.INF
		if raw == "meat":
			return world.lakeshore.apron_position() if tracking.begins_with("machine_input:") else world.lakeshore.output_apron_position()
		return world.processors.apron_position(raw)
	match tracking:
		"fish_rack": return world.shore_catch.rack_at
		"fish_crate": return world.shore_catch.crate_at
		"": return Vector3.INF
		"home":
			return Vector3(1.72, 0, 1.8) if world.camp_active else world.field_env.buy_anchor.global_position
		"depot": return world.depot.apron.global_position
		"worker": return world.survivor.actor.global_position
		"rescue": return world.settlement_loop.works.plot.global_position
	if not world.inventory.offer_open(tracking):
		tracking = ""
		return Vector3.INF
	if tracking == world.depot.offer and world.depot.upgrade_mark.visible:
		return world.depot.upgrade_approach()
	var node: Node3D = world.carry.receivers.get(tracking)
	return node.global_position if is_instance_valid(node) else Vector3.INF

func touch_height(safe: Rect2) -> float:
	if hud.dock_pane(safe) != safe:
		# The sheet and dock share the lower half of a horizontal fold.
		return maxf(hud.min_touch_canvas(), 68.0)
	return maxf(hud.min_touch_canvas(), 96.0 if safe.size.y > safe.size.x * 1.65 else 76.0)

func reflow() -> void :
	if not hud or not is_instance_valid(build) or not nav.is_inside_tree(): return
	var safe: Rect2 = hud._safe_rect()
	pack_button.position = hud.counts_area.position
	pack_button.size = hud.counts_area.size
	var maxw: = minf(safe.size.x, 970.0)
	var build_w: = clampf(maxw * 0.235, 134.0, 197.0)
	var nav_w: = minf(630.0, maxw - build_w - 14.0)
	var h: = 68.0
	var target: = touch_height(safe)
	var x: = safe.get_center().x - (nav_w + build_w + 14.0) * 0.5
	var y: = safe.end.y - h
	if safe.size.x > 1000.0: x = safe.end.x - nav_w - build_w - 14.0
	nav.position = Vector2(x, y + 3.0)
	nav.size = Vector2(nav_w, h - 6.0)
	var left_pane: Rect2 = hud.hud_pane(safe, false)
	var right_pane: Rect2 = hud.hud_pane(safe, true)
	var used: = 0.0
	for key: String in tabs:
		var btn: Button = tabs[key]
		var w: = nav_w * ({"Camp": 0.285, "Storage": 0.335, "Survivors": 0.38}[key] as float)
		if left_pane != safe:
			if key == "Survivors":
				used = right_pane.position.x - x
				w = nav_w - used
			else:
				w = (left_pane.end.x - x) * (0.46 if key == "Camp" else 0.54)
		btn.position = Vector2(used, safe.end.y - target - nav.position.y)
		btn.size = Vector2(w, target)
		used += w
		var group: HBoxContainer = btn.get_node("TabLabel")
		# Share the insets evenly when enlarged text needs some of that space.
		var width := maxf(btn.size.x - 16.0, group.get_combined_minimum_size().x)
		group.position = Vector2((btn.size.x - width) * 0.5, -btn.position.y)
		group.size = Vector2(width, nav.size.y - 3)
		if btn.has_node("Divider"):
			var divider: ColorRect = btn.get_node("Divider")
			divider.position = Vector2(0, 12.0 - btn.position.y)
			divider.size = Vector2(1, nav.size.y - 24.0)
		var active: ColorRect = btn.get_node("Active")
		active.position = Vector2(13.0, nav.size.y - 5.0 - btn.position.y)
		active.size = Vector2(btn.size.x - 26.0, 3.0)
		active.visible = active_tab == key
	build.position = Vector2(x + nav_w + 14.0, safe.end.y - target)
	build.size = Vector2(build_w, target)
	build_panel.position = Vector2(0, y + 3.0 - build.position.y)
	build_panel.size = Vector2(build_w, h - 6.0)
	build_caption.position = Vector2(23, 0)
	build_caption.size = build_panel.size - Vector2(23, 0)
	var caption_points := build_caption.get_theme_font_size("font_size")
	var extra_width := 0.0
	if caption_points != 28:
		extra_width = TYPE.get_string_size(build_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_points).x - TYPE.get_string_size(build_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	build_icon.position = build_panel.size * 0.5 + Vector2(-36 - extra_width * 0.5, -3)
	pack_button.size.y = target
	if not sheet.visible:
		hud._place_event_caption()
		return
	var pane := right_pane if tab == "Build" else left_pane
	var panel_w := minf(465.0, pane.size.x - 8.0)
	var head_height: = maxf(63.0, target)
	var desc_height: = 0.0
	if subtitle.visible:
		desc_height = 30.0 * subtitle.text.split("\n").size() + 7.0
		if subtitle.text.length() > 45 and not subtitle.text.contains("\n"): desc_height += 24.0
	if subtitle.visible and tab in ["Pack", "Storage"]:
		desc_height = maxf(desc_height, subtitle.get_minimum_size().y + 7.0)
	var row_height: = maxf(57.0, target)
	var height: = head_height + desc_height + commands.size() * (row_height + 5.0) + 14.0
	height = minf(height, hud.dock_pane(safe).size.y - target - 12.0)
	var left: = nav.position.x if tab != "Build" else build.position.x + build.size.x - panel_w
	sheet.position = Vector2(clampf(left, pane.position.x, pane.end.x - panel_w), safe.end.y - target - height - 12.0)
	sheet.size = Vector2(panel_w, height)
	title.position = Vector2(20, 9)
	close.position = Vector2(panel_w - target, 0.0)
	close.size = Vector2(target, target)
	subtitle.position = Vector2(20, head_height - 6.0)
	subtitle.size = Vector2(panel_w - 40, desc_height)
	for entry in commands: entry[0].custom_minimum_size.y = row_height
	actions.position = Vector2(14, head_height + desc_height)
	actions.size = Vector2(panel_w - 28.0, maxf(1.0, height - head_height - desc_height - 12.0))
	hud._place_event_caption()

func _process(dt: float) -> void :
	if not world or not world.get("field_ready"): return
	var enabled: bool = not world.camp_layout.active and not world.closing and not world.persist_blocked and world.reset_time <= 0.0
	visible = enabled
	if not enabled:
		finger = -2
		if not tab.is_empty(): dismiss()
		return
	poll_time -= dt
	if poll_time <= 0.0:
		poll_time = 0.2
		if not tab.is_empty(): refresh()

func _notification(what: int) -> void :
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		finger = -2

func handle(event: InputEvent) -> bool:
	if not visible or world.camp_layout.active: return false
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.keycode == KEY_ESCAPE and not tab.is_empty():
		dismiss()
		return true
	if tab == "Characters" and event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A:
		var button: = get_viewport().gui_get_focus_owner() as Button
		if event.is_pressed() and is_instance_valid(button) and sheet.is_ancestor_of(button):
			button.pressed.emit()
		return true
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton): return false
	if event.device == InputEvent.DEVICE_ID_EMULATION: return false
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return false
	var idx: int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	if event is InputEventScreenTouch and event.canceled:
		if idx != finger: return false
		finger = -2
		return true
	if idx == finger:
		if not event is InputEventScreenDrag and not event.pressed: finger = -2
		return true
	if event is InputEventScreenDrag or not event.pressed or finger != -2: return false
	var pt: Vector2 = event.position
	if camp_tips and camp_tips.card and camp_tips.card.get_global_rect().has_point(pt):
		finger = idx
		camp_tips.dismiss()
		return true
	if sheet.visible and sheet.get_global_rect().has_point(pt):
		finger = idx
		if close.get_global_rect().has_point(pt): dismiss();return true
		for pair in commands:
			if pair[0].get_global_rect().has_point(pt): choose(str(pair[1]));break
		return true
	if pack_button.get_global_rect().has_point(pt): finger = idx;toggle("Pack");return true
	if build.get_global_rect().has_point(pt): finger = idx;toggle("Build");return true
	for key: String in tabs:
		if tabs[key].get_global_rect().has_point(pt): finger = idx;toggle(key);return true
	if tab in ["Accessibility", "Camp tips", "Pets", "Tutorial skip", "Tutorial replay"]:
		finger = idx
		dismiss()
		return true
	if not tab.is_empty(): dismiss()
	return false
