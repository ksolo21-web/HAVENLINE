extends SceneTree
const Profile = preload("res://opening_save.gd")
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
const Store = preload("res://field_save.gd")
const Experimental = preload("res://qa_t11_recovery/experimental_save.gd")
const Authority = preload("res://scripts/simulation.gd")
const Framework = preload("res://scripts/world_transform.gd")
const FIXTURE := "dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e"
const BASE := "49a58f76e8907424de1682a355c25de02cb7e721"
const RECIPE := "framework_anchor_seed_to_foundation"
const TARGET := "t11-recovery-qa-target"
const TRANSACTION := "t11-recovery-qa-transaction"
const WOOD_TOKEN := "t11-native-journal-probe-unit"
const MARKER := "qa-postcommit-ready.json"
const INPUTS := {
	"res://scripts/context_director.gd":"0d3b6ca230333daee68a6baaeee4f8bbdf56b0018749efffdbd586e51cff7c67",
	"res://scripts/crew_work.gd":"f3323b4e7bbd042ae321ba6fd250a5e2755eed729275724e7b9af0582bd05ddb",
	"res://scripts/simulation.gd":"6b54ab7fbe7ec903d9848c4634704e1084e0bfbeb11193f865984576b516cc7e",
	"res://scripts/world_transform.gd":"398e7c0d077eb3173f90f2b78f7028dc7da97f39e483ae0a1310bdf06bd32d1c",
	"res://data/reference-contract.json":"c812c44f0ec7af7f4ba710d322690422842bdc6a1d7bc36d0f00e039ad068486",
	"res://data/world_transform_recipes.json":"8df501e4f9bc58719b04494288baf5824c2791255e87f9d022b177a281aa1029",
}
var checks := {}
var presented := {}
var reveal_count := 0

func _initialize() -> void:
	call_deferred("run")

func check(label: String, ok: bool) -> bool:
	checks[label] = ok
	return ok

func results(stage: String, extras := {}) -> void:
	var result := {"checks":checks,"candidate":BASE,"stage":stage,"check_count":checks.size(),
		"passed":not checks.values().has(false),"presentation_count":reveal_count,"qa_only":true}
	result.merge(extras,true)
	print("T11_NATIVE_RECOVERY " + JSON.stringify(result))

func done(stage: String, extras := {}) -> void:
	results(stage,extras)
	quit(1 if checks.values().has(false) else 0)

func configured_inventory() -> Inventory:
	var book := Inventory.new()
	check("native offer book configured unchanged", book.configure(Progress.offers()))
	return book

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard := Profile.new()
	if not check("only marker-verified disposable profile",guard.configure(args)):
		done("guard")
		return
	for key: String in INPUTS:
		if not check("exact historical input " + key,FileAccess.get_sha256(key) == INPUTS[key]):
			done("guard")
			return
	var book := configured_inventory()
	var saver := Experimental.new()
	if not check("isolated journal configured, native production path disabled",saver.configure(args) and not saver.native_profile):
		done("guard")
		return
	var path := guard._dir.path_join(Store.PRIMARY)
	var marker_path := guard._dir.path_join(MARKER)
	if not check("experimental reader restores native journal",saver.load_into(book) == OK):
		done("loading")
		return
	if args.has("--t11-native-writer"):
		write_once(book,saver,path,marker_path)
	elif args.has("--t11-native-reopen"):
		recover(book,saver,path,marker_path,args)
	elif args.has("--t11-native-audit"):
		audit_reopen(book,saver,path,args)
	else:
		check("explicit phase is required",false)
		done("unknown")

