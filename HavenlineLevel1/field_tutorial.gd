extends Node

const FINISHED_KEY := "tutorial_finished"
const HIGHLIGHT = preload("res://assets/field_ui/upgrade_glint.svg")
const Settlement = preload("res://field_settlement.gd")
const CAMP_OFFERS := ["expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2", "camp_cooker"]
const LEVEL_TWO_OFFERS := ["L2_project_1", "quarry_drill", "watchtower", "L2_project_2"]
const HEADINGS := {
	"move": "Learn the controls", "tree": "Gather firewood", "cook": "Prepare a meal",
	"serve": "Serve the counter", "survivor_plot": "Pay the rescue", "rescue": "Rescue the survivor",
	"plank": "Mill a plank", "delivery": "Receive a wood delivery", "repair": "Repair the camp",
	"L2_serve": "Complete the Level 2 orders", "continue": "Level 1 complete", "L2_continue": "Level 2 complete",
}
const PROMPTS := {
	"move": "Drag the movement stick to walk.",
	"tree": "Approach the pine, chop it, and collect the wood.",
	"center_hearth": "Bring wood to the hearth pad.",
	"expansion_1": "Pay the camp expansion pad.",
	"storage_wood": "Build the storehouse at its apron.",
	"storage_stone": "Reinforce the storehouse at its upgrade pad.",
	"storage_meat": "Advance the storehouse at its upgrade pad.",
	"expansion_2": "Pay the east camp expansion.",
	"camp_cooker": "Pay the cooker pad.",
	"cook": "Gather meat, then collect a meal from the cooker.",
	"serve": "Take the meal to the customer counter.",
	"survivor_plot": "Bring wood to the survivor's rescue pad.",
	"rescue": "Approach the survivor to rescue them.",
	"orbit_upgrade": "Pay the axe upgrade pad.",
	"saw_bench": "Pay the saw bench pad.",
	"plank": "Bring wood to the saw bench to make a plank.",
	"delivery": "Let the survivor deliver a load of wood.",
	"continue": "Tap Continue to enter Level 2.",
	"L2_project_1": "Pay the first Level 2 works order.",
	"quarry_drill": "Pay the quarry drill pad.",
	"watchtower": "Pay the watchtower pad.",
	"repair": "Repair damaged buildings. Repairs cost wood and stone by damage.",
	"L2_project_2": "Pay the second Level 2 works order.",
	"L2_serve": "Finish the Level 2 customer orders.",
	"L2_continue": "Tap Continue to enter Level 3.",
}

var world
var active_step := ""
var target: Node
var marker := TextureRect.new()
var start_position := Vector3.ZERO
var learned_movement := false
var caption := ""
var skip_touch := -1

func install(host) -> void:
	world = host
	name = "FieldTutorial"
	start_position = world.actor.global_position
	marker.name = "TutorialTarget"
	marker.texture = HIGHLIGHT
	marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	marker.size = Vector2(40, 40)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.opening_hud.add_child(marker)
	world.opening_hud.tutorial_skip.pressed.connect(ask_to_skip)
	refresh()

func _process(_dt: float) -> void:
	refresh()

func finished() -> bool:
	return world.inventory.world_state.get(FINISHED_KEY, false) == true

func finish() -> void:
	if finished() or world.persist_blocked or world.closing: return
	world.inventory.world_state[FINISHED_KEY] = true
	_present("")
	world._persist_world()

func complete_at_level_three() -> void:
	# The caller commits this flag with the earned Level 3 transition.
	world.inventory.world_state[FINISHED_KEY] = true
	_present("")

func ask_to_skip() -> void:
	if finished() or world.persist_blocked or world.closing:
		return
	var dock = world.opening_hud.camp_dock
	if not dock.tab.is_empty():
		return
	world.clear_touch()
	dock.toggle("Tutorial skip")
	dock.active_tab = "Camp"
	refresh()

func replay_live() -> bool:
	if world.inventory.settlement.level > 2 or world.persist_blocked or world.closing:
		return false
	if finished():
		world.inventory.world_state.erase(FINISHED_KEY)
		world._persist_world()
	start_position = world.actor.global_position
	return true

func handle_touch(event: InputEvent) -> bool:
	if event is InputEventScreenDrag:
		return event.index == skip_touch
	if not event is InputEventScreenTouch: return false
	if event.index == skip_touch and not event.pressed:
		skip_touch = -1
		return true
	var button: Button = world.opening_hud.tutorial_skip
	if not (event.pressed and not event.canceled and button.is_visible_in_tree() and button.get_global_rect().has_point(event.position)):
		return false
	skip_touch = event.index
	ask_to_skip()
	return true

var planned_hint := ""

func _level_completion_visible() -> bool:
	var hud = world.opening_hud
	if is_instance_valid(hud.level_continue) and hud.level_continue.visible:
		return true
	if is_instance_valid(hud.level_continue_offline) and hud.level_continue_offline.visible:
		return true
	if is_instance_valid(hud.level_complete_panel) and hud.level_complete_panel.visible:
		return true
	return false

