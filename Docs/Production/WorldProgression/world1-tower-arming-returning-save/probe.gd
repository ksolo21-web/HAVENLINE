extends "res://tests/qa_t11_basic_placement.gd"
const SPOT := Vector3(-45., 0., -42.)

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2"]:
		open_site(id)
	var clock = field.encounters.raids.clock
	field.actor.global_position = SPOT
	verify("native precondition: priced tower offered but not bought", field.inventory.offer_open("watchtower") and not field.inventory.complete("watchtower") and clock.phase == "quiet" and clock.seconds_left == 1200.)
	field.encounters.raids.advance(1190.)
	verify("native unpaid camp has only ten seconds until warning", clock.phase == "quiet" and clock.seconds_left == 10.)
	field._persist_world()
	field.flush_saves()
	var disk := profile.path_join(field.FieldSave.PRIMARY)
	var envelope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(disk))
	var payload: Dictionary = JSON.parse_string(envelope.payload)
	verify("native disk wrote quiet timer with correct digest", not field.persist_blocked and envelope.sha256 == String(envelope.payload).sha256_text() and payload.world.pack.raid.phase == "quiet" and payload.world.pack.raid.seconds_left == 10.)
	report = {"save_sha256": FileAccess.get_sha256(disk), "pid": OS.get_process_id()}
	var f := FileAccess.open(profile.path_join("arming-witness.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var witness: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("arming-witness.json")))
	verify("new process opens exact prior journal", OS.get_process_id() != int(witness.pid) and not field.persist_blocked and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY)) == witness.save_sha256)
	var clock = field.encounters.raids.clock
	var loaded: float = clock.seconds_left
	# Boot can consume at most one standard physics tick before the test takes control.
	verify("unpaid quiet-clock progress survives cold boot", clock.phase == "quiet" and loaded > 9.95 and loaded <= 10. and not field.inventory.complete("watchtower"))
	# Cold process fixture IDs must not overlap the earlier supply receipts.
	receipt_id = 10000
	open_site("watchtower")
	var after_payment: float = clock.seconds_left
	verify("native tower purchase records exactly one paid tower", field.inventory.complete("watchtower") and field.inventory.build_order.count("watchtower") == 1 and not field.persist_blocked)
	verify("buying the tower inherits the spent countdown instead of starting at 1200", is_equal_approx(after_payment, loaded))
	field.actor.global_position = SPOT
	field.encounters.raids.advance(9.)
	verify("after nine post-purchase seconds the camp is still quiet", clock.phase == "quiet" and clock.raids_started == 0)
	field.encounters.raids.advance(1.)
	verify("warning starts by ten seconds after purchase, with no wolves yet", clock.phase == "warning" and clock.seconds_left == 300. and clock.raids_started == 0 and not clock.entrance.is_empty())
	report = {"quiet_seconds_on_reopen": loaded, "quiet_seconds_just_after_payment": after_payment, "warning_after_paid_sim_seconds_max": 10, "warning_duration_seconds": clock.seconds_left, "entrance": clock.entrance}
