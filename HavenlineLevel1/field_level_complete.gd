extends Node

const Cards = preload("res://levels/level_completion_cards.gd")
const Grants = preload("res://field_level_complete_grants.gd")
const Prepare = preload("res://field_campaign_prepare.gd")
const Haptics = preload("res://field_haptics.gd")
const Effects = preload("res://field_level_complete_effects.gd")
const SEEN := "level_complete_seen"
const PENDING_REWARDS := "pending_level_rewards"
const SYNC_COPY := "Rewards will sync when the server is connected."
const TIMEOUT := 8.0
const TEST_LABEL := "TEST GRANT — not a live server record."

var loop
var world
var backend: RefCounted
var request := {}
var pending_action := ""
var pending_age := 0.0
var elapsed := 0.0
var compact := false
var requested_unsafe_reveal := false
var skip := false
var confirmed := false
var local_continue := false
var confirmed_age := 0.0
var rejected := false
var retry := ""
var save_level := 0
var grants: Array = []
var prepare: Prepare
var retired: Array[Prepare] = []
var effects: Effects
var camera_shift := 0.0
var screen_reader_active := func() -> bool: return DisplayServer.accessibility_screen_reader_active()
var revealed := false
var auto_requested := false
var continue_requested := false

func install(settlement) -> void:
	loop = settlement
	world = loop.world
	backend = Grants.create()
	effects = Effects.new()
	world.add_child(effects)
	effects.install(world)

func _exit_tree() -> void:
	if prepare: prepare.drain_at_exit()
	for previous in retired: previous.drain_at_exit()
	retired.clear()

func active() -> bool:
	return not request.is_empty()

func _unsafe() -> bool:
	return world.reset_time > 0 or world.player_hp <= world.MAX_HP * 0.25 or world.encounters.raids.clock.phase in ["warning", "attack"]

func milestone() -> bool:
	if not active(): return false
	return int(request.level) in [3, 7, 10, 20, 30, 40, 50] or grants.any(func(row): return row.get("kind") in ["chapter_chest", "pet", "pet_token"])

func duration() -> float:
	return 1.2 if compact else 0.8 if skip else 4.8 if milestone() else 3.6

func begin() -> void:
	if active() or not loop.ready() or world.persist_blocked: return
	var journal: Dictionary = world.inventory.settlement
	var level: int = journal.level
	# Hash the stable exit witness. Later work, movement and autosaves do not
	# turn a retry of this level receipt into a second grant.
	var required: Array = loop.Rules.L1_EXIT
	if level > 1:
		var def = loop.Rules.Levels.current(journal)
		required = def.exit_conditions().paid.map(func(id): return def.purchase_key(id))
	var witness := JSON.stringify({"level": level, "paid": required, "exit_met": true})
	request = {"account_id": backend.account_id(), "level": level,
		"exit_receipt_hash": witness.sha256_text(), "client_revision": world.field_save.revision}
	compact = _unsafe()
	if milestone():
		effects.warm(Effects.CRATE)
		if level == 3: effects.warm_guardian()
		if level == 7: effects.warm(Effects.OWL)
	prepare = Prepare.new(world, mini(50,level + 1))
	world._event("level_complete", world.actor.global_position)
	if world.access.values.get("haptics", true): Haptics.tick(0.65)
	_start_request("level_complete")
	if not compact and not skip and not world.access.values.reduced_motion: effects.burst(80 if milestone() else 48)
	_present()

func _start_request(action: String) -> void:
	pending_action = action
	pending_age = 0.0
	retry = ""
	_poll()

func _presentable_completion() -> bool:
	return confirmed or local_continue

func _save_next_level() -> void:
	save_level = mini(50,int(request.level) + 1)
	if world.persist_requested:
		world.save_scheduler.request()
		if not world.is_physics_processing(): world.flush_saves()
	else:
		published(save_level)

func _request_admission() -> void:
	if confirmed and int(request.level) == 50:
		_save_next_level()
		return
	if not local_continue:
		_start_request("admit_next_level")
		return
	_admit_locally()

func _admit_locally() -> void:
	# Save the pending request alongside the transition without granting any cache.
	var previous: Variant = world.inventory.world_state.get(PENDING_REWARDS)
	var journal: Dictionary = previous.duplicate(true) if previous is Dictionary else {}
	journal[str(int(request.level))] = {"exit_receipt_hash":request.exit_receipt_hash,"client_revision":request.client_revision}
	world.inventory.world_state[PENDING_REWARDS] = journal
	_save_next_level()

