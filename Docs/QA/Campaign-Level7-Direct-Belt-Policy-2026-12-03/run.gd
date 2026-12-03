extends SceneTree
const L = preload("res://field_logistics.gd")
const P = L.P
var passed := 0
var failed := 0
func expect(ok: bool, description: String) -> void:
	print(("PASS " if ok else "FAIL ")+description)
	if ok: passed+=1
	else: failed+=1
func _initialize() -> void:
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://fixture.json"))
	var book: Dictionary = state.settlement
	var offers: Array = state.build_order.duplicate()
	expect(L.valid(book, offers),"unedited L7 start passes logistics validation")
	expect(not L.allowed("meal",offers,true),"campaign marker alone does not unlock direct belt")
	offers.append(P.FOOD_LINE)
	expect(L.allowed("meal",offers,true),"campaign allows direct belt with no supply line")
	expect(not L.allowed("meal",offers,false),"legacy food-only stay serial")
	expect(L.allowed("stored_meal",offers,true) and L.allowed("stored_meal",offers,false),"stored-meal lane remains available")
	expect(not L.allowed("wood",offers,true),"campaign food belt does not unlock wood supply")
	expect(L.allowed("meal",offers+[P.SUPPLY_LINE],false),"legacy direct belt still works with both purchases")
	var flight := book.duplicate(true)
	flight.cooked += 1
	flight.line_load.meal = 1
	flight.line_progress.meal = 0.42
	expect(L.valid(flight,offers),"campaign accepts one accounted direct meal in flight")
	var legacy := flight.duplicate(true)
	legacy.erase("campaign")
	expect(not L.valid(legacy,offers),"legacy food-only refuses a direct lane load")
	expect(L.valid(legacy,offers+[P.SUPPLY_LINE]),"legacy with both purchases accepts the same direct load")
	var conflict := flight.duplicate(true)
	conflict.cooked += 1
	conflict.line_load.stored_meal=1
	expect(not L.valid(conflict,offers),"simultaneous direct and shelf meals cannot occupy the merge")
	legacy.erase("product_store")
	legacy.erase("dispatch_cursor")
	for field in ["line_load","line_progress"]:
		for lane in legacy[field].keys():
			if lane not in ["wood","stone","meat","meal"]:legacy[field].erase(lane)
	var migrated: Dictionary = L.from_previous(legacy,offers)
	expect(migrated.line_load.meal==0 and migrated.line_load.stored_meal==1 and is_equal_approx(migrated.line_progress.stored_meal,0.42),"legacy in-flight meal migrates to shelf lane with same progress")
	expect(L.valid(migrated,offers),"migrated in-flight serial meal passes logistics validation")
	print("RESULT ",passed,"/",passed+failed)
	quit(int(failed>0))
