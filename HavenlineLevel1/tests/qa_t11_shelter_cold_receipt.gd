extends "res://tests/qa_t11_shelter_presentation.gd"
## Simulated receipt belongs exclusively to this isolated fixture.
const PRIMARY := "qa-t11-shelter-receipt-v1.json"
const STAGE := "qa-t11-shelter-receipt-v1.stage"
const MODE_FLAG := "--t11-fixture-receipt-mode="
const MAX_BYTES := 4096
var profile := Profile.new()
var mode := ""

func safe_directory() -> DirAccess:
	# Recheck the disposable directory on every read and write. Neither native
	# save filename is ever an output path for this component.
	if not profile.configure(OS.get_cmdline_user_args()):
		return null
	var directory := DirAccess.open(profile._dir)
	if not directory or directory.is_link(PRIMARY) or directory.is_link(STAGE) or directory.dir_exists(PRIMARY) or directory.dir_exists(STAGE):
		return null
	return directory

func make_receipt(generation: int) -> Dictionary:
	return {"tier": STARTER, "sha256": ASSET_SHA, "generation": generation, "site": str(SITE), "kind": "t11-qa-only-v1"}

func read_fixture(name: String) -> Dictionary:
	if name not in [PRIMARY, STAGE] or not safe_directory():
		return {}
	var source := FileAccess.open(profile._dir.path_join(name), FileAccess.READ)
	if not source or source.get_length() > MAX_BYTES:
		return {}
	var envelope: Variant = JSON.parse_string(source.get_as_text())
	if not envelope is Dictionary or envelope.size() != 2:
		return {}
	var body: Variant = envelope.get("body")
	if not body is String or envelope.get("sha256") != body.sha256_text():
		return {}
	var receipt: Variant = JSON.parse_string(body)
	if not receipt is Dictionary:
		return {}
	var generation: Variant = receipt.get("generation")
	if not (generation is float or generation is int) or generation < 1 or generation > 2 or generation != floorf(generation):
		return {}
	var expected := make_receipt(int(generation))
	if body != JSON.stringify(expected):
		return {}
	return expected

func stage_fixture(generation: int) -> bool:
	var directory := safe_directory()
	if not directory or directory.file_exists(PRIMARY):
		return false
	if directory.file_exists(STAGE) and directory.remove(STAGE) != OK:
		return false
	var body := JSON.stringify(make_receipt(generation))
	var output := FileAccess.open(profile._dir.path_join(STAGE), FileAccess.WRITE)
	if not output:
		return false
	output.store_string(JSON.stringify({"body": body, "sha256": body.sha256_text()}))
	output.flush()
	var written := output.get_error() == OK
	output.close()
	return written and read_fixture(STAGE) == make_receipt(generation)

func publish_fixture(generation: int) -> bool:
	var directory := safe_directory()
	if not directory or directory.file_exists(PRIMARY) or read_fixture(STAGE) != make_receipt(generation):
		return false
	return directory.rename(STAGE, PRIMARY) == OK and read_fixture(PRIMARY) == make_receipt(generation)

func accept_published(generation: int) -> bool:
	if read_fixture(PRIMARY) != make_receipt(generation):
		return false
	return settle(generation, true)

