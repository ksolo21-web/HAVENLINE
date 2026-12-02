extends SceneTree

const Access = preload("res://field_accessibility.gd")
const Audio = preload("res://field_audio.gd")
const Inv = preload("res://field_inventory.gd")
const Harvest = preload("res://field_harvest_yields.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Scene = preload("res://field_opening.tscn")
var checks := {}
var failures: Array[String] = []
var event_audio := {}

func _initialize() -> void:
	if not Session.isolated(self, get_script().resource_path):
		run.call_deferred()

func check(label: String, passed: bool) -> void:
	checks[label] = passed
	if not passed:
		failures.append(label)
		push_error(label)

func prefixed(prefix: String, kinds: Array) -> Array:
	var names := []
	for kind in kinds:
		names.append(prefix + kind)
	return names

func resolve(file: String, expr: String, method: String, strings: RegEx) -> Array:
	# The two forwarding boundaries are covered at every call to _event
	# and commit_receipt respectively, so they must not invent an event ID.
	if (file == "field_opening.gd" and method == "emit_event" and expr == "id if audio_id.is_empty() else audio_id"):
		return []
	if file == "field_lifecycle.gd" and expr.begins_with('"regrow_" + String(node.get_meta('):
		return prefixed("regrow_", Harvest.DEPOSITS.keys())
	if expr == "cue":
		match file:
			"field_settlement_loop.gd": return ["cooker_start", "process_wood", "process_stone"]
			"field_goods_exchange.gd": return ["counter_pickup", "counter_dropoff"]
			"field_worksites.gd": return ["purchase"] + prefixed("spend_", ["wood", "stone", "meat"])
	var literals: Array = []
	for token in strings.search_all(expr):
		literals.append(token.get_string(1))
	if expr.contains("+") and literals.size() == 1:
		match literals[0]:
			"drop_": return prefixed("drop_", Harvest.DEPOSITS.keys() + ["meat"])
			"deplete_", "regrow_", "impact_": return prefixed(literals[0], Harvest.DEPOSITS.keys())
			"deposit_": return prefixed("deposit_", Inv.KINDS)
			"spend_": return prefixed("spend_", ["wood", "stone", "meat"] + Audio.ORE_PITCH.keys())
			"equip_": return ["equip_axe", "equip_pickaxe"]
	if not literals.is_empty() and not expr.contains("+"):
		return literals
	check("unrecognized event expression in %s: %s" % [file, expr], false)
	return []

func arguments(source: String, offset: int) -> Array[String]:
	var args: Array[String] = []
	var start := offset
	var nesting := 0
	var quote := ""
	var escaped := false
	for cursor in range(offset, source.length()):
		var ch := source[cursor]
		if not quote.is_empty():
			if ch == quote and not escaped: quote = ""
			escaped = ch == "\\" and not escaped
			continue
		if ch in ['"', "'"]:
			quote = ch
		elif ch in ["(", "[", "{"]:
			nesting += 1
		elif ch == ")" and nesting == 0:
			args.append(source.substr(start, cursor - start).strip_edges())
			return args
		elif ch in [")", "]", "}"]:
			nesting -= 1
		elif ch == "," and nesting == 0:
			args.append(source.substr(start, cursor - start).strip_edges())
			start = cursor + 1
	return args

func catalogue() -> void:
	var event_call := RegEx.create_from_string("\\b(_event|emit_event|commit_receipt)\\s*\\(")
	var strings := RegEx.create_from_string("\"([^\"]*)\"")
	var events := {}
	var player_sources := ""
	for file in DirAccess.get_files_at("res://"):
		if not file.begins_with("field_") or not file.ends_with(".gd") or file == "field_accessibility.gd":
			continue
		var source := FileAccess.get_file_as_string("res://" + file)
		player_sources += source
		for call in event_call.search_all(source):
			var args := arguments(source, call.get_end())
			if args.is_empty(): continue
			var expr: String = args[0]
			if expr.contains(": String"):
				continue # Function declaration.
			var method := call.get_string(1)
			var ids := resolve(file, expr, method, strings)
			var audio: Array = strings.search_all(args[2]) if method != "emit_event" and args.size() > 2 else []
			for index in ids.size():
				var id: String = ids[index]
				events[id] = true
				if not Access.CAPTIONED.has(id): continue
				if not event_audio.has(id): event_audio[id] = {}
				var requested := id
				if audio.size() == ids.size():
					var override: String = audio[index].get_string(1)
					if not override.is_empty(): requested = override
				elif audio.size() > 0:
					check("unrecognized caption audio in " + file + " for " + id, false)
				event_audio[id][requested] = true
	check("discovered the current event families", events.size() >= 85)
	for id in events:
		var groups := int(Access.CAPTIONED.has(id)) + int(Access.EXEMPT_ROUTINE.has(id)) + int(Access.EXEMPT_VISIBLE.has(id))
		check("exactly one classification for " + id, groups == 1)
	for group in [Access.EXEMPT_ROUTINE, Access.EXEMPT_VISIBLE]:
		for id in group:
			check("exemption explains " + id, not String(group[id]).strip_edges().is_empty())
	var used := {}
	for id in Access.CAPTIONS:
		var caption: String = Access.CAPTIONS[id]
		check("caption belongs to an emitted event " + id, Access.CAPTIONED.has(id) and events.has(id))
		for requested in event_audio.get(id, {}):
			var cue: String = Audio.ALIASES.get(requested, requested)
			check("cue interval permits " + id + " through " + cue, Audio.CUES.has(cue) and Audio.CUES[cue][1] >= 0.25)
		check("short and unique text for " + id, caption.length() in range(1, 45) and not used.has(caption))
		check("no matching HUD copy for " + id, not player_sources.contains('"' + caption + '"'))
		used[caption] = true
	for id in Access.CAPTIONED:
		check("text exists for " + id, Access.CAPTIONS.has(id))

func prove_display() -> void:
	var field = Scene.instantiate()
	root.add_child(field)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	while not field.get_node("BootWarmup").finished:
		await process_frame
	var ids := ["wolf_brace", "boss_defeat", "truck_wreck"]
	field.access.values.captions = false
	for id: String in ids:
		field._event(id, field.actor.global_position, event_audio[id].keys()[0])
		check("caption off hides " + id, not field.opening_hud.event_caption or not field.opening_hud.event_caption.visible)
	field.access.values.captions = true
	for id: String in ids:
		field._event(id, field.actor.global_position, event_audio[id].keys()[0])
		var caption: Label = field.opening_hud.get_node_or_null("GameplayCaption")
		check("caption on shows " + id, caption != null and caption.is_visible_in_tree() and caption.text == Access.CAPTIONS[id])
	field._event("boss_arrival", field.actor.global_position)
	field._event("wolf_return", field.actor.global_position)
	check("wave cue preserves the more specific boss caption", field.opening_hud.event_caption.text == Access.CAPTIONS.boss_arrival)
	await Session.drain_field_audio(self, field)
	field.queue_free()
	for i in 5:
		await process_frame

func run() -> void:
	catalogue()
	await prove_display()
	print("CAPTION_COVERAGE ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
