extends "res://tests/qa_t11_shelter_placement.gd"
## Explicit, unpriced rehearsal. The in-memory witness below is *not* a save or
## purchase authority. No production code loads this test or reads its receipts.
const SITE := Vector2(-3.5, 2.5)
const FIELD_SAVE := preload("res://field_save.gd")
const STARTER := "starter"
const REINFORCED := "reinforced"
enum Phase { LOCKED, ELIGIBLE, PREVIEW, COMMITTING, COMPLETE }

var phase := Phase.LOCKED
var site_eligible := false
var token := 0
var reveal_count := 0
var capture_directory := ""
var capture_resolution := Vector2i(1080, 2520)
var captured: Array[String] = []
var witness := {} # Ephemeral monotonic commit fixture; no disk writes.
var shelter: Node3D
var authored: MeshInstance3D
var ghost := StandardMaterial3D.new()
var waiting := StandardMaterial3D.new()

func paint() -> void:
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

func capture(label: String) -> void:
	if capture_directory.is_empty():
		return
	root.size = capture_resolution
	for zoom in [1.0, 1.6]:
		field.trial_camera.set_ratio(field.camera, zoom)
		for frame in 35:
			await physics_frame
		await process_frame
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

	field = Scene.instantiate()
	root.add_child(field)
	current_scene = field
	layout = field.camp_layout
	await physics_frame
	for group in AUDIT_GROUPS:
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
	var site_valid: bool = computed.observed_paid_conveyor_routes == 8 and str(SITE) in computed.passing_locations
	verify("stable site still passes the late paid fixture", site_valid)
	ghost.albedo_color = Color(.26, .65, 1.0, .48)
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	waiting.albedo_color = Color(1.0, .73, .28, .52)
	waiting.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Capture all governance-sensitive state before staging the presentation.
	if not capture_directory.is_empty():
		var door := doorstep(SITE, shell)
		var inside: Rect2 = layout.bounds().grow(-float(field.layout.actor_radius) - .10)
		var approach := (door + Vector2(0., .40)).clamp(inside.position, inside.end)
		field.actor.global_position = Vector3(approach.x, field.actor.global_position.y, approach.y)
	var native_before := construction_ledger()
	var layout_before: Dictionary = layout.snapshot()
	var path := profile._dir.path_join(FIELD_SAVE.PRIMARY)
	var save_before := FileAccess.get_sha256(path)
	verify("native fixture has an actual isolated save hash", save_before.length() == 64)
	show_eligible(false)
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

	verify("valid attempt enters preview", preview_tier(STARTER))
	var accepted_token := request_commit()
	await physics_frame
	verify("only matching accepted witness completes", accepted_token > rejected_token and settle(accepted_token, true))
	verify_display("completed shelter uses the original materials", Phase.COMPLETE, true, null)
	await capture("starter-complete")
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

	await Session.drain_field_audio(self, field)
	field.queue_free()
	await process_frame
	print("T11_SHELTER_PRESENTATION " + JSON.stringify({"checks": checks, "qa_only": true, "device": DisplayServer.get_name(), "captures": captured, "witness": witness, "reveal_count": reveal_count, "site": str(SITE), "save_sha256": save_before, "native_purchase_or_layout_changed_by_rehearsal": false, "scope": "Unpriced rehearsal; no production transaction, actual durability, rendering verdict, reinforced catalogue, animation or device approval."}))
	quit(1 if checks.values().has(false) else 0)
