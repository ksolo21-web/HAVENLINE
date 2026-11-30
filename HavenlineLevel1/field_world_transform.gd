extends RefCounted

const Framework = preload("res://world_transform.gd")
const Progress = preload("res://field_progression.gd")
const CAMP: = "world_one_camp"
const OFFERS: = [Progress.HEARTH, Progress.FIRST, Progress.SECOND]
const STATES: = ["snowfield", "hearth", "camp", "east_camp"]

var _framework: = Framework.new()
var _presentation_pending: = {}

func configure(costs: Dictionary, delivered: Dictionary, build_order: Array) -> bool:
	var recipes: Array[Dictionary] = []
	for index in OFFERS.size():
		var id: String = OFFERS[index]
		var rows: Array[Dictionary] = []
		for kind: String in costs[id]:
			rows.append({"resource_id": kind, "quantity": costs[id][kind]})
		recipes.append({
			"recipe_id": id, "source_state": STATES[index], "target_state": STATES[index + 1], 
			"costs": rows, "prerequisites": Progress.PREREQUISITES[id], 
			"progression_tags": [id], "presentation_key": id, "reversible": false, 
		})
	if not _framework.configure({"recipes": recipes}) or not _framework.register_target(CAMP, STATES[0]):
		return false


	var earlier: Array = []
	for id: String in build_order:
		if id in OFFERS:
			var intent: = prepare(id, delivered[id], earlier)
			if intent.is_empty() or not accept_delivery(intent, delivered[id]):
				return false
		earlier.append(id)
	_presentation_pending.clear()
	return true

func preview(id: String, delivered: Dictionary, build_order: Array) -> Dictionary:
	return _framework.preview_transform(id, CAMP, delivered, build_order)

func prepare(id: String, delivered: Dictionary, build_order: Array) -> Dictionary:
	var intent: = _framework.commit_transform("world_one/" + id, id, CAMP, delivered, build_order)
	return intent if intent.get("submit_debit_transaction", false) and not intent.get("replayed", false) else {}

func accept_delivery(intent: Dictionary, delivered: Dictionary) -> bool:


	if not Framework.valid_inventory(delivered) or Framework.normalized_inventory(delivered) != Framework.normalized_inventory(intent.debits):
		return false
	var receipt: = intent.duplicate(true)
	receipt["authority_source"] = "simulation"
	receipt["authority_applied"] = true
	receipt["simulation_replayed"] = false
	if not _framework.accept_authoritative_receipt(receipt).get("applied", false):
		return false
	_presentation_pending[intent.recipe_id] = true
	return true

func discard_prepared(intent: Dictionary) -> void :
	_framework.prepared.erase(intent.transaction_id)

func take_presentation(id: String) -> bool:
	return _presentation_pending.erase(id)

func perimeter_stage() -> int:
	return int(_framework.targets[CAMP].revision)

func component_state() -> Dictionary:
	return _framework.export_component_state()