func safe_rehydrate() -> bool:
	var receipt := read_fixture(PRIMARY)
	witness = {}
	if not receipt.is_empty():
		token = receipt.generation
		witness = receipt
	restore_presentation()
	return not receipt.is_empty()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var asset_file := ProjectSettings.globalize_path("res://").path_join(ASSET).simplify_path()
	for arg in args:
		if arg.begins_with(MODE_FLAG): mode = arg.trim_prefix(MODE_FLAG)
		if arg.begins_with("--t11-shelter-asset="): asset_file = arg.trim_prefix("--t11-shelter-asset=")
	var directory := safe_directory()
	if not directory or mode not in ["interrupt", "retry", "reopen"]:
		push_error("Requires one of interrupt, retry or reopen and a valid marked disposable profile with safe fixture paths.")
		quit(2)
		return
	var exact_state := GLTFState.new()
	var doc := GLTFDocument.new()
	if FileAccess.get_sha256(asset_file) != ASSET_SHA or doc.append_from_file(asset_file, exact_state) != OK:
		push_error("The exact starter asset is required.")
		quit(2)
		return

	var native_path := profile._dir.path_join(FIELD_SAVE.PRIMARY)
	var startup_sha := FileAccess.get_sha256(native_path) if directory.file_exists(FIELD_SAVE.PRIMARY) else ""
	if mode == "interrupt" and (not startup_sha.is_empty() or directory.file_exists(PRIMARY) or directory.file_exists(STAGE)):
		push_error("Begin the interrupt run with a fresh disposable profile.")
		quit(2)
		return
	if mode != "interrupt" and startup_sha.length() != 64:
		push_error("Retry and reopen must use the already seeded camp profile.")
		quit(2)
		return
	field = Scene.instantiate()
	root.add_child(field)
	current_scene = field
	layout = field.camp_layout
	await physics_frame
	if mode == "interrupt":
		for group in AUDIT_GROUPS:
			for id in group: open_site(id)
			for frame in 10: await physics_frame
	else:
		# Cold processes load the fixture camp from the unrelated native save;
		# do not seed or purchase any of its offers again.
		for frame in 40: await physics_frame
		verify("cold startup left native save bytes unchanged", startup_sha == FileAccess.get_sha256(native_path))

	var mesh_scene := doc.generate_scene(exact_state) as Node3D
	shelter = Node3D.new()
	shelter.name = "QA_T11_Cold_Receipt_Shelter"
	field.add_child(shelter)
	shelter.add_child(mesh_scene)
	var candidates := mesh_scene.find_children("*", "MeshInstance3D", true, false)
	if candidates.size() != 1:
		push_error("Expected one authored shelter mesh.")
		quit(3)
		return
	authored = candidates[0] as MeshInstance3D
	var extent := shelter.global_transform.affine_inverse() * authored.global_transform * authored.get_aabb()
	var scale_factor := PREVIEW_HEIGHT / extent.size.y
	mesh_scene.scale = Vector3.ONE * scale_factor
	mesh_scene.position = -scale_factor * Vector3(extent.get_center().x, extent.position.y, extent.get_center().z)
	shelter.global_position = Vector3(SITE.x, 0.0, SITE.y)
	var bounds := Rect2(Vector2(-extent.size.x, -extent.size.z) * scale_factor * .5, Vector2(extent.size.x, extent.size.z) * scale_factor)
	var placement := choose(bounds)
	var viable: bool = placement.observed_paid_conveyor_routes == 8 and str(SITE) in placement.passing_locations
	verify("exact starter site still passes the saved paid camp fixture", viable)
	show_eligible(viable)
	ghost.albedo_color = Color(.26, .65, 1.0, .48)
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	waiting.albedo_color = Color(1.0, .73, .28, .52)
	waiting.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var save_before := FileAccess.get_sha256(native_path)
	var inventory_before := construction_ledger()
	var camp_before: Dictionary = layout.snapshot()
	verify("seeded native save file exists and is hashable", save_before.length() == 64)
	match mode:
		"interrupt":
			verify("preview is available", preview_tier(STARTER))
			request_commit()
			verify_display("pending uses the authored mesh with its pending overlay", Phase.COMMITTING, true, waiting)
			verify("fully validated stage exists without a primary", token == 1 and stage_fixture(token) and not directory.file_exists(PRIMARY))
			verify("staging alone creates no completion", not accept_published(token) and phase == Phase.COMMITTING and witness.is_empty() and reveal_count == 0)
			# Exit this Godot process at the injected stage-only interruption.
			# No synthetic receipt acceptance or publish call is made.
		"retry":
			verify("retry process sees the interrupted stage on disk", read_fixture(STAGE) == make_receipt(1))
			verify("only the primary can rehydrate", not safe_rehydrate() and not directory.file_exists(PRIMARY))
			verify_display("cold reopen after interruption has no installed mesh", Phase.ELIGIBLE, false, null)
			verify("the interrupted run never fired reveal", reveal_count == 0 and witness.is_empty())
			token = 1 # Known injected attempt from this named test, not staged authority.
			verify("retry enters preview", preview_tier(STARTER))
			request_commit()
			verify("retry creates a different generation", token == 2)
			verify("stale in-memory acceptance is rejected while retry is pending", not settle(1, true))
			verify("retry stage replaces interrupted stage and remains pending", stage_fixture(token) and phase == Phase.COMMITTING and reveal_count == 0)
			verify("verified fixture primary is atomically promoted", publish_fixture(token) and not directory.file_exists(STAGE))
			verify("published receipt is exact before presentation accepts it", read_fixture(PRIMARY) == make_receipt(token))
			verify("retry reveals exactly once after fixture promotion", accept_published(token) and reveal_count == 1)
			verify("repeat durable acceptance does not replay reveal", not accept_published(token) and reveal_count == 1)
			verify_display("installed shell uses original authored materials", Phase.COMPLETE, true, null)
			verify("cannot replace published fixture receipt", not stage_fixture(token) and not publish_fixture(token))
		"reopen":
			verify("cold process reads exact promoted receipt", read_fixture(PRIMARY) == make_receipt(2) and not directory.file_exists(STAGE))
			verify("primary rehydrates without input from stage or presentation process", safe_rehydrate() and token == 2)
			verify_display("cold process sees installed authored mesh", Phase.COMPLETE, true, null)
			verify("rehydration replays no reveal and accepts no duplicate", reveal_count == 0 and not settle(token, true) and not preview_tier(STARTER) and request_commit() == -1)
			verify("repeat rehydrate still does not create a reveal", safe_rehydrate() and reveal_count == 0)
	verify("native ledger and camp layout did not change", inventory_before == construction_ledger() and camp_before == layout.snapshot())
	verify("native save bytes stayed identical during the receipt scenario", save_before == FileAccess.get_sha256(native_path))
	var result := {"mode": mode, "pid": OS.get_process_id(), "checks": checks, "qa_only": true, "native_save_sha256": save_before, "fixture_primary_authoritative": directory.file_exists(PRIMARY), "fixture_stage_exists": directory.file_exists(STAGE), "phase": Phase.keys()[phase], "receipt": read_fixture(PRIMARY), "reveal_count": reveal_count, "rendered_pixels": false}
	await Session.drain_field_audio(self, field)
	field.queue_free()
	await process_frame
	print("T11_SHELTER_FIXTURE_COLD " + JSON.stringify(result))
	quit(1 if checks.values().has(false) else 0)
