extends "res://tests/qa_t11_basic_placement.gd"

func by_contract() -> Dictionary:
	# Inventory.snapshot already detaches each mutable container under the
	# pinned inventory schema. This probe is not an engine override.
	field.inventory.world_state = field.lifecycle.snapshot()
	return {"costs":field.inventory.configured_costs.duplicate(true), "state":field.inventory.snapshot()}

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	var book = field.inventory
	var count := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--history="): count=int(arg.trim_prefix("--history="))
	var accepted := 0
	for i in count:
		if book.collect("capture-copy-wood-%07d" % i,"wood"): accepted += 1
	verify("native history and matching stock", accepted==count and book.deposit("wood",accepted))
	field._persist_world()
	verify("baseline save valid", not field.persist_blocked)
	var native: Dictionary = field._capture_save()
	var detached := by_contract()
	verify("full native and single-copy snapshots are identical", native==detached)
	var before: int = book.stored.wood
	verify("world ledger advances after both captures", book.collect("capture-copy-next","wood") and book.deposit("wood",1))
	verify("later receipt and stock do not alias single-copy capture", not detached.state.collected.has("capture-copy-next") and detached.state.stored.wood==before)
	var old_order: Array = book.build_order.duplicate()
	# Temporary reversible mutation only; inspect deep production state isolation.
	book.build_order.append("probe")
	book.settlement.refinery.seconds = .25
	verify("mutable production state is detached", detached.state.build_order==old_order and detached.state.settlement.refinery.seconds==0.)
	book.build_order.pop_back()
	book.settlement.refinery.seconds = 0.
	var target: Array = [DEST.x,DEST.y]
	detached.state.world.layout[COOKER] = target
	verify("staged layout does not alter physical site or live world snapshot", layout.center(COOKER)!=DEST and not book.world_state.layout.has(COOKER))
	var fresh := by_contract()
	fresh.state.world.layout[COOKER] = target
	var scheduler=field.save_scheduler
	scheduler.last_start_msec=-1000000
	scheduler.request()
	var result: Dictionary = scheduler.flush(func():return fresh)
	verify("native worker validates and commits detached candidate", result.get("result",-1)==OK and result.state.world.layout[COOKER]==target and result.state.stored.wood==before+1)
	report={"history":count,"receipt_count":book.collected.size(),"baseline_ms":[],"single_copy_ms":[],"xy":target,"wood":before+1}
	for i in 13:
		for use_single: bool in ([false,true] if i%2==0 else [true,false]):
			var t0 := Time.get_ticks_usec()
			var staged: Dictionary = by_contract() if use_single else field._capture_save()
			var dt := (Time.get_ticks_usec()-t0)/1000.
			if i > 0: report["single_copy_ms" if use_single else "baseline_ms"].append(dt)
			if int(staged.state.stored.wood)!=before+1:
				verify("captured exact live stock in benchmark",false)
				return
	var witness := FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	verify("cold location and stock match detached native commit", not field.persist_blocked and layout.center(COOKER).is_equal_approx(Vector2(saved.xy[0],saved.xy[1])) and int(field.inventory.stored.wood)==int(saved.wood))
	verify("cold retains one cooker purchase", field.inventory.build_order.count(COOKER)==1)
