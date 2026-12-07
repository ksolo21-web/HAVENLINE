extends "res://tests/qa_camp_layout.gd"
const Save = preload("res://field_save.gd")
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
const WALL_ID := "north_counter"
const SAVED_X := 4.0
const LEGACY_Z := -9.0

func run() -> void:
	var guard := Save.new()
	var args := OS.get_cmdline_user_args()
	if not guard.requested(args) or not guard.configure(args):
		quit(2)
		return
	var seed := "--north-migration-seed" in args
	var cold_boot := "--layout-cold" in args
	if seed == cold_boot or "--layout-tier" in args:
		printerr("Select exactly one of --north-migration-seed or --layout-cold.")
		quit(2)
		return
	var dir := DirAccess.open(guard.directory)
	var has_primary := dir.file_exists(Save.PRIMARY)
	if has_primary == seed or dir.is_link(Save.BACKUP) or (seed and dir.file_exists(Save.BACKUP)):
		printerr("Seed requires no primary or backup; cold boot requires a primary.")
		quit(2)
		return
	if cold_boot:
		var detached := Inventory.new()
		if not detached.configure(Progress.Levels.campaign_offers()):
			quit(2)
			return
		var raw := guard._read(detached,guard.directory.path_join(Save.PRIMARY),"",false)
		if raw.get("state",{}).get("world",{}).get("layout",{}).get(WALL_ID) != [SAVED_X,LEGACY_Z]:
			printerr("Cold boot requires the seeded old north-wall coordinate in the verified primary.")
			quit(2)
			return
	await super.run()

func live() -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:
		open_site(id)
	await physics_frame
	var now: Vector2 = layout.center(WALL_ID)
	var target := Vector2(SAVED_X,now.y)
	verify("paid north counter is present on the newer wall",layout.owned(WALL_ID) and not is_equal_approx(now.y,LEGACY_Z) and layout.reason(WALL_ID,target).is_empty())
	if checks.values().has(false): return
	field.set_physics_process(false)
	field.flush_saves()
	var captured:Dictionary = field._capture_save()
	var state:Dictionary = captured.state
	state.world.layout[WALL_ID]=[SAVED_X,LEGACY_Z]
	var detached := Inventory.new()
	verify("original serialized state accepts the old coordinate shape",detached.configure(captured.costs) and detached.restore(state))
	if checks.values().has(false): return
	verify("detached save retains the legacy coordinate verbatim",detached.world_state.layout.get(WALL_ID)==[SAVED_X,LEGACY_Z])
	verify("native save store writes the disposable legacy-coordinate journal",field.field_save.commit(detached)==OK)
	var readback := Inventory.new()
	verify("native store returns the legacy bytes before game layout restore",readback.configure(captured.costs) and field.field_save.load_into(readback)==OK and readback.world_state.layout.get(WALL_ID)==[SAVED_X,LEGACY_Z])
	log_entries.append(detached.world_state.layout)

func cold() -> void:
	var now: Vector2 = layout.original[WALL_ID]
	var actual: Vector2 = layout.center(WALL_ID)
	var target := Vector2(SAVED_X,now.y)
	verify("cold fixture loaded paid counter receipt",layout.owned(WALL_ID) and field.inventory.build_order.count(layout.Rules.SECOND)==1)
	verify("cold restore moves the saved bay onto the new wall without changing X",actual.is_equal_approx(target) and not is_equal_approx(target.y,LEGACY_Z))
	verify("cold migration permits game progress",not field.persist_blocked)
	verify("counter model guard is at the migrated bay",is_equal_approx(field.counter.guard.global_position.x,target.x) and is_equal_approx(field.counter.guard.global_position.z,target.y))
	print("NORTH_WALL ",JSON.stringify({"target":str(target),"actual":str(actual),"blocked":field.persist_blocked,"reason":field.persist_error}))
	log_entries.append(layout.snapshot())
