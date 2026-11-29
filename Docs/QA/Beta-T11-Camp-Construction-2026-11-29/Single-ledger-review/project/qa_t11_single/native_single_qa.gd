extends SceneTree
const Profile = preload("res://opening_save.gd")
const Inventory = preload("res://field_inventory.gd")
const Store = preload("res://field_save.gd")
const Progress = preload("res://field_progression.gd")
const Contract = preload("res://qa_t11_single/synthetic_contract.gd")
const Adapter = preload("res://qa_t11_single/prototype_adapter.gd")
const FIXTURE := "dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e"
const MARKER := "T11-SINGLE-LEDGER-DISPOSABLE\n"
const ASSET := "res://tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb"
const BASE := "49a58f76e8907424de1682a355c25de02cb7e721"
var checks := {}
var directory := ""
var primary := ""

func _initialize() -> void:
	call_deferred("run")

func check(label: String, ok: bool) -> bool:
	checks[label] = ok
	return ok

func done(stage: String, extra := {}) -> void:
	var report := {"stage":stage,"checks":checks,"count":checks.size(),"passed":not checks.values().has(false),
		"base":BASE,"qa_only":true}
	report.merge(extra,true)
	print("T11_SINGLE_NATIVE " + JSON.stringify(report))
	quit(0 if report.passed else 1)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard := Profile.new()
	if not check("isolated project and profile positively marked",FileAccess.get_file_as_string("res://QA_SINGLE_LEDGER_MARK")==MARKER
		and guard.configure(args) and guard._dir.begins_with("/tmp/havenline-l1-v3-t11-single-")):
		done("guard")
		return
	directory=guard._dir
	primary=directory.path_join(Store.PRIMARY)
	var book := Inventory.new()
	var store := Store.new()
	var adapter := Adapter.new()
	if not check("native ledger config and existing journal load into isolated book",
		book.configure(Progress.offers()) and store.configure(args) and store.load_into(book)==OK and adapter.setup(book,store)):
		done("loading")
		return
	if args.has("--t11-single-writer"):
		write_once(adapter,store)
	elif args.has("--t11-single-cold"):
		cold(adapter,store)
	else:
		check("explicit stage selected",false)
		done("guard")

func snapshot(adapter: Adapter,store: Store) -> Dictionary:
	return {"inventory":adapter.live.snapshot(),"pending":adapter.pending.duplicate(true),
		"revision":store.revision,"committed":store.committed_state.duplicate(true),"primary":FileAccess.get_sha256(primary)}

func write_once(adapter: Adapter,store: Store) -> void:
	var book := adapter.live
	if not check("exact synthetic source has no experimental completion",
		FileAccess.get_sha256(primary)==FIXTURE and book.qa_single_completed.is_empty()):
		done("writer")
		return
	check("fund inputs via actual isolated collection",
		book.collect("qa-only-native-wood-a","wood") and book.collect("qa-only-native-wood-b","wood") and book.collect("qa-only-native-stone-a","stone"))
	var exact := Contract.expected_receipt()
	var before := snapshot(adapter,store)
	check("carried-only unchanged, no commit attempted",
		adapter.submit(exact).status=="insufficient_stored" and snapshot(adapter,store)==before)
	check("one of each legitimately deposited",book.deposit("wood",1) and book.deposit("stone",1))
	before=snapshot(adapter,store)
	check("mixed availability missing one stored wood is unchanged",
		adapter.submit(exact).status=="insufficient_stored" and snapshot(adapter,store)==before)
	check("final input stored and extra carried wood left untouched",
		book.deposit("wood",1) and book.collect("qa-only-native-extra-carried","wood"))
	if not check("funded baseline persists with exact unmodified journal code",
		store.commit(book)==OK and book.stored.wood==2 and book.stored.stone==1 and book.carried.wood==1):
		done("writer")
		return
	before=snapshot(adapter,store)
	var wrong := exact.duplicate(true)
	wrong.schema=2
	check("future experimental schema fails closed",adapter.submit(wrong).status=="invalid" and snapshot(adapter,store)==before)
	wrong=exact.duplicate(true)
	wrong.debits.wood=3
	check("modified debit amount fails closed",adapter.submit(wrong).status=="invalid" and snapshot(adapter,store)==before)
	var scope := DirAccess.open(directory)
	check("deliberate competing writer lock acquired",scope.make_dir(Store.LOCK)==OK)
	var owner := "owner-" + str(OS.get_process_id())
	var marker := FileAccess.open(directory.path_join(Store.LOCK).path_join(owner),FileAccess.WRITE)
	if not check("live lock owner marker established",marker!=null):
		done("writer")
		return
	marker.close()
	var rejected := adapter.submit(exact)
	check("lock rejection restores entire live, pending and journal snapshot and exact bytes",
		rejected.status=="journal_rejected" and rejected.error==ERR_BUSY and snapshot(adapter,store)==before)
	check("live competing lock released",scope.remove(Store.LOCK.path_join(owner))==OK and scope.remove(Store.LOCK)==OK)
	if not check("whole row debit and completed row publish together on successful retry",
		adapter.submit(exact).status=="committed" and adapter.live.qa_single_completed==exact and adapter.pending.is_empty()
		and store.committed_state==adapter.live.snapshot() and FileAccess.get_sha256(primary)!=before.primary):
		done("writer")
		return
	var after := snapshot(adapter,store)
	check("exact stored-only debit, remaining native state unchanged",
		after.inventory.stored.wood==before.inventory.stored.wood-2 and after.inventory.stored.stone==before.inventory.stored.stone-1
		and after.inventory.carried==before.inventory.carried and after.inventory.collected==before.inventory.collected
		and after.inventory.paid==before.inventory.paid and after.inventory.build_order==before.inventory.build_order
		and after.inventory.world==before.inventory.world and after.inventory.settlement==before.inventory.settlement)
	check("duplicate request changes no balance, completed row, revision or primary",
		adapter.submit(exact).status=="replayed" and snapshot(adapter,store)==after)
	check("no model or optional reveal was created by writer",root.get_child_count()==0)
	done("writer",{"funded_primary":before.primary,"completed_primary":after.primary,"writer_pid":OS.get_process_id(),
		"asset_loaded":false,"optional_reveal_played":false,"stored_after":after.inventory.stored,"carried_after":after.inventory.carried})

