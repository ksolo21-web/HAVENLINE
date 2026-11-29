extends "res://tests/qa_t11_paid_compact_visual.gd"
## Current authored shelter fixture driven by isolated historical authority.
## Frozen historical stocks/recipe are never bound to native Level1 payment.
const Framework = preload("res://scripts/world_transform.gd")
const Authority = preload("res://scripts/simulation.gd")
const RECIPE := "framework_anchor_seed_to_foundation"
const TARGET := "isolated-t11-camp-foundation"
const FIXTURE_SHA := "dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e"
const BASELINE := "ee5fe880c98ff830e9152e191f4b8c70c34e4014"
const AUTHORITY_INPUTS := {
	"res://scripts/context_director.gd": "0d3b6ca230333daee68a6baaeee4f8bbdf56b0018749efffdbd586e51cff7c67",
	"res://scripts/crew_work.gd": "f3323b4e7bbd042ae321ba6fd250a5e2755eed729275724e7b9af0582bd05ddb",
	"res://scripts/simulation.gd": "6b54ab7fbe7ec903d9848c4634704e1084e0bfbeb11193f865984576b516cc7e",
	"res://scripts/world_transform.gd": "398e7c0d077eb3173f90f2b78f7028dc7da97f39e483ae0a1310bdf06bd32d1c",
	"res://data/reference-contract.json": "c812c44f0ec7af7f4ba710d322690422842bdc6a1d7bc36d0f00e039ad068486",
	"res://data/world_transform_recipes.json": "8df501e4f9bc58719b04494288baf5824c2791255e87f9d022b177a281aa1029",
}

func run() -> void:
	var profile := Profile.new()
	if not cold_paid or not profile.configure(OS.get_cmdline_user_args()) or (
		FileAccess.get_sha256(profile._dir.path_join(FIELD_SAVE.PRIMARY)) != FIXTURE_SHA
	):
		push_error("Requires the exact marked disposable paid fixture.")
		quit(2)
		return
	for path: String in AUTHORITY_INPUTS:
		if FileAccess.get_sha256(path) != AUTHORITY_INPUTS[path]:
			push_error("Unknown historical input: " + path)
			quit(2)
			return
	await super()

func reveal_from_receipt(generation: int, receipt: Dictionary, framework: Framework, authority: Authority) -> bool:
	if phase != Phase.COMMITTING or generation != token or reveal_count != 0:
		return false
	if not receipt.get("passed", false) or not receipt.get("applied", false) or receipt.get("replayed", false):
		return false
	if receipt.get("authority_source") != "simulation" or receipt.get("authority_applied") != true or receipt.get("accepted_by_world_transform") != true:
		return false
	var active_id := "qa-t11-canonical-" + str(generation)
	var transformed: Dictionary = framework.export_component_state()
	var accepted: Dictionary = transformed.receipts.get(active_id, {})
	var ledger: Dictionary = authority.world_transform_debit_receipts.get(TARGET, {})
	if receipt != accepted or ledger.is_empty() or receipt.get("transaction_id") != active_id or (
		receipt.get("target_id") != TARGET or receipt.get("recipe_id") != RECIPE
		or receipt.get("presentation_key") != "framework_foundation"
		or transformed.targets[TARGET].state != "foundation" or transformed.targets[TARGET].revision != 1
	):
		return false
	for key: String in Authority.TRANSFORM_FIELDS:
		if receipt.get(key) != ledger.get(key):
			return false
	witness = {"tier": STARTER, "sha256": ASSET_SHA, "generation": generation}
	reveal_count += 1
	restore_presentation()
	return true