func _poll() -> void:
	var action := pending_action
	var data := request.duplicate()
	data.idempotency_key = "%s:%s:%d:%s" % [action, data.account_id, data.level, data.exit_receipt_hash]
	var result: Dictionary
	if action == "level_complete": result = backend.confirm_level_complete(data)
	else: result = backend.admit_next_level(data)
	var status := String(result.get("status", "ok" if result.get("ok", false) else "pending"))
	if status == "rejected":
		pending_action = ""
		rejected = true
		return
	# The transport result is the policy seam for both release and debug.
	if status != "ok" and result.get("error") == "transport_unavailable":
		pending_action = ""
		local_continue = true
		if action == "level_complete": confirmed_age = 0.0
		else: _admit_locally()
		return
	match status:
		"ok":
			pending_action = ""
			if action == "level_complete":
				confirmed = true
				confirmed_age = 0.0
				grants = result.get("grants", []).duplicate(true)
				if world.get("pets") != null and int(request.level) in [3,7]:
					world.pets.confirmed(int(request.level),grants,request.exit_receipt_hash)
				skip = bool(result.get("previously_seen", false))
				if world.inventory.has_method("mission_book"):
					world.inventory.mission_book().confirm(int(request.level),grants)
				world.inventory.world_state[SEEN] = result.get("sequence_seen", {}).duplicate(true)
				if skip:
					elapsed = 0.0
					camera_shift = 0.0
					effects.clear()
			elif result.get("next_level_admitted", false) and loop.ready():
				_save_next_level()
			else:
				retry = action
		"retry":
			pending_action = ""
			retry = action
		_:
			if pending_age >= TIMEOUT:
				pending_action = ""
				retry = action

func layout_changed() -> void:
	if not active() or save_level or prepare == null or prepare.stage.is_empty(): return
	prepare.restage()

func advance(dt: float) -> void:
	for previous in retired.duplicate():
		previous.poll()
		if previous.paths.is_empty(): retired.erase(previous)
	if not active(): return
	if world.persist_blocked:
		clear()
		return
	if not loop.ready() and save_level == 0:
		clear()
		loop.announced_finish = false
		return
	if pending_action != "":
		pending_age += dt
		_poll()
	if not active(): return
	if not _unsafe(): requested_unsafe_reveal = false
	if not compact and not requested_unsafe_reveal and _unsafe():
		compact = true
		elapsed = 0.0
		effects.clear()
	if compact and not continue_requested and not _unsafe() and elapsed >= 1.2:
		elapsed = 0.0
		compact = false
		if not skip and not world.access.values.reduced_motion:
			effects.burst(80 if milestone() else 48)
	elapsed += dt
	if _presentable_completion():
		confirmed_age += dt
		if not compact and not _unsafe() and confirmed_age >= (0.0 if skip else 1.35):
			world._commit_plot_extent(true, 0.4 if skip else 0.85)
	if save_level == 0: prepare.advance()
	camera_shift = 0.0
	if not compact and not _unsafe() and not skip and not world.access.values.reduced_motion:
		camera_shift = 0.8 * smoothstep(0.0, 0.4, elapsed) * (1.0 - smoothstep(duration()-0.4, duration(), elapsed))
	if _show_grants() and not compact and not revealed:
		revealed = true
		if not skip: effects.open(grants, world.access.values.reduced_motion)
		if world.access.values.get("haptics", true):
			for group in mini(grants.size(), 3):
				get_tree().create_timer(0.09 * group).timeout.connect(func(): Haptics.tick(0.32))
		if world.access.values.captions: world.opening_hud.show_event_caption(_summary())
	_present()
	if can_admit() and retry.is_empty():
		if continue_requested or (skip and not compact and not auto_requested and not screen_reader_active.call()):
			auto_requested = true
			continue_requested = false
			_request_admission()

func _show_grants() -> bool:
	return not compact and confirmed and elapsed >= (0.0 if skip else 1.0)

func _ready_to_accept(accept_transport_retry := false) -> bool:
	var read_at := duration() if compact or skip else (3.20 if milestone() else 2.40)
	return (_presentable_completion() or accept_transport_retry) and not rejected and save_level == 0 and pending_action.is_empty() and prepare != null and prepare.ready() and elapsed + 0.00001 >= read_at

func can_admit() -> bool:
	return _ready_to_accept() and elapsed + 0.00001 >= duration() and world.pending_plot_extent == 0 and not world.showing_plot

func can_continue_offline() -> bool:
	return not retry.is_empty() and _ready_to_accept(true)

func press_offline() -> bool:
	if not active() or world.persist_blocked or not can_continue_offline(): return false
	local_continue = true
	retry = ""
	return press()

