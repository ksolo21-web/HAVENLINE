extends "res://tests/qa_t11_shelter_placement.gd"
## Explicit, unpriced rehearsal. The in-memory witness below is *not* a save or
## purchase authority. No production code loads this test or reads its receipts.
const SITE := Vector2(-3.5, 2.5)
const COMBINED_CAMERA := preload("res://tests/t11_combined_inspection_camera.gd")
const VIEWING_SPOT := Vector2(-1.260, 3.829057)
var combined
var original_camera
var framing := {}
var cold_paid := OS.get_cmdline_user_args().has("--t11-cold-paid")
const FIELD_SAVE := preload("res://field_save.gd")
const STARTER := "starter"
const REINFORCED := "reinforced"
enum Phase { LOCKED, ELIGIBLE, PREVIEW, COMMITTING, COMPLETE }

const CUE_TITLE := "STARTER SHELTER"
const STATUS := {
	Phase.LOCKED: "Site locked",
	Phase.ELIGIBLE: "Ready to preview",
	Phase.PREVIEW: "Placement preview",
	Phase.COMMITTING: "Build pending",
	Phase.COMPLETE: "Construction complete",
}
const STACKED_STATUS := {
	Phase.LOCKED: "Site\nlocked",
	Phase.ELIGIBLE: "Preview\nready",
	Phase.PREVIEW: "Preview\nactive",
	Phase.COMMITTING: "Build\npending",
	Phase.COMPLETE: "Shelter\nbuilt",
}
# Keep the normal approved visual variant intact. Only the explicitly
# constrained software-render diagnostic gets the measured narrow card.
var tight_card := OS.get_cmdline_user_args().has("--t11-software-low-shadow")

func visible_stage() -> String:
	return STACKED_STATUS[phase] if tight_card else STATUS[phase]

var cue: Panel
var cue_title: Label
var cue_text: Label
var cue_accent: ColorRect
var cue_bounds := {}
var visual_fit_probes := OS.get_cmdline_user_args().has("--t11-cue-layout-matrix")
var quiet := OS.get_cmdline_user_args().has("--t11-cues-reduced-muted")
var large := OS.get_cmdline_user_args().has("--t11-cues-large-ui")
var inner := OS.get_cmdline_user_args().has("--t11-cues-inner")
var initially_muted := false
var phase := Phase.LOCKED
var site_eligible := false
var token := 0
var reveal_count := 0
var raster_samples := {}
var capture_stage := "starter-complete"
var capture_directory := ""
var capture_resolution := Vector2i(540, 1260)
var captured: Array[String] = []
var witness := {} # Ephemeral monotonic commit fixture; no disk writes.
var shelter: Node3D
var authored: MeshInstance3D
var ghost := StandardMaterial3D.new()
var waiting := StandardMaterial3D.new()

func _suppress_objective(control: Control) -> void:
	if control.visible:
		control.hide()

func install_cue() -> void:
	var hud = field.opening_hud
	for old: Control in [hud.objective, hud.prompt, hud.payment_track]:
		# Native objective and independently positioned siblings may be updated
		# by game code. Keep all three input-transparent and out of this pass.
		old.visibility_changed.connect(_suppress_objective.bind(old))
		_suppress_objective(old)
	cue = Panel.new()
	cue.name = "QAStarterShelterStatus"
	cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue.accessibility_live = 1 # Godot's Polite live-region enum.
	cue.accessibility_description = "Starter shelter construction status. Test rehearsal only."
	cue.add_theme_stylebox_override("panel", hud._skin(Color("#fbf1e8"), Color("#cbbdbe"), 13))
	hud.add_child(cue)
	cue_accent = ColorRect.new()
	cue_accent.color = Color("#ff6907")
	cue_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue.add_child(cue_accent)
	cue_title = Label.new()
	cue_title.text = "STARTER\nSHELTER" if tight_card else CUE_TITLE
	hud._type(cue_title, 17, Color("#59505a"))
	cue.add_child(cue_title)
	cue_text = Label.new()
	hud._type(cue_text, 27, Color("#193851"))
	cue.add_child(cue_text)
	root.size_changed.connect(reflow_cue)
	original_camera = field.field_camera
	combined = COMBINED_CAMERA.new()
	combined.card = cue
	combined.local_panels = visible_hud_rects
	combined.probe_card_size = status_card_size()
	combined.attach(field, authored, VIEWING_SPOT)
	combined._mesh_projection(field.camera.global_basis)
	field.field_camera = combined

