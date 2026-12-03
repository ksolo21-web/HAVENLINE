extends SceneTree

const Session = preload("res://tests/lifecycle_test_profile.gd")
const Profile = preload("res://opening_save.gd")
const Inventory = preload("res://field_inventory.gd")
const Store = preload("res://field_save.gd")
const SELF := "res://tests/qa_player_carry_capacity.gd"
const STRESS_BUNDLES := 2500
var checks := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--earn") or args.has("--reopen"):
		var guard := Profile.new()
		if not guard.configure(args):
			quit(2)
			return
		run.call_deferred()
		return
	var directory := Session.make_directory()
	if directory.is_empty():
		quit(2)
		return
	var code := Session.child(SELF,directory,"--earn")
	if code == 0: code = Session.child(SELF,directory,"--reopen")
	Session.remove_owned(directory)
	quit(code)

func run() -> void:
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_physics_process(false)
	var book: Inventory = world.inventory
	var earn := "--earn" in OS.get_cmdline_user_args()
	if earn:
		# Cross 100 bundles on each independent lane. The next two entries
		# go through the same pickup, animation, HUD and save calls as play.
		# Fuel is refined only (Compass ruling relayed by Alfred, Nov 30 2026
		# 12:33 PM EST, exact plan 12:34 PM EST). Keep this loop for every
		# kind except fuel. crude_oil stays on the pickup path.
		for kind: String in Inventory.KINDS:
			if kind == "fuel":
				continue
			for index in 99: book.collect("%s-%d" % [kind,index],kind)
		world.carry.sync()
		for kind: String in Inventory.KINDS:
			if kind == "fuel":
				continue
			var crossed := true
			for index in [99,100]:
				crossed = world.carry.pickup("%s-%d" % [kind,index],kind,world.actor.global_position) and crossed
				world.carry.advance(1.)
			checks[kind + " crosses 100 bundles in the live HUD"] = crossed and world.opening_hud.numbers[kind].text == str(Inventory.display_units(kind,101))
			for index in range(101, STRESS_BUNDLES):
				book.collect("%s-%d" % [kind,index],kind)
		var fuel_before: int = int(book.carried.fuel)
		var collect_always_false: bool = not book.collect("fabricated-fuel","fuel") and not book.collect("fuel-100","fuel") and int(book.carried.fuel) == fuel_before
		var funded: bool = _fund_storehouse(world)
		var crude_ok: bool = funded
		for index in STRESS_BUNDLES:
			crude_ok = crude_ok and book.collect("refinery-crude-%d" % index, "crude_oil")
		crude_ok = crude_ok and book.deposit("crude_oil", STRESS_BUNDLES)
		world.carry.sync()
		var chip_hidden: bool = (not world.opening_hud.cells.fuel.visible) and int(book.carried.fuel) == 0
		var hud_100: bool = false
		var hud_101: bool = false
		var at_2500: bool = false
		if crude_ok and _refine(world, 99):
			var forged: Dictionary = book.snapshot()
			forged.stored.fuel = int(forged.stored.fuel) + 1
			var probe := Inventory.new()
			checks["invented fuel balance is rejected"] = probe.configure(world.Progress.offers()) and not probe.restore(forged)
			var first: bool = _withdraw_fuel(world) and int(book.carried.fuel) == 99
			checks["fuel chip stays hidden until carried"] = chip_hidden and first and world.opening_hud.cells.fuel.visible
			hud_100 = first and _refine(world, 1) and _withdraw_fuel(world) and int(book.carried.fuel) == 100 and world.opening_hud.numbers.fuel.text == "100"
			hud_101 = hud_100 and _refine(world, 1) and _withdraw_fuel(world) and int(book.carried.fuel) == 101 and world.opening_hud.numbers.fuel.text == "101"
			at_2500 = hud_101 and _refine(world, STRESS_BUNDLES - 101) and _withdraw_fuel(world) and int(book.carried.fuel) == STRESS_BUNDLES
		else:
			checks["invented fuel balance is rejected"] = false
			checks["fuel chip stays hidden until carried"] = false
		checks["fuel crosses 100 bundles in the live HUD"] = hud_100 and hud_101
		fuel_before = int(book.carried.fuel)
		collect_always_false = collect_always_false and not book.collect("fuel-after-refine","fuel") and int(book.carried.fuel) == fuel_before
		checks["fuel replay ignored"] = collect_always_false
		world._inventory_changed()
		checks["large pack saved"] = not world.persist_blocked
		print("FUEL_PATH funded=", funded, " crude_ok=", crude_ok, " hud_100=", hud_100, " hud_101=", hud_101, " at_2500=", at_2500, " carried_fuel=", int(book.carried.fuel), " stored_fuel=", int(book.stored.fuel), " stored_crude=", int(book.stored.crude_oil), " house_tier=", world.depot.house.tier, " persist_blocked=", world.persist_blocked)
	for kind: String in Inventory.KINDS:
		if kind == "fuel":
			checks["fuel exact balance"] = int(book.carried[kind]) == STRESS_BUNDLES and world.opening_hud.numbers[kind].text == "2500"
			if not earn:
				var before: int = int(book.carried.fuel)
				checks["fuel replay ignored"] = not book.collect("fuel-100","fuel") and not book.collect("fabricated-fuel","fuel") and int(book.carried.fuel) == before
			continue
		checks[kind + " exact balance"] = int(book.carried[kind]) == STRESS_BUNDLES and world.opening_hud.numbers[kind].text == str(Inventory.display_units(kind,STRESS_BUNDLES))
		checks[kind + " replay ignored"] = not book.collect("%s-100" % kind,kind)
	checks["compressed marked slot"] = FileAccess.get_file_as_bytes(world.field_save.directory.path_join(Store.PRIMARY)).slice(0,4).get_string_from_ascii() == "GCPF"
	var passed := not checks.values().has(false)
	print(JSON.stringify({"phase":"earn" if earn else "cold reopen","units_per_material":Inventory.Progress.units(STRESS_BUNDLES),"checks":checks,"passed":passed}))
	await Session.drain_field_audio(self,world)
	world.free()
	quit(0 if passed else 1)