func press() -> bool:
	if not active() or world.persist_blocked or rejected or continue_requested or save_level > 0: return false
	if retry == "level_complete":
		_start_request(retry)
	elif prepare != null and prepare.failed:
		layout_changed()
	elif compact and _presentable_completion() and elapsed >= 1.2:
		if world.pending_plot_extent > 0:
			world._commit_plot_extent(false)
			continue_requested = true
		else:
			compact = false
			requested_unsafe_reveal = true
			elapsed = 0.0
	elif can_admit():
		_request_admission()
	elif _ready_to_accept():
		continue_requested = true
	else:
		return false
	if active(): _present()
	return true

func _summary() -> String:
	if int(request.level) == 10 and grants.is_empty(): return ""
	if int(request.level) == 50 and grants.is_empty(): return "World 1 complete. Your camp stays open."
	if grants.is_empty(): return "The camp is ready for Level %d." % (int(request.level) + 1)
	var lines := PackedStringArray()
	for row: Dictionary in grants:
		lines.append(("%d × " % int(row.qty) if int(row.qty) > 1 else "") + str(row.label))
		if row.has("detail"): lines.append(str(row.detail))
	return "\n".join(lines)

func _teaser() -> String:
	if not confirmed or rejected or compact or (not skip and elapsed + 0.00001 < (3.2 if milestone() else 2.4)):
		return ""
	return Cards.teaser(int(request.level))

func _present() -> void:
	var copy := ""
	var action := ""
	var show_items := _show_grants()
	if rejected:
		copy = "The camp record was rejected. Complete the current objectives."
	elif retry == "level_complete":
		copy = "Couldn’t confirm the camp record."
		action = "Retry"
	elif save_level > 0:
		copy = "Saving your camp record…"
	elif retry == "admit_next_level":
		copy = "Couldn’t open the next level."
		action = "Retry"
	elif local_continue:
		if elapsed < maxf(4.8, duration() + 0.5): copy = SYNC_COPY
	elif compact:
		copy = "Level %d complete" % int(request.level)
	elif not confirmed or (elapsed >= 0.4 and not show_items):
		copy = "Confirming camp record…"
	elif show_items:
		var headline := Cards.goal(int(request.level))
		var data: Dictionary = preload("res://mission_book.gd").catalog
		var ordinal := int(request.level)
		if headline.is_empty(): headline = data.levels.get(str(ordinal),{}).get("goal","")
		copy = "Chapter Chest" if data.chapters.any(func(c): return c.end == ordinal) else "Level Cache"
		if not headline.is_empty(): copy += " · " + headline
		if elapsed >= (1.2 if compact else 0.8 if skip else 2.4) and not prepare.ready():
			copy = "Preparing the next stretch…"
		if prepare.failed:
			copy = "Couldn’t prepare the next stretch."
			action = "Retry"
	if action.is_empty() and _presentable_completion() and not rejected and save_level == 0:
		action = "Continue" if compact or int(request.level) == 50 else "Continue to Level %d" % (int(request.level) + 1)
	# Use the normal summary column for guidance. Unlike the transient
	# sync caption, this area reserves the Settings and fold clearances.
	var summary := _summary() if show_items else ""
	if int(request.level) == 10 and not compact and _presentable_completion() and not rejected and retry.is_empty() and save_level == 0 and (skip or elapsed + 0.00001 >= 3.2):
		if not summary.is_empty(): summary += "\n"
		summary += "Level 11 · Open Build for 3 daily goals. Save up to 3 days of goals.\nAway production runs at half speed for up to 8 hours."
	world.opening_hud.level_complete_compact = compact
	world.opening_hud.present_level_complete(copy, summary, TEST_LABEL if backend.is_test() else "", action, (_ready_to_accept() and not continue_requested) or retry == "level_complete" or (_presentable_completion() and prepare.failed), _teaser(), can_continue_offline())

func published(ordinal: int) -> void:
	if ordinal != save_level or ordinal == 0: return
	save_level = 0
	if int(request.level) == 50:
		world.inventory.world_state.world_01_works.finished = true
		world._event("world_complete",world.actor.global_position,"victory")
	elif ordinal == 11:
		world.inventory.world_state["world_01_works"] = load("res://levels/world_orders.gd").admission()
		loop.publish_next_level(ordinal,prepare)
	else:
		loop.publish_next_level(ordinal, prepare)
	clear()

func clear() -> void:
	if prepare:
		if not prepare.stage.is_empty(): prepare.cancel()
		if not prepare.paths.is_empty(): retired.append(prepare)
	prepare = null
	request = {}
	pending_action = ""
	confirmed = false
	local_continue = false
	confirmed_age = 0.0
	rejected = false
	compact = false
	requested_unsafe_reveal = false
	skip = false
	revealed = false
	auto_requested = false
	continue_requested = false
	retry = ""
	save_level = 0
	elapsed = 0.0
	camera_shift = 0.0
	grants.clear()
	effects.clear()
	world.opening_hud.level_complete_compact = false
	world.opening_hud.present_level_complete("", "", "", "", false)