func load_completed_mesh(container: Node3D, receipt: Dictionary) -> Node3D:
	if not Contract.valid_receipt(receipt) or FileAccess.get_sha256(ASSET)!=receipt.mesh_sha256:
		return null
	var live_model := container.get_node_or_null("CompletedT11Shelter") as Node3D
	if live_model:
		return live_model
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	if gltf.append_from_file(ProjectSettings.globalize_path(ASSET),state)!=OK:
		return null
	var model := gltf.generate_scene(state) as Node3D
	if not model:
		return null
	var min_y := INF
	var max_y := -INF
	var mesh_count := 0
	for node in model.find_children("*","MeshInstance3D",true,false):
		var mesh := node as MeshInstance3D
		if not is_instance_valid(mesh.mesh):
			continue
		mesh_count += 1
		var transform_to_model := Transform3D.IDENTITY
		var at := mesh as Node3D
		while at!=model:
			transform_to_model = at.transform * transform_to_model
			at=at.get_parent()
		var aabb: AABB = transform_to_model * mesh.get_aabb()
		min_y=minf(min_y,aabb.position.y)
		max_y=maxf(max_y,aabb.end.y)
	if mesh_count!=1 or max_y-min_y<0.1:
		model.free()
		return null
	model.name = "CompletedT11Shelter"
	var size_ratio := 2.8/(max_y-min_y)
	model.scale*=size_ratio
	model.position = Contract.SITE - Vector3(0,min_y*size_ratio,0)
	container.add_child(model)
	return model

func cold(adapter: Adapter,store: Store) -> void:
	var before := snapshot(adapter,store)
	var exact := Contract.expected_receipt()
	if not check("cold native journal restores full debit and durable completed state",
		adapter.live.qa_single_completed==exact and adapter.live.stored.wood==0 and adapter.live.stored.stone==0
		and adapter.live.carried.wood==1):
		done("cold")
		return
	var unknown := adapter.live.snapshot()
	unknown[Contract.FIELD].schema=2
	check("unknown experimental schema fails closed on restore",
		not adapter.live.restore(unknown) and snapshot(adapter,store)==before)
	unknown=adapter.live.snapshot()
	unknown[Contract.FIELD].contract="foreign-contract"
	check("unknown experimental contract fails closed on restore",
		not adapter.live.restore(unknown) and snapshot(adapter,store)==before)
	unknown=adapter.live.snapshot()
	unknown.erase(Contract.FIELD)
	check("native conservation rejects deducted stock without explicit purpose receipt",
		not adapter.live.restore(unknown) and snapshot(adapter,store)==before)
	unknown=adapter.live.snapshot()
	unknown.stored.wood+=1
	check("forged store balance cannot coexist with the completed receipt",
		not adapter.live.restore(unknown) and snapshot(adapter,store)==before)
	var site := Node3D.new()
	root.add_child(site)
	check("unrecognized receipt cannot hydrate the mesh",load_completed_mesh(site,{"status":"completed"})==null and site.get_child_count()==0)
	var model := load_completed_mesh(site,adapter.live.qa_single_completed)
	check("exact authored asset hydrates directly from durable completed state, no reveal required",
		is_instance_valid(model) and model.visible and site.get_child_count()==1
		and model.find_children("*","MeshInstance3D",true,false).size()==1)
	check("repeated static hydration and retried request cannot duplicate model or debit",
		is_instance_valid(model) and load_completed_mesh(site,adapter.live.qa_single_completed)==model
		and site.get_child_count()==1 and adapter.submit(exact).status=="replayed" and snapshot(adapter,store)==before)
	site.free()
	done("cold",{"completed_primary":FileAccess.get_sha256(primary),"cold_pid":OS.get_process_id(),
		"asset_sha256":Contract.ASSET_SHA,"mesh_loaded":true,"optional_reveal_played":false})