func write_once(book: Inventory,saver: Experimental,path: String,marker_path: String) -> void:
	var source_hash := FileAccess.get_sha256(path)
	if not check("exact synthetic paid input, no preexisting experimental receipt",source_hash == FIXTURE and saver.recovered.is_empty()):
		done("writer")
		return
	var native_before := book.snapshot()
	var native_after_deposit := int(native_before.stored.wood) + 1
	check("native book moves one legitimate new test unit from carried to stored",
		book.collect(WOOD_TOKEN,"wood") and book.deposit("wood",1)
		and book.stored.wood == native_after_deposit and book.carried == native_before.carried
		and book.paid == native_before.paid and book.build_order == native_before.build_order)
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_transform_recipes.json"))
	var framework := Framework.new()
	if not check("historical prebuild-only catalogue and target",catalog is Dictionary and catalog.get("prebuild_fixtures") == true
		and framework.configure(catalog) and framework.register_target(TARGET,"seed")):
		done("writer")
		return
	var authority := Authority.new()
	var costs: Dictionary = framework.recipes[RECIPE].normalized_costs
	for key: String in costs:
		authority.stored[key] = costs[key]
		authority.inventory[key] = costs[key]
	var historical_before := authority.snapshot()
	var intent := framework.commit_transform(TRANSACTION,RECIPE,TARGET,authority.stored)
	var receipt := authority.commit_world_transform_debit(intent)
	var expected := authority.snapshot()
	if not check("separate in-memory historical stored debit and one canonical receipt",
		receipt.get("passed") == true and receipt.get("simulation_replayed") == false
		and authority.world_transform_debit_receipts.size() == 1 and authority.inventory == historical_before.inventory
		and authority.stored.wood == 0 and authority.stored.stone == 0 and framework.prepared.size() == 1 and framework.receipts.is_empty()):
		done("writer")
		return
	saver.provisional = {"experiment":Experimental.EXPERIMENT,"native_stored":book.stored.duplicate(),
		"native_carried":book.carried.duplicate(),"acknowledged":false,"framework":framework.export_component_state(),
		"authority":expected,"intent":intent,"historical_costs":costs}
	var revision_before := saver.revision
	var dir := DirAccess.open(saver.directory)
	if not check("competing lock acquired exactly as native QA",dir.make_dir(Store.LOCK)==OK):
		done("writer")
		return
	var owner := "owner-" + str(OS.get_process_id())
	var owned := FileAccess.open(saver.directory.path_join(Store.LOCK).path_join(owner),FileAccess.WRITE)
	if not check("live-owner marker written",owned != null):
		done("writer")
		return
	owned.close()
	var failed := saver.commit(book)
	check("competing lock rejects commit before encode",failed == ERR_BUSY and saver.encoded_count == 0)
	check("rejection leaves exact primary/revision unchanged with no presentation",FileAccess.get_sha256(path)==source_hash
		and saver.revision == revision_before and not FileAccess.file_exists(marker_path) and presented.is_empty())
	check("competing lock released",dir.remove(Store.LOCK.path_join(owner))==OK and dir.remove(Store.LOCK)==OK)
	var retried_return := saver.commit(book)
	var committed_hash := FileAccess.get_sha256(path)
	if not check("exact pending retry returns OK after verified replacement and lock cleanup",retried_return==OK and saver.encoded_count==1
		and committed_hash != source_hash and saver.revision != revision_before and not dir.dir_exists(Store.LOCK)):
		done("writer")
		return
	check("post-commit writer has not accepted framework receipt or presented",
		framework.receipts.is_empty() and framework.prepared.size()==1 and reveal_count==0 and presented.is_empty())
	results("writer-after-return",{"primary_sha256":committed_hash,"revision":saver.revision,"native_prior_stored_wood":native_before.stored.wood,
		"native_post_stored_wood":native_after_deposit,"historical_spent":costs,"lock_rejection":failed})
	if checks.values().has(false):
		quit(1)
		return
	# This marker is orchestration evidence only, never used as authority.
	var marker := FileAccess.open(marker_path + ".stage",FileAccess.WRITE)
	if not marker:
		push_error("Could not stage supervisor marker.")
		quit(3)
		return
	marker.store_string(JSON.stringify({"pid":OS.get_process_id(),"primary_sha256":committed_hash,"revision":saver.revision,"stage":"after-commit-return-before-presentation"}))
	marker.close()
	if DirAccess.rename_absolute(marker_path + ".stage",marker_path)!=OK:
		push_error("Could not publish supervisor marker.")
		quit(3)
		return
	# Parent deliberately kills the process here, not inside commit().
	OS.delay_msec(30000)
	quit(4)

func apply_presentation_once(accepted: Dictionary, framework: Framework) -> bool:
	if not presented.is_empty() or not accepted.get("accepted_by_world_transform",false) or accepted.get("applied") != true or accepted.get("replayed") != false:
		return false
	if accepted != framework.receipts.get(TRANSACTION,{}) or accepted.get("target_id") != TARGET or accepted.get("recipe_id") != RECIPE:
		return false
	presented = {"transaction":TRANSACTION,"revision":accepted.target_revision,"status":"qa-first-recovery-reveal"}
	reveal_count += 1
	return true

func stock_equal(actual:Dictionary, encoded:Dictionary) -> bool:
	return actual.size()==encoded.size() and actual.keys().all(func(key): return encoded.has(key) and int(encoded[key])==int(actual[key]))