func visible_hud_rects() -> Array[Rect2]:
	var hud = field.opening_hud
	var rects: Array[Rect2] = [hud.counts_area.grow(7.0)]
	var controls := [
		hud.plate, hud.objective_toggle, hud.camp_dock.nav, hud.camp_dock.build, hud.camp_dock.sheet,
		hud.level_continue, hud.get_node_or_null("HomeCompass"), hud.event_caption,
		hud.operation, hud.threat_chip, hud.damage_text, hud.quality_help, hud.gate, hud.tree
	]
	for node: Control in controls:
		if is_instance_valid(node) and node.is_visible_in_tree():
			var box := node.get_global_rect()
			if box.has_area():
				rects.append(box.grow(7.0))
	if is_instance_valid(hud.quality) and hud.quality.is_visible_in_tree():
		rects.append(CampCamera.quality_plate(hud.quality))
	return rects

func status_card_size() -> Vector2:
	if tight_card: return Vector2(143., 126.)
	var status_font := cue_text.get_theme_font("font")
	var status_points := cue_text.get_theme_font_size("font_size")
	var width := maxf(210., cue_title.get_minimum_size().x + 33.)
	for phrase: String in STATUS.values():
		width = maxf(width, ceilf(status_font.get_string_size(phrase, HORIZONTAL_ALIGNMENT_LEFT, -1, status_points).x) + 33.)
	return Vector2(width, 75.)

func reflow_cue() -> bool:
	if not is_instance_valid(cue) or not cue.is_inside_tree() or not is_instance_valid(authored) or not authored.is_inside_tree() or not field.camera.is_inside_tree():
		return false
	var hud = field.opening_hud
	var safe: Rect2 = hud._safe_rect().intersection(root.get_visible_rect()).grow(-5.)
	var card_size := status_card_size()
	var width := card_size.x
	if is_instance_valid(combined):
		combined.probe_card_size = card_size
	var blocks := visible_hud_rects()
	# Keep one stable place across lifecycle states; reserve the same shell
	# projection even during eligibility/cancel when it is hidden.
	blocks.append(mesh_screen(authored).grow(9.))
	var priority := Vector2(safe.position.x, maxf(hud.objective.position.y, safe.position.y))
	var candidates: Array[Vector2] = [priority]
	if is_instance_valid(combined) and combined.active and combined.framed and combined.proposed.has_area():
		candidates = [combined.proposed.position]
	for x: float in ([] if is_instance_valid(combined) and combined.active and combined.framed else [safe.position.x, safe.end.x - width]):
		candidates.append(Vector2(x, safe.position.y))
		candidates.append(Vector2(x, priority.y))
		for block: Rect2 in blocks:
			candidates.append(Vector2(x, maxf(safe.position.y, block.end.y)))
	var best := Vector2.INF
	var score := INF
	for point: Vector2 in candidates:
		var box := Rect2(point, card_size)
		if not safe.encloses(box) or blocks.any(func(other: Rect2): return other.intersects(box)):
			continue
		var delta := priority.distance_squared_to(point)
		if delta < score:
			best = point
			score = delta
	if not best.is_finite():
		cue.hide()
		return false
	cue.position = best
	cue.size = card_size
	cue_title.position = Vector2(17, 6)
	cue_title.size = Vector2(width - 31., 45. if tight_card else 22.)
	cue_text.position = Vector2(17, 52. if tight_card else 27.)
	cue_text.size = Vector2(width - 31., 69. if tight_card else 40.)
	cue_accent.position = Vector2(6, 10)
	cue_accent.size = Vector2(4, 106. if tight_card else 55.)
	cue.show()
	return true