func _fund_storehouse(world) -> bool:
	var book: Inventory = world.inventory
	for plot: String in [world.Progress.HEARTH, world.Progress.FIRST, "storage_wood"]:
		for kind: String in book.remaining(plot):
			var required: int = book.remaining(plot)[kind]
			for n in required:
				if not book.collect("fund-%s-%s-%d" % [plot, kind, n], kind):
					return false
			if not book.payment(plot, kind, false, required):
				return false
		world._inventory_changed()
		if not book.complete(plot):
			return false
	world._apply_hearth(true, false)
	world._inventory_changed()
	return world.camp_active and world.depot.house.tier > 0 and not world.persist_blocked

func _refine(world, count: int) -> bool:
	var book: Inventory = world.inventory
	for _i in count:
		var crude0: int = int(book.stored.crude_oil)
		var fuel0: int = int(book.stored.fuel)
		if crude0 <= 0:
			return false
		world.depot.advance_refinery(book.Settlement.REFINERY_SECONDS)
		var token: String = String(book.Settlement.REFINERY_TOKEN) + str(book.settlement.refinery.batches)
		if int(book.stored.crude_oil) != crude0 - 1 or int(book.stored.fuel) != fuel0 + 1 or book.collected.get(token) != "fuel":
			return false
	return true

func _withdraw_fuel(world) -> bool:
	var exchange = world.settlement_loop.exchange
	var at: Vector3 = exchange.pickup_position("fuel")
	if not at.is_finite():
		return false
	world.actor.global_position = at
	var taken: int = int(world.inventory.stored.fuel)
	if taken <= 0:
		return false
	var carried0: int = int(world.inventory.carried.fuel)
	if not exchange.withdraw("fuel"):
		return false
	if int(world.inventory.stored.fuel) != 0 or int(world.inventory.carried.fuel) != carried0 + taken:
		return false
	world.carry.sync()
	world._inventory_changed()
	return true