func settle(receipt_token: int, accepted: bool) -> bool:
	# Stale IDs and negative callbacks can never reach the authority exercise.
	if phase != Phase.COMMITTING or receipt_token != token:
		return false
	if not accepted:
		restore_presentation()
		return false
	# This is a test-driver request to exercise the historical authority, not a
	# trusted success boolean. No reveal path consumes that boolean directly.
	var framework := Framework.new()
	verify("pinned historical catalog configures", framework.configure_from_file())
	verify("isolated unbuilt historical target registers", framework.register_target(TARGET, "seed"))
	var authority := Authority.new()
	var costs: Dictionary = framework.recipes[RECIPE].normalized_costs
	for kind: String in costs:
		authority.stored[kind] = costs[kind]
		authority.inventory[kind] = costs[kind]
	var active_id := "qa-t11-canonical-" + str(receipt_token)
	var intent := framework.commit_transform(active_id, RECIPE, TARGET, authority.stored)
	verify("historical framework produces canonical intent before reveal", intent.passed and intent.submit_debit_transaction and witness.is_empty())
	var poor := Authority.new()
	poor.inventory = authority.inventory.duplicate()
	var poor_before := poor.snapshot()
	var refused := poor.commit_world_transform_debit(intent)
	verify("authoritative stored-only debit refuses sufficient carried stock", not refused.passed and poor.snapshot() == poor_before)

	var forged := intent.duplicate(true)
	forged.debits.wood += 1
	var snap_before := authority.snapshot()
	var refused_forged := authority.commit_world_transform_debit(forged)
	verify("changed debit under canonical key rejects without stock or journal change", not refused_forged.passed and authority.snapshot() == snap_before)
	var no_accept_flags := intent.duplicate(true)
	no_accept_flags.merge({"passed":true,"authority_source":"simulation","authority_applied":true,"accepted_by_world_transform":true,"applied":true},true)
	verify("fabricated success flags without retained authority and framework rows cannot reveal", not reveal_from_receipt(receipt_token,no_accept_flags,framework,authority) and phase == Phase.COMMITTING and witness.is_empty())

	var issued := authority.commit_world_transform_debit(intent)
	var stock_spent := authority.stored
	var store_exact := true
	for kind: String in Authority.KINDS:
		if stock_spent[kind] != snap_before.stored[kind] - costs.get(kind,0):
			store_exact = false
	verify("canonical authority subtracts exact historical stored costs once and never touches carried", issued.passed and issued.authority_applied and not issued.simulation_replayed and store_exact and authority.inventory == snap_before.inventory)
	verify("raw authority receipt before framework acceptance cannot reveal", not reveal_from_receipt(receipt_token,issued,framework,authority) and phase == Phase.COMMITTING and reveal_count == 0)

	# Simulate the interruption window in memory, not disk durability or a
	# native save migration. Round-trip both snapshots through JSON and restore.
	var framework_snapshot: Dictionary = JSON.parse_string(JSON.stringify(framework.export_component_state()))
	var authority_snapshot: Dictionary = JSON.parse_string(JSON.stringify(authority.snapshot()))
	var recovered := Framework.new()
	var restored := Authority.new()
	verify("restore historical authority plus its one retained debit receipt", restored.restore(authority_snapshot) and restored.world_transform_debit_receipts.size() == 1)
	verify("framework restores prepared but unaccepted intent", recovered.configure_from_file() and recovered.import_component_state(framework_snapshot) and recovered.prepared.size() == 1 and recovered.receipts.is_empty())
	var stable_restored := restored.snapshot()
	var replay := restored.commit_world_transform_debit(intent)
	verify("authority retries canonical intent after restore without second debit", replay.passed and replay.simulation_replayed and restored.snapshot() == stable_restored)
	var accepted_receipt := recovered.accept_authoritative_receipt(replay)
	verify("framework accepts replayed authority receipt exactly once", accepted_receipt.passed and accepted_receipt.applied and accepted_receipt.accepted_by_world_transform and not accepted_receipt.replayed)
	verify("accepted receipt cannot reveal wrong local generation", not reveal_from_receipt(receipt_token - 1, accepted_receipt, recovered, restored))
	var wrong_target := accepted_receipt.duplicate(true)
	wrong_target.target_id = "wrong-target"
	verify("changed accepted receipt cannot reveal current asset", not reveal_from_receipt(receipt_token, wrong_target, recovered, restored))
	var revealed := reveal_from_receipt(receipt_token, accepted_receipt, recovered, restored)
	var duplicate_receipt := recovered.accept_authoritative_receipt(replay)
	verify("duplicate accepted receipt neither reveals nor debits again", revealed and duplicate_receipt.passed and duplicate_receipt.replayed and not duplicate_receipt.applied and not reveal_from_receipt(receipt_token,duplicate_receipt,recovered,restored) and reveal_count == 1 and restored.snapshot() == stable_restored)
	print("T11_CANONICAL_RECEIPT " + JSON.stringify({"baseline":BASELINE,"prior_stored":snap_before.stored,"final_stored":restored.stored,"carried":restored.inventory,"authority_replay":replay.simulation_replayed,"target":recovered.targets[TARGET],"local_reveal_count":reveal_count,"scope":"T11 QA authored asset and historical canonical in-memory authority; no native debit, persistence, current recipe or runtime binding"}))
	return revealed