func verify_cue(label: String) -> bool:
	var hud = field.opening_hud
	var fit := reflow_cue()
	var rect := cue.get_global_rect()
	var safe: Rect2 = hud._safe_rect().intersection(root.get_visible_rect())
	var block_hit := visible_hud_rects().any(func(other: Rect2): return other.intersects(rect))
	var mesh_hit := mesh_screen(authored).grow(1.).intersects(rect)
	var text_ok := rect.encloses(cue_text.get_global_rect()) and rect.encloses(cue_title.get_global_rect())
	var no_competitor: bool = not hud.objective.visible and not hud.prompt.visible and not hud.payment_track.visible
	var status_ok: bool = cue_text.text == visible_stage() and cue_text.visible and cue.accessibility_name == "Starter shelter. " + STATUS[phase] and cue.accessibility_live == 1
	cue_bounds[label] = {"state": STATUS[phase], "card": str(rect), "safe": str(safe), "shelter_overlap": mesh_hit, "sibling_overlap": block_hit, "visible_and_semantic": status_ok, "text_contained": text_ok, "competing_objective_hidden": no_competitor}
	return fit and safe.encloses(rect) and not mesh_hit and not block_hit and text_ok and no_competitor and status_ok

func paint() -> void:
	if is_instance_valid(cue):
		cue_text.text = visible_stage()
		cue.accessibility_name = "Starter shelter. " + STATUS[phase]
		reflow_cue()
	shelter.visible = phase in [Phase.PREVIEW, Phase.COMMITTING, Phase.COMPLETE]
	match phase:
		Phase.PREVIEW: authored.material_overlay = ghost
		Phase.COMMITTING: authored.material_overlay = waiting
		_: authored.material_overlay = null

func show_eligible(proof: bool) -> void:
	site_eligible = proof
	restore_presentation()

func preview_tier(tier: String) -> bool:
	# Reinforced still has no approved 3-D model; no geometric fallback.
	if phase != Phase.ELIGIBLE or tier != STARTER:
		return false
	phase = Phase.PREVIEW
	paint()
	return true

func request_commit() -> int:
	if phase != Phase.PREVIEW:
		return -1
	token += 1
	phase = Phase.COMMITTING
	paint()
	return token

func restore_presentation() -> void:
	# Re-create presentation from this fixture only. This is not cold-save proof.
	var has_exact_witness: bool = (
		witness.get("tier") == STARTER and witness.get("sha256") == ASSET_SHA
		and witness.get("generation") == token and token > 0
	)
	phase = Phase.COMPLETE if has_exact_witness else (Phase.ELIGIBLE if site_eligible else Phase.LOCKED)
	paint()

func cancel_before_receipt() -> void:
	if phase in [Phase.PREVIEW, Phase.COMMITTING]:
		restore_presentation()

func settle(receipt_token: int, accepted: bool) -> bool:
	if phase != Phase.COMMITTING or receipt_token != token:
		return false
	if not accepted:
		restore_presentation()
		return false
	# Acceptance in this rehearsal represents an already durable native success
	# at a future integration seam. This script has no handle to issue one.
	witness = {"tier": STARTER, "generation": receipt_token, "sha256": ASSET_SHA}
	reveal_count += 1
	restore_presentation()
	return true

func verify_display(label: String, expected: int, visible_now: bool, overlay: Material) -> void:
	verify(label, phase == expected and shelter.is_visible_in_tree() == visible_now and authored.material_overlay == overlay)
	verify(label + ": actual status cue", verify_cue(label))

