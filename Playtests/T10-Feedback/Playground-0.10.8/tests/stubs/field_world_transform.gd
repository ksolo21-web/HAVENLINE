extends RefCounted
## TEST-ONLY STUB. The real field_world_transform.gd exists only as compiled
## .gdc inside the 0.10.x APK (no source on any branch). This stub lets the
## box run inventory/save unit tests; it is never packaged.
const OFFERS := ["expansion_1", "expansion_2"]
func configure(_costs: Dictionary, _paid: Dictionary, _order: Array) -> bool: return true
func prepare(id: String, _delivered: Dictionary, _order: Array) -> Dictionary: return {"id": id}
func accept_delivery(_intent: Dictionary, _paid: Dictionary) -> bool: return true
func discard_prepared(_intent: Dictionary) -> void: pass
func take_presentation(_id: String) -> bool: return true
func perimeter_stage() -> int: return 0
func preview(_id: String, _paid: Dictionary, _order: Array) -> Dictionary: return {}
