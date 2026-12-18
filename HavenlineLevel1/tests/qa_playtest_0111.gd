extends SceneTree
## 0.11.1 playtest copy, label, and combat checks. Headless only.

const Dock = preload("res://field_camp_dock.gd")
const Progress = preload("res://field_progression.gd")
const Tutorial = preload("res://field_tutorial.gd")
const Sight = preload("res://field_resource_sightline.gd")
const Env = preload("res://field_environment.gd")
const Floor = preload("res://field_offer_floor.gd")
const Catalog = preload("res://field_camp_catalog.gd")
const Loop = preload("res://field_settlement_loop.gd")

var checks := {}


func _initialize() -> void:
	run.call_deferred()


func check(key: String, passed: bool) -> void:
	checks[key] = passed
	if not passed:
		push_error(key)


func run() -> void:
	_copy_and_costs()
	_labels_and_combat()
	var failed := 0
	for passed in checks.values():
		if not passed:
			failed += 1
	print("PLAYTEST_0111 ", JSON.stringify({"passed": checks.size() - failed, "failed": failed, "checks": checks}))
	quit(0 if failed == 0 else 1)


func _copy_and_costs() -> void:
	check("one plank is singular", Dock.counted_goods(1, "plank", "planks") == "1 plank")
	check("many planks stay plural", Dock.counted_goods(2, "plank", "planks") == "2 planks")
	check("one block is singular", Dock.counted_goods(1, "block", "blocks") == "1 block")
	var expand := Progress.price_text({"wood": 6, "stone": 12})
	var storehouse := Progress.price_text({"wood": 10})
	check("expand camp publishes 60 wood and 120 stone", expand == "60 wood · 120 stone")
	check("storehouse publishes 100 wood", storehouse == "100 wood")
	var house: Dictionary = {}
	for row: Dictionary in Catalog.plan(1).slots:
		if row.offer == "storage_wood":
			house = row
	var house_center := Catalog.point(house.xz)
	var house_size := Catalog.point(house.size)
	var house_rect := Rect2(house_center - house_size * 0.5, house_size)
	var pad := Catalog.point(Catalog.data.orbit_upgrade_xz)
	var scale := 0.86
	var shift := Floor.axe_title_shift() * scale
	var half := Floor.AXE_TITLE_WIDTH * scale * 0.5
	var title_left := pad.x + shift - half
	var title_right := pad.x + shift + half
	var deck_right := pad.x + Floor.INSET_WIDTH * scale * 0.5
	check("Equip extra axes starts clear of the storehouse", title_left >= house_rect.end.x - 0.05
		or pad.y - Floor.INSET_WIDTH * scale * 0.5 >= house_rect.end.y)
	check("Equip extra axes stays on its deck", title_right <= deck_right + 0.02)
	check("later axe rungs share that title shift", Progress.ADDITIONAL_AXES.size() == 3 and shift > 0.2)
	check("pad prices keep the ticket vocabulary", Progress.price_text({"planks": 1}) == "1 planks")
	check("no Fund wording remains in tutorial prompts", not _joined(Tutorial.PROMPTS).contains("Fund ") and not _joined(Tutorial.HEADINGS).contains("Fund "))
	check("level complete names the wolves", Loop.level_exit_hint(1, true, false) == "Level 1 complete. Defeat the wolves, then continue.")
	check("a quiet completion still offers the next level", Loop.level_exit_hint(1, false, true) == "Level 1 complete · Continue to Level 2.")


func _joined(rows: Dictionary) -> String:
	var text := ""
	for value in rows.values():
		text += str(value) + "\n"
	return text


func _labels_and_combat() -> void:
	var camp := Rect2(-8, -6, 16, 14)
	var spot := Env.locked_label_spot(Vector2(9.5, 8.0), camp)
	var inner := camp.grow(-1.15)
	check("locked label is pulled inside the camp", inner.has_point(spot))
	check("wolf aperture keeps at least 75 percent of the body", Sight.wolf_body_clear_fraction(Sight.WOLF_RIM) >= 0.75)
