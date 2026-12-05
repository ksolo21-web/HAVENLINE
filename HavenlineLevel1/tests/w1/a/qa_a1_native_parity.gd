extends SceneTree
## Samples the real L1–10 native registry before and after a disabled A1 attachment.
const Native = preload("res://levels/level_registry.gd")
const A1 = preload("res://w1/seams/registry.gd")

func _initialize() -> void:
	var before := snapshot()
	var registration := A1.load_default()
	var after := snapshot()
	var valid := before.size() == 10 and before == after and registration == {
		"ok": true, "active_system_ids": ["world1.baseline"], "runtime_hooks": [],
	}
	valid = valid and Native.by_ordinal(0) == null and Native.by_ordinal(11) == null and Native.by_ordinal(50) == null
	print("A1 NATIVE PARITY ", before.size(), " levels; SHA256 ", JSON.stringify(after).sha256_text(), "; ", "PASS" if valid else "FAIL")
	quit(0 if valid else 1)

func snapshot() -> Array:
	var out: Array = []
	for ordinal: int in range(1, 11):
		var level := Native.by_ordinal(ordinal)
		if level == null or level.ordinal() != ordinal:
			return []
		out.push_back([level.ordinal(), level.offers(), level.prerequisites(), level.titles(),
			level.pad_anchors(), level.start_state(), level.end_state(), level.exit_conditions(),
			level.order_sizes_frozen(), level.customer_demands(), level.raid(), level.minutes(),
			(level.demand_arrival_s() if ordinal > 1 else null), Native.ledger_offers(level)])
	return out
