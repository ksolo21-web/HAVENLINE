extends SceneTree
const Registry = preload("res://levels/level_registry.gd")
var good := 0
var bad := 0
func verify(ok: bool, label: String):
	if ok:
		good += 1
	else:
		bad += 1
		print("FAIL ",label)
func _initialize():
	var offers := Registry.campaign_offers()
	var prerequisites := Registry.campaign_prerequisites()
	var count := 0
	var later := {"orbit_upgrade_5":4,"orbit_upgrade_7":8,"quarry_drill":2,"watchtower":2,"meal_conveyor":7,"supply_conveyors":9}
	var checked_keys := {}
	for level in range(1, 11):
		var definition := Registry.by_ordinal(level)
		verify(definition != null and definition.ordinal() == level, "load level %d" % level)
		if definition == null: continue
		for id: String in definition.offers():
			count += 1
			var key := definition.purchase_key(id)
			verify(offers.get(key) == definition.offers()[id], "exact bill: " + key)
			var expected_level: int = later.get(id, 27 if id in Registry.VEHICLE_BILLS else level)
			var source_def := Registry.by_ordinal(expected_level) if id in later else definition
			verify(Registry.offer_definition(key) == source_def.offer_definition(id), "exact source row: " + key)
			checked_keys[key] = true
			verify(prerequisites.get(key) == definition.prerequisites()[id].map(definition.purchase_key), "exact required keys: " + key)
			verify(Registry.offer_available(key, expected_level) and not Registry.offer_available(key, expected_level - 1), "exact unlock: " + key)
	verify(checked_keys.size() == offers.size() and count - checked_keys.size() == later.size(), "only six explicitly known L1 catalogue entries are overridden")
	var recruit := Registry.SECOND_SURVIVOR_KEY
	verify(Registry.purchase_keys("survivor_recruit") == [recruit] and not offers.has("survivor_recruit"), "single playable, scoped recruit")
	verify(not Registry.offer_available(recruit, 5) and Registry.offer_available(recruit, 6), "recruit transition")
	verify(Registry.by_ordinal(11) == null, "next level is not loaded by this registry")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/layout_pending.json"))
	var layout_hits := 0
	for id: String in raw.placements:
		var keys := Registry.purchase_keys(id)
		verify(keys.size() == 1 and offers.has(keys[0]), "each pending placement resolves: " + id)
		layout_hits += keys.size()
	verify(layout_hits == raw.placements.size(), "no pending position dropped")
	print("Passed ",good," checks, failed ",bad,"; authored offers ",count,", pending placements ",layout_hits)
	quit(1 if bad else 0)