func refresh() -> void:
	var hud = world.opening_hud
	if finished() or world.persist_blocked or world.closing or world.reset_time > 0.0 or world.player_hp <= 0 or world.world_map.expanded or world.camp_layout.active or not hud.camp_dock.tab.is_empty():
		_present("")
		return
	# Level 1/2 completion owns the objective card: hide Skip and show the completion copy
	# even if the tutorial step has not advanced yet.
	if int(world.inventory.settlement.level) <= 2 and _level_completion_visible():
		var done_step := "L2_continue" if int(world.inventory.settlement.level) >= 2 else "continue"
		var done_target: Node = hud.level_continue if is_instance_valid(hud.level_continue) and hud.level_continue.visible else null
		_present(done_step, done_target)
		hud.tutorial_skip.hide()
		return
	var journal: Dictionary = world.inventory.settlement
	if journal.level > 2:
		_present("")
		return
	if journal.level == 2:
		var ready: bool = world.settlement_loop.ready()
		for id: String in LEVEL_TWO_OFFERS:
			if id == "L2_project_2" and not ready:
				var pad: Node3D = world.encounters.raids.sites.repair_pad
				if is_instance_valid(pad) and pad.is_visible_in_tree():
					_present("repair", pad)
					return
			if not world.inventory.complete(id):
				_offer(id)
				return
		if ready:
			_present_continue("L2_continue", hud.level_continue)
		else:
			_present("L2_serve", world.counter.service_point)
		return
	_level_one(journal)

func _level_one(journal: Dictionary) -> void:
	var book = world.inventory
	if not book.complete("center_hearth"):
		if book.carried.wood > 0 or world.carry.incoming("center_hearth", "wood") > 0:
			_offer("center_hearth")
			return
		learned_movement = learned_movement or start_position.distance_to(world.actor.global_position) >= 0.35 or not book.collected.is_empty()
		_present("tree" if learned_movement else "move", world.resource_tree if learned_movement else world.opening_hud.thumbstick)
		return
	for id: String in CAMP_OFFERS:
		if not book.complete(id):
			_offer(id)
			return
	if not journal.survivor_paid and planned_hint.begins_with("Rescue survivor"):
		_present("survivor_plot", world.settlement_loop.works.plot)
		return
	if journal.served == 0:
		if journal.held_meal > 0 or journal.counter_stock > 0 or journal.worker_meal > 0:
			_present("serve", world.counter.service_point)
		elif journal.product_store.meal > 0:
			_present("serve", world.depot.apron)
		elif Settlement.waiting_meals(journal) > 0:
			_present("cook", world.lakeshore.cooker_output)
		elif book.carried.meat > 0 or book.stored.meat > 0 or journal.hoppers.meat > 0:
			_present("cook", world.lakeshore.cooker_input)
		else:
			var wolf: Node3D
			for enemy in world.enemies:
				if is_instance_valid(enemy) and enemy.hp > 0:
					wolf = enemy
					break
			_present("cook", wolf)
		return
	if not journal.survivor_paid:
		_present("survivor_plot", world.settlement_loop.works.plot)
	elif not journal.rescued:
		_present("rescue", world.survivor.actor)
	elif not book.complete("orbit_upgrade"):
		_offer("orbit_upgrade")
	elif not book.complete("saw_bench"):
		_offer("saw_bench")
	elif journal.processed_wood == 0:
		_present("plank", world.offer_floors.get("saw_bench"))
	elif journal.worker_deliveries == 0:
		_present("delivery", world.survivor.actor)
	else:
		_present_continue("continue", world.opening_hud.level_continue)

func _present_continue(step: String, control: Button) -> void:
	if control.visible and not control.disabled and control.text.begins_with("Continue"):
		_present(step, control)
	else:
		_present("")

func _offer(id: String) -> void:
	if not world.inventory.offer_open(id):
		_present("")
		return
	var anchor: Node3D = world.carry.receivers.get(id)
	if id == "storage_wood": anchor = world.depot.apron
	elif id in ["storage_stone", "storage_meat"]: anchor = world.depot.upgrade_mark
	_present(id, anchor)

func objective_message(default_message: String) -> String:
	if active_step.is_empty(): return default_message
	if active_step == "survivor_plot" and default_message.begins_with("Rescue survivor"): return default_message
	if world.inventory.costs.has(active_step):
		return world.build_hint(active_step, target as Node3D)
	return HEADINGS.get(active_step, default_message)

func _present(step: String, node: Node = null) -> void:
	var hud = world.opening_hud
	var allow_skip := step not in ["continue", "L2_continue"] and not _level_completion_visible()
	var prompt: String = PROMPTS.get(step, "")
	if step != active_step or hud.tutorial_prompt.text != prompt or (hud.tutorial_skip.visible and not allow_skip):
		active_step = step
		# P1-2: hide "Skip tutorial" once Level 1 / Level 2 is complete.
		hud.set_tutorial_prompt(prompt, world.access.values.captions, allow_skip)
	target = node
	var line: String = PROMPTS.get(step, "") if world.access.values.captions else ""
	if line != caption:
		if not line.is_empty():
			hud.show_event_caption(line, line, true, false)
		elif hud.event_caption and hud.event_caption.accessibility_name == caption:
			hud.hide_event_caption()
		caption = line
	_position_marker()

func _position_marker() -> void:
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		marker.hide()
		return
	var hud = world.opening_hud
	var center: Vector2
	if target is Node3D:
		center = world.camera.unproject_position(target.global_position)
	else:
		var rect: Rect2 = target.get_global_rect()
		# P1-1: keep star glint off button label text (e.g. "Continue to Level 2") by pinning it to the top-right badge.
		if target == hud.thumbstick:
			center = rect.get_center()
		else:
			center = Vector2(rect.end.x - 4.0, rect.position.y - 4.0)
	var safe: Rect2 = hud._safe_rect().grow(-marker.size.x * 0.5)
	marker.position = center.clamp(safe.position, safe.end) - marker.size * 0.5
	# P1-1: never allow the star glint to leak onto the CAMP OBJECTIVE card.
	if target is Node3D and hud.objective.visible and Rect2(marker.position, marker.size).intersects(hud.objective.get_global_rect().grow(4.0)):
		marker.hide()
		return
	marker.show()