func recover(book: Inventory,saver: Experimental,path: String,marker_path: String,args: PackedStringArray) -> void:
	var hash_before := FileAccess.get_sha256(path)
	var marker: Variant = JSON.parse_string(FileAccess.get_file_as_string(marker_path))
	check("fresh Godot PID cold opens exact writer bytes",marker is Dictionary and marker.get("stage")=="after-commit-return-before-presentation"
		and marker.get("pid")!=OS.get_process_id() and marker.get("primary_sha256")==hash_before
		and marker.get("revision")==saver.revision)
	var native := Store.new()
	var stock_default := configured_inventory()
	check("unmodified native loader explicitly rejects experimental envelope and leaves primary untouched",
		native.configure(args) and native.load_into(stock_default)==ERR_FILE_CORRUPT and FileAccess.get_sha256(path)==hash_before)
	var extra := saver.recovered
	if not check("narrow adapter recovers one valid native snapshot and matching extension",not extra.is_empty()
		and extra.get("acknowledged")==false and book.collected.get(WOOD_TOKEN)=="wood"
		and stock_equal(book.stored,extra.native_stored) and stock_equal(book.carried,extra.native_carried)):
		done("reopen")
		return
	var framework := Framework.new()
	var authority := Authority.new()
	if not check("historical authority ledger and still-prepared framework restored cold",authority.restore(extra.authority)
		and framework.configure_from_file() and framework.import_component_state(extra.framework)
		and authority.world_transform_debit_receipts.size()==1 and framework.prepared.size()==1 and framework.receipts.is_empty()):
		done("reopen")
		return
	var initial := authority.snapshot()
	var retry := authority.commit_world_transform_debit(extra.intent)
	check("exact historical intent replay does not debit stored or carried again",retry.get("passed")==true
		and retry.get("simulation_replayed")==true and authority.snapshot()==initial)
	var accepted := framework.accept_authoritative_receipt(retry)
	# The experimental acknowledgment suppresses a second *cold* reveal.
	# Deliberately ack before emitting the witness; a kill inside this later
	# ack→witness window is out of scope (an at-most-once policy).
	var ack := extra.duplicate(true)
	ack.acknowledged = true
	ack.framework = framework.export_component_state()
	saver.provisional = ack
	var native_snapshot := book.snapshot()
	if not check("one experimental presentation ack commits without changing native balances or layout",
		accepted.get("applied")==true and saver.commit(book)==OK and FileAccess.get_sha256(path)!=hash_before
		and book.snapshot()==native_snapshot and saver.committed_state==native_snapshot and reveal_count==0):
		done("reopen")
		return
	var acknowledged_hash := FileAccess.get_sha256(path)
	check("cold process presents once only after retained receipt is accepted",reveal_count==0
		and apply_presentation_once(accepted,framework) and reveal_count==1 and framework.targets[TARGET].revision==1)
	var duplicate := framework.accept_authoritative_receipt(authority.commit_world_transform_debit(extra.intent))
	check("same-process duplicate neither debits nor triggers a second reveal",duplicate.get("replayed")==true
		and not apply_presentation_once(duplicate,framework) and reveal_count==1 and authority.snapshot()==initial)
	check("presentation itself never rewrites acknowledged experimental primary",FileAccess.get_sha256(path)==acknowledged_hash
		and not DirAccess.dir_exists_absolute(saver.directory.path_join(Store.LOCK)))
	done("reopen", {"pending_primary_sha256":hash_before,"primary_sha256":acknowledged_hash,"recovered_native_stored_wood":book.stored.wood,
		"historical_stored":authority.stored,"historical_carried":authority.inventory,"retry_simulation_replayed":retry.get("simulation_replayed"),"writer_pid":marker.get("pid",-1),"reopen_pid":OS.get_process_id()})

func audit_reopen(book: Inventory,saver: Experimental,path: String,args: PackedStringArray) -> void:
	var hash_before := FileAccess.get_sha256(path)
	var extra := saver.recovered
	var framework := Framework.new()
	var authority := Authority.new()
	if not check("third process opens acknowledged extension and unchanged native books",
		extra.get("acknowledged")==true and stock_equal(book.stored,extra.native_stored) and stock_equal(book.carried,extra.native_carried)
		and framework.configure_from_file() and framework.import_component_state(extra.framework)
		and authority.restore(extra.authority) and framework.receipts.size()==1
		and authority.world_transform_debit_receipts.size()==1):
		done("audit")
		return
	var before := authority.snapshot()
	var duplicate := framework.accept_authoritative_receipt(authority.commit_world_transform_debit(extra.intent))
	check("additional cold startup neither redebits nor re-reveals",
		duplicate.get("replayed")==true and not apply_presentation_once(duplicate,framework)
		and reveal_count==0 and authority.snapshot()==before)
	var native := Store.new()
	check("default reader also refuses acknowledged private extension without a write",
		native.configure(args) and native.load_into(configured_inventory())==ERR_FILE_CORRUPT
		and FileAccess.get_sha256(path)==hash_before)
	done("audit", {"primary_sha256":hash_before,"audit_pid":OS.get_process_id()})
