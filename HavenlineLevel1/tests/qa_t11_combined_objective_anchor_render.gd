extends "res://tests/qa_t11_paid_compact_visual.gd"
## Paid-conveyor QA fixture. Exercise actual Objective input and native HUD
## disclosure; the starter-shelter offer and success receipt remain synthetic.
const DISCLOSURE_CAMERA := preload("res://tests/t11_objective_anchor_restore_camera.gd")
const P0 := 23
const P1 := 24

func draw_requested_objective(shot: String) -> void:
	var chosen := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--t11-objective-frame="):
			chosen = arg.trim_prefix("--t11-objective-frame=")
	if chosen != shot: return
	var hud = field.opening_hud
	var probe := {"window":str(root.size), "logical_view":str(root.get_visible_rect()), "layout":str(root.content_scale_size), "3d_scale_before":root.scaling_3d_scale, "asked_zoom":combined.requested_ratio, "effective_zoom":combined.effective_ratio, "native_toggle":str(hud.objective_toggle.get_global_rect()), "native_details":str(hud.objective_screen_bounds()), "objective_text":hud.prompt.text, "compact":hud.objective_compact}
	root.scaling_3d_scale = 1.0/6.0
	probe["3d_scale_at_draw"] = root.scaling_3d_scale
	print("T11_OBJECTIVE_AT_DRAW " + JSON.stringify(probe))
	var name := "t11-objective-%s.png" % shot
	var destination := Profile.new()
	var marked := destination.configure(OS.get_cmdline_user_args())
	var out := DirAccess.open(destination._dir) if marked else null
	if out == null or out.is_link(name) or out.file_exists(name) or not out.file_exists(Profile.SENTINEL) or DisplayServer.get_name() == "headless":
		verify("can safely capture exact requested rendered frame", false)
		return
	RenderingServer.force_draw()
	var pixels := root.get_texture().get_image()
	var good := pixels != null and not pixels.is_empty() and pixels.get_size() == Vector2i(2184, 1968)
	if good:
		good = pixels.save_png(destination._dir.path_join(name)) == OK
	verify("can safely capture exact requested rendered frame", good)
	if good: captured.append(name)


func _suppress_objective(_control: Control) -> void:
	# Parent's still-only fixture hides the native detail panels so they
	# cannot cover the image. Here native reflow alone controls visibility.
	pass

func install_cue() -> void:
	super()
	combined.detach()
	combined.local_panels = Callable()
	combined = DISCLOSURE_CAMERA.new()
	combined.card = cue
	combined.local_panels = visible_hud_rects
	combined.probe_card_size = status_card_size()
	combined.attach(field, authored, VIEWING_SPOT)
	combined._mesh_projection(field.camera.global_basis)
	combined.sync_cue = reflow_cue
	field.field_camera = combined

func visible_hud_rects() -> Array[Rect2]:
	var boxes := super()
	var hud = field.opening_hud
	for panel: Control in [hud.objective, hud.prompt, hud.payment_track]:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_area():
			boxes.append(panel.get_global_rect().grow(7.))
	return boxes

func verify_cue(label: String) -> bool:
	var fit := reflow_cue()
	var rect := cue.get_global_rect()
	var hud = field.opening_hud
	var safe: Rect2 = hud._safe_rect().intersection(root.get_visible_rect())
	var overlap := visible_hud_rects().any(func(other: Rect2): return other.intersects(rect))
	var shell_overlap := mesh_screen(authored).grow(1.).intersects(rect)
	var state_ok: bool = cue.is_visible_in_tree() and cue_text.text == visible_stage() and cue.accessibility_name == "Starter shelter. " + STATUS[phase] and cue.accessibility_live == 1
	var text_ok := rect.encloses(cue_title.get_global_rect()) and rect.encloses(cue_text.get_global_rect())
	cue_bounds[label] = {"state": STATUS[phase], "card": str(rect), "native_objective": str(hud.objective_screen_bounds()), "shell_overlap": shell_overlap, "hud_overlap": overlap, "safe": str(safe), "semantic": state_ok}
	return fit and safe.encloses(rect) and state_ok and text_ok and not overlap and not shell_overlap