func capture(label: String) -> void:
	# Resource-limited paid-camp diagnostic captures only the installed pair.
	if (not capture_directory.is_empty() or "--t11-complete-only" in OS.get_cmdline_user_args()) and label != capture_stage:
		return
	if capture_directory.is_empty() and not visual_fit_probes:
		return
	root.size = capture_resolution
	for zoom in [2.0]:
		field.trial_camera.set_ratio(field.camera, zoom)
		for frame in 35:
			await physics_frame
		await process_frame
		var sample := "%s at %.1fx" % [label, zoom]
		if shelter.visible:
			var view: Rect2 = field.opening_hud._safe_rect().intersection(root.get_visible_rect())
			var mesh := mesh_screen(authored)
			var basis: Basis = field.camera.global_basis
			var canvas := root.get_visible_rect()
			var span := CampCamera.view_span(field.camera.size, canvas.size)
			var feet: Vector2 = field.camera.unproject_position(field.actor.global_position)
			var projected_height := float(field.layout.actor_height) * basis.y.y
			var player := Rect2(feet + Vector2(-.51, -projected_height - .105) / span * canvas.size,
				Vector2(1.02, projected_height + .205) / span * canvas.size)
			var covers := visible_hud_rects().any(func(other: Rect2):
				return other.intersects(mesh) or other.intersects(player))
			var status_hit := cue.visible and (cue.get_global_rect().intersects(mesh) or cue.get_global_rect().intersects(player))
			var entry_ok: bool = combined.active and combined.framed and field.opening_hud.objective_inspection and field.opening_hud.objective_compact
			framing[sample] = {"combined_live_compact": entry_ok, "mesh": str(mesh), "player": str(player), "safe": str(view), "hud_overlap": covers, "status_overlap": status_hit, "camera": str(field.camera.global_position), "projection_builds": combined.projection_builds}
			verify(sample + " applies compact camera and keeps roof/shell inside HUD-safe pixels", entry_ok and view.encloses(mesh) and view.encloses(player) and not covers and not status_hit)
		verify("%s at %.1fx cue avoids scene and HUD" % [label, zoom], verify_cue("%s at %.1fx" % [label, zoom]))
		if capture_directory.is_empty():
			continue
		var previous_scale := root.scaling_3d_scale
		if "--t11-independent-3d" in OS.get_cmdline_user_args():
			root.scaling_3d_scale = 1.0 / 6.0
		var metrics := {"window": str(root.size), "logical_view": str(root.get_visible_rect()), "content_scale_size": str(root.content_scale_size), "content_scale_factor": root.content_scale_factor, "3d_scale_before": previous_scale, "3d_scale_at_draw": root.scaling_3d_scale, "interactive_hud_rects": visible_hud_rects().map(func(r): return str(r))}
		raster_samples[sample] = metrics
		print("T11_RASTER_AT_DRAW " + JSON.stringify(metrics))
		RenderingServer.force_draw()
		var pixels := root.get_texture().get_image()
		var file_name := "%s-at-%sx.png" % [label, zoom]
		var folder := DirAccess.open(capture_directory)
		var safe := folder != null and not folder.is_link(file_name) and not folder.file_exists(file_name)
		var success := safe and pixels != null and not pixels.is_empty() and pixels.save_png(capture_directory.path_join(file_name)) == OK
		verify("saved rendered QA frame " + file_name, success)
		if success:
			captured.append(file_name)

