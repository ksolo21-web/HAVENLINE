extends SceneTree
const Schema = preload("res://levels/level_schema.gd")
const DATA := "res://levels/data/w1_l01.json"
var original: Dictionary
var checks := 0
var failures := 0

func reject(reason: String, change: Callable) -> void:
	var data := original.duplicate(true)
	change.call(data)
	var errors := Schema.validate(data)
	checks += 1
	if not "\n".join(errors).contains(reason):
		push_error("Expected '%s', got %s" % [reason,errors])
		failures += 1

func _initialize() -> void:
	original = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	reject(".id: nonempty string required", func(d): d.offers[0].erase("id"))
	reject("duplicate id", func(d): d.offers.append(d.offers[0]))
	reject("unknown resource kind", func(d): d.offers[0].bill["unregistered"] = 1)
	reject("positive integer required", func(d): d.offers[0].bill.stone = -1)
	reject("positive integer required", func(d): d.offers[0].bill.stone = 1.5)
	reject("positive integer required", func(d): d.offers[0].bill.stone = true)
	reject("unknown missing_offer", func(d): d.offers[0].prerequisites = ["missing_offer"])
	reject("prerequisites: cycle", func(d): d.offers[0].prerequisites = [d.offers[1].id])
	reject("unknown resource kind", func(d): d.offers[0].bill["rubber"] = 1)
	reject("unlock_level: expected", func(d): d.offers[0].unlock_level = 0)
	reject("unlock_level: expected", func(d): d.offers[0].unlock_level = 501)
	reject("nonempty bill required", func(d): d.offers[0].erase("bill"))
	reject("unsupported level schema", func(d): d.schema = "unrecognized")
	reject("one positive integer per demand", func(d): d.order_sizes_frozen = [])
	print("Level schema negatives: %d/%d passed." % [checks-failures,checks])
	quit(1 if failures else 0)