func frame_input(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func physical_point(canvas: Vector2) -> Vector2:
	return root.get_final_transform() * canvas

func screen_event(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = physical_point(at)
	event.pressed = pressed
	await frame_input(event)

func drag_event(index: int, at: Vector2, from: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = physical_point(at)
	event.relative = event.position - physical_point(from)
	await frame_input(event)

func press_escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	await frame_input(event)
	var released := event.duplicate() as InputEventKey
	released.pressed = false
	await frame_input(released)

func tap_global(index: int, at: Vector2) -> void:
	await screen_event(index, at, true)
	await screen_event(index, at, false)

func update_camera_after_event() -> void:
	# Tick the same camera callback used by FieldOpening; pause unrelated
	# simulation while testing ownership of synthetic physical input events.
	field.follow_camera(1.0 / 60.)
	await process_frame

func no_leak(before: Vector3, ledger: Dictionary, ratio: float) -> bool:
	return field.actor.global_position.is_equal_approx(before) and 		field.touch_id == -1 and field.trial_camera.fingers.is_empty() and 		field.settlement_loop.finger == -1 and field.snow_truck.held_buttons.is_empty() and 		is_equal_approx(field.get_zoom_ratio(), ratio) and construction_ledger() == ledger

func geometry_clear() -> bool:
	var hud = field.opening_hud
	var view: Rect2 = hud._safe_rect().intersection(root.get_visible_rect())
	var mesh := mesh_screen(authored)
	var canvas := root.get_visible_rect()
	var span := CampCamera.view_span(field.camera.size, canvas.size)
	var feet: Vector2 = field.camera.unproject_position(field.actor.global_position)
	var player_height: float = float(field.layout.actor_height) * field.camera.global_basis.y.y
	var player := Rect2(feet + Vector2(-.51, -player_height - .105) / span * canvas.size, Vector2(1.02, player_height + .205) / span * canvas.size)
	var panels := visible_hud_rects()
	panels.append(cue.get_global_rect())
	return view.encloses(mesh) and view.encloses(player) and not panels.any(func(box: Rect2) -> bool: return box.intersects(mesh) or box.intersects(player))

func native_details_are_readable(hud) -> bool:
	var bounds: Rect2 = hud.objective_screen_bounds()
	var safe: Rect2 = hud._safe_rect().intersection(root.get_visible_rect())
	var quoted: bool = not hud.prompt.text.is_empty() and (hud.prompt.visible if hud.ticket.fallback else hud.ticket.is_visible_in_tree())
	var paint_progress: bool = hud.payment_track.value <= 0.0 or hud.payment_track.is_visible_in_tree()
	var native_overlap: bool = cue.visible and cue.get_global_rect().intersects(bounds)
	return not hud.objective_compact and hud.objective.is_visible_in_tree() and 		hud.objective_toggle.text == "Hide" and quoted and paint_progress and 		bounds.encloses(hud.objective_toggle.get_global_rect()) and safe.encloses(bounds) and not native_overlap

func capture(label: String) -> void:
	if label != "starter-complete": return
	root.size = Vector2i(2184, 1968)
	field.trial_camera.set_ratio(field.camera, 2.0)
	# Resizing can legitimately interrupt the old fixture's inspection.
	# Cross the threshold in controlled setup, then hold the known site.
	var fixture_y: float = field.actor.global_position.y
	field.actor.global_position = Vector3(VIEWING_SPOT.x + combined.EXIT_RANGE + .21, fixture_y, VIEWING_SPOT.y)
	for _frame in 4: await physics_frame
	field.actor.global_position = Vector3(VIEWING_SPOT.x, fixture_y, VIEWING_SPOT.y)
	for _frame in 35: await physics_frame
	await process_frame
	field.set_physics_process(false)
	var hud = field.opening_hud
	var original_actor: Vector3 = field.actor.global_position
	var original_ledger: Dictionary = construction_ledger()
	var ratio: float = field.get_zoom_ratio()
	var compact_at: Vector2 = hud.objective_toggle.get_global_rect().get_center()
	var outside := Vector2(350., 392.)
	verify("compact combined view starts with native detail toggle and shelter fitted", combined.active and combined.framed and hud.objective_compact and not hud.objective.visible and verify_cue("compact"))
	verify("objective target satisfies native logical control minimum without test resize", hud.objective_toggle.size.y >= hud.min_touch_canvas())
	var original_anchor := cue.get_global_rect()
	await draw_requested_objective("closed")
	await screen_event(P0, compact_at, true)
	verify("Input.parse_input_event assigns real Objective pointer, not gameplay", hud.objective_primary == P0 and hud.objective_pointers.has(P0) and field.touch_id == -1 and field.trial_camera.fingers.is_empty())
	await drag_event(P0, outside, compact_at)
	await drag_event(P0, compact_at, outside)
	await screen_event(P0, compact_at, false)
	verify("drag away and back cancels disclosure without movement or debit", hud.objective_compact and hud.objective_pointers.is_empty() and no_leak(original_actor, original_ledger, ratio))
	await tap_global(P0, compact_at)
	await update_camera_after_event()
	print("T11_OBJ_EXPANDED " + JSON.stringify({"requested_ratio":ratio,"effective_ratio":combined.effective_ratio,"active":combined.active,"framed":combined.framed,"reason":combined.reason,"objective":str(hud.objective_screen_bounds()),"cue":str(cue.get_global_rect()),"cue_visible":cue.visible,"prompt":hud.prompt.text,"ticket":hud.ticket.visible,"fallback":hud.ticket.fallback,"progress":hud.payment_track.value,"progress_visible":hud.payment_track.visible,"fallback_prompt":hud.prompt.visible,"toggle":hud.objective_toggle.text,"original_camera":str(combined.normal_position),"render_camera":str(field.camera.global_position),"mesh":str(mesh_screen(authored))}))
	verify("actual touch discloses real native Objective, not only Hide button", native_details_are_readable(hud))
	verify("expanded native details retain combined fit and distinct shelter status", combined.active and combined.framed and verify_cue("expanded") and geometry_clear() and combined.effective_ratio < ratio and field.get_zoom_ratio() == ratio)
	verify("opening native details cannot purchase, move or pinch", hud.objective_pointers.is_empty() and no_leak(original_actor, original_ledger, ratio))
	await draw_requested_objective("open")
	await press_escape()
	await update_camera_after_event()
	verify("Escape closes details to fitted compact state", combined.active and combined.framed and hud.objective_compact and not hud.objective.visible and verify_cue("Escape") and combined.effective_ratio == ratio)
	verify("Escape restores original fitted compact status-card anchor", cue.get_global_rect().is_equal_approx(original_anchor))
	await draw_requested_objective("closed-again")
	await tap_global(P0, hud.objective_toggle.get_global_rect().get_center())
	await update_camera_after_event()
	await tap_global(P0, hud.objective_toggle.get_global_rect().get_center())
	await update_camera_after_event()
	verify("fresh native touch opens and Hide touch closes with no leakage", hud.objective_compact and not hud.objective.visible and hud.objective_pointers.is_empty() and no_leak(original_actor, original_ledger, ratio))

	compact_at = hud.objective_toggle.get_global_rect().get_center()
	await screen_event(P0, compact_at, true)
	hud.camp_dock.toggle("Accessibility")
	await update_camera_after_event()
	verify("Accessibility modal interrupts armed Objective and takes layout priority", not combined.active and not hud.objective_inspection and hud.camp_dock.sheet.visible and hud.camp_dock.tab == "Accessibility" and hud.objective_primary == -2 and hud.objective_pointers.has(P0))
	await drag_event(P0, outside, compact_at)
	await screen_event(P0, outside, false)
	verify("stale drag and release through modal are quarantined and cleaned", hud.objective_pointers.is_empty() and hud.camp_dock.tab == "Accessibility" and no_leak(original_actor, original_ledger, ratio))
	await press_escape()
	verify("modal receives Escape instead of reopening Objective", hud.camp_dock.tab.is_empty() and not hud.objective_inspection)
	await update_camera_after_event()
	verify("closing modal in place does not reopen interrupted inspection", not combined.active and combined.about_to_reenter and not hud.objective_inspection)

	# Explicit fixture reposition tests the real camera threshold; it is not
	# a claim this test walked across the perimeter or verifies navigation.
	var beyond := original_actor + Vector3(combined.EXIT_RANGE + .21, 0., 0.)
	field.actor.global_position = beyond
	await update_camera_after_event()
	field.actor.global_position = original_actor
	await update_camera_after_event()
	verify("return across threshold re-arms the actual native toggle", combined.active and combined.framed and hud.objective_inspection and hud.objective_compact)
	compact_at = hud.objective_toggle.get_global_rect().get_center()
	await screen_event(P1, compact_at, true)
	field.actor.global_position = beyond
	await update_camera_after_event()
	verify("walking threshold departure cancels armed primary but retains its quarantine", not combined.active and not hud.objective_inspection and hud.objective_primary == -2 and hud.objective_pointers.has(P1))
	await drag_event(P1, outside, compact_at)
	await screen_event(P1, outside, false)
	verify("stale release after distance exit cannot move, pinch, or buy", hud.objective_pointers.is_empty() and no_leak(beyond, original_ledger, ratio))
	field.actor.global_position = original_actor
	await update_camera_after_event()
	await tap_global(P1, hud.objective_toggle.get_global_rect().get_center())
	await update_camera_after_event()
	verify("same pointer ID can disclose and render native details on re-entry", native_details_are_readable(hud) and combined.active and combined.framed and verify_cue("re-entered") and geometry_clear())
	await press_escape()
	await update_camera_after_event()
	verify("exactly one objective frame captured in this process", captured.size() == 1)
	verify("final compact view and ledger restored", hud.objective_compact and hud.objective_pointers.is_empty() and verify_cue("final") and no_leak(original_actor, original_ledger, ratio))
	field.set_physics_process(true)