func run() -> void:
	var profile := Profile.new()
	var args := OS.get_cmdline_user_args()
	if inner: capture_resolution = Vector2i(728, 656)
	if "--t11-software-low-shadow" in args:
		capture_resolution = Vector2i(364, 328)
		RenderingServer.directional_shadow_atlas_set_size(1024,true)
	for arg in args:
		if arg.begins_with("--t11-stage="):
			capture_stage = arg.trim_prefix("--t11-stage=")
	if capture_stage not in ["starter-eligible", "starter-preview", "starter-pending", "starter-cancelled", "starter-complete"]:
		push_error("Unsupported presentation stage.")
		quit(2)
		return
	if "--t11-independent-3d" in args:
		capture_resolution = Vector2i(2184, 1968)
	if not profile.configure(args):
		push_error("An isolated, marked /tmp profile is required.")
		quit(2)
		return
	var asset_file := ProjectSettings.globalize_path("res://").path_join(ASSET).simplify_path()
	for arg in args:
		if arg.begins_with("--t11-shelter-asset="):
			asset_file = arg.trim_prefix("--t11-shelter-asset=")
	if "--t11-capture-presentation" in args:
		if DisplayServer.get_name() == "headless" or not DirAccess.get_files_at(profile._dir).has(Profile.SENTINEL):
			push_error("Presentation captures require a display renderer and a disposable profile.")
			quit(2)
			return
		capture_directory = profile._dir
	var document := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	if FileAccess.get_sha256(asset_file) != ASSET_SHA or document.append_from_file(asset_file, gltf_state) != OK:
		push_error("The exact approved-for-rehearsal starter GLB is required.")
		quit(2)
		return

	var preexisting := FileAccess.get_sha256(profile._dir.path_join(FIELD_SAVE.PRIMARY))
	if cold_paid and preexisting.length() != 64:
		push_error("Cold-paid mode requires an existing disposable fixture save.")
		quit(2)
		return
	field = Scene.instantiate()
	root.add_child(field)
	current_scene = field
	layout = field.camp_layout
	await physics_frame
	for group in ([] if cold_paid else AUDIT_GROUPS.slice(0, 3)):
		for id in group:
			open_site(id)
		for frame in 10:
			await physics_frame

	shelter = Node3D.new()
	shelter.name = "QA_T11_Presentation_Shelter"
	field.add_child(shelter)
	var imported := document.generate_scene(gltf_state) as Node3D
	shelter.add_child(imported)
	var candidates := imported.find_children("*", "MeshInstance3D", true, false)
	if candidates.size() != 1:
		push_error("Expected one authored shelter mesh.")
		quit(3)
		return
	authored = candidates[0] as MeshInstance3D
	var aabb := shelter.global_transform.affine_inverse() * authored.global_transform * authored.get_aabb()
	var model_scale := PREVIEW_HEIGHT / aabb.size.y
	imported.scale = Vector3.ONE * model_scale
	imported.position = -model_scale * Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z)
	shelter.global_position = Vector3(SITE.x, 0.0, SITE.y)
	var shell := Rect2(Vector2(-aabb.size.x, -aabb.size.z) * model_scale * .5, Vector2(aabb.size.x, aabb.size.z) * model_scale)
	var computed := choose(shell)
	var site_valid: bool = str(SITE) in computed.passing_locations
	verify("stable authored site belongs to the selected fixture", site_valid)
	if cold_paid:
		verify("cold fixture reopened eight paid native conveyor lanes", int(computed.observed_paid_conveyor_routes) == 8)
	ghost.albedo_color = Color(.26, .65, 1.0, .48)
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	waiting.albedo_color = Color(1.0, .73, .28, .52)
	waiting.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Capture all governance-sensitive state before staging the presentation.
	if not cold_paid: field._persist_world()
	field.access.values.large_ui = large
	field._apply_hud_scale()
	if quiet:
		field.access.values.reduced_motion = true
		field.opening_hud.set_reduced_motion(true)
		initially_muted = AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, true)
	if not capture_directory.is_empty() or visual_fit_probes:
		root.size = capture_resolution
		var inside: Rect2 = layout.bounds().grow(-float(field.layout.actor_radius) - .10)
		var approach := VIEWING_SPOT
		verify("offset viewing spot stays inside this test camp",inside.has_point(approach))
		field.actor.global_position = Vector3(approach.x, field.actor.global_position.y, approach.y)
	for frame in 36: await physics_frame
	install_cue()
	var native_before := construction_ledger()
	var layout_before: Dictionary = layout.snapshot()
	var path := profile._dir.path_join(FIELD_SAVE.PRIMARY)
	var save_before := FileAccess.get_sha256(path)
	verify("native fixture has an actual isolated save hash", save_before.length() == 64)
	if cold_paid:
		verify("cold boot preserved exact source save bytes", save_before == preexisting)
	show_eligible(false)
	verify("distinct non-hue status for preview, pending and completion", STATUS[Phase.PREVIEW] != STATUS[Phase.COMMITTING] and STATUS[Phase.PREVIEW] != STATUS[Phase.COMPLETE] and STATUS[Phase.COMMITTING] != STATUS[Phase.COMPLETE])
	verify("status cue is static, not focusable and not a touch control", cue.modulate == Color.WHITE and cue.scale == Vector2.ONE and cue.rotation == 0. and cue.focus_mode == Control.FOCUS_NONE and cue.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	if quiet:
		verify("quiet preferences really active during same status checks", AudioServer.is_bus_mute(0) and field.access.values.reduced_motion and field.opening_hud.reduced_motion)
	verify_display("locked, no presentation", Phase.LOCKED, false, null)
	verify("locked refuses preview and commit", not preview_tier(STARTER) and request_commit() == -1)
	restore_presentation()
	verify_display("restoration without a live site or receipt stays locked", Phase.LOCKED, false, null)
	show_eligible(site_valid)
	verify_display("eligible, no artwork yet", Phase.ELIGIBLE, false, null)
	await capture("starter-eligible")
	verify("reinforced is not substituted by starter or primitive", not preview_tier(REINFORCED))
	verify("starter enters preview", preview_tier(STARTER))
	verify_display("preview uses the authored mesh with blue overlay", Phase.PREVIEW, true, ghost)
	await capture("starter-preview")
	await physics_frame
	var interrupted_token := request_commit()
	verify_display("committing still shows the authored mesh with pending overlay", Phase.COMMITTING, true, waiting)
	await capture("starter-pending")
	verify("pending and duplicate submit grant nothing", interrupted_token > 0 and witness.is_empty() and reveal_count == 0 and request_commit() == -1)
	await physics_frame
	cancel_before_receipt()
	verify_display("interrupted preview returns to eligible", Phase.ELIGIBLE, false, null)
	await capture("starter-cancelled")
	verify("late receipt after interruption cannot reveal", not settle(interrupted_token, true) and witness.is_empty())

	verify("can retry preview", preview_tier(STARTER))
	var rejected_token := request_commit()
	verify("old receipt during a new attempt cannot reveal", not settle(interrupted_token, true) and phase == Phase.COMMITTING)
	verify("negative receipt returns cleanly", not settle(rejected_token, false) and witness.is_empty() and reveal_count == 0)
	verify_display("rejected build has no installed artwork", Phase.ELIGIBLE, false, null)

	# Cancellation leaves the real controller's re-entry latch on. This is
	# a fixture reset to the independently verified old approach, then back
	# to the side spot, not a claim that a user traversed the entrance.
	if combined.about_to_reenter:
		var prior: Vector3 = field.actor.global_position
		var outside := doorstep(SITE, shell)
		assert(outside.distance_to(VIEWING_SPOT) > combined.EXIT_RANGE)
		field.actor.global_position = Vector3(outside.x, prior.y, outside.y)
		verify("valid attempt enters preview", preview_tier(STARTER))
		for frame in 3: await physics_frame
		verify("fresh preview clears camera re-entry latch at the other test approach", not combined.about_to_reenter and not combined.active)
		field.actor.global_position = prior
		for frame in 36: await physics_frame
	else:
		verify("valid attempt enters preview", preview_tier(STARTER))
	var accepted_token := request_commit()
	await physics_frame
	verify("only matching accepted witness completes", accepted_token > rejected_token and settle(accepted_token, true))
	verify_display("completed shelter uses the original materials", Phase.COMPLETE, true, null)
	await capture("starter-complete")
	if not capture_directory.is_empty(): verify("exactly one requested phase captured", captured == ["%s-at-2.0x.png" % capture_stage])
	verify("completed asset hash is exact and reveal count is one", witness.sha256 == ASSET_SHA and witness.generation == accepted_token and reveal_count == 1)
	verify("authored geometry ground-aligned at rehearsal scale", absf((authored.global_transform * authored.get_aabb()).position.y) < .001)
	verify("duplicate acceptance cannot reveal again", not settle(accepted_token, true) and reveal_count == 1)
	var exact_witness := witness.duplicate()
	witness["sha256"] = "wrong"
	restore_presentation()
	verify_display("mismatched artwork receipt is not rehydrated", Phase.ELIGIBLE, false, null)
	witness = exact_witness
	# Re-evaluating eligibility cannot demote a completed valid witness.
	show_eligible(false)
	verify_display("fixture rehydration renders completion without a second reveal", Phase.COMPLETE, true, null)
	verify("completed fixture cannot create a second commit", not preview_tier(STARTER) and request_commit() == -1 and reveal_count == 1)
	verify("native ledger and layout did not change", construction_ledger() == native_before and layout.snapshot() == layout_before)
	verify("isolated native save file bytes did not change", save_before == FileAccess.get_sha256(path))

	if quiet:
		verify("the completion status is still legible with motion and sound disabled", AudioServer.is_bus_mute(0) and field.opening_hud.reduced_motion and cue_text.text == visible_stage() and cue.visible)
		AudioServer.set_bus_mute(0, initially_muted)
	await Session.drain_field_audio(self, field)
	root.size_changed.disconnect(reflow_cue)
	field.field_camera = original_camera
	combined.detach()
	combined.local_panels = Callable()
	combined = null
	field.queue_free()
	await process_frame
	print("T11_SHELTER_PRESENTATION " + JSON.stringify({"checks": checks, "qa_only": true, "device": DisplayServer.get_name(), "captures": captured, "raster_samples": raster_samples, "cue_bounds": cue_bounds, "applied_framing": framing, "cold_paid": cold_paid, "large_ui": large, "simulated_fold_inner": inner, "reduced_motion_and_muted": quiet, "witness": witness, "reveal_count": reveal_count, "site": str(SITE), "save_sha256": save_before, "native_purchase_or_layout_changed_by_rehearsal": false, "scope": "Unpriced rehearsal; no production transaction, actual durability, rendering verdict, reinforced catalogue, animation or device approval."}))
	quit(1 if checks.values().has(false) else 0)
