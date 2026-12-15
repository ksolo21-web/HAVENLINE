extends SceneTree
## Warden PR #191 follow-up: the live "Equip extra axes" title, as a 2D XZ
## footprint taken from the Label3D's own global transform, stays clear of the
## storehouse footprint and stays on its deck. The axe deck is turned 90
## degrees, so the deck rect is built from the deck meshes' global transforms,
## not from their unrotated size. Boots the paid L1 camp (camp_hud_paid).

const Session := preload("res://tests/lifecycle_test_profile.gd")
const Save := preload("res://field_save.gd")
const TEST := "res://tests/qa_equip_axes_title_bounds.gd"
const FIXTURE := "res://tests/fixtures/camp_hud_paid.json"
const AXES := "orbit_upgrade"
const STOREHOUSE := "storage_wood"

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

## XZ footprint of a mesh or Label3D from its local AABB and global transform.
func xz_rect(node: Node3D) -> Rect2:
	var box: AABB = node.get_aabb()
	var out := Rect2()
	for i in 8:
		var p: Vector3 = node.global_transform * box.get_endpoint(i)
		var q := Vector2(p.x, p.z)
		out = Rect2(q, Vector2.ZERO) if i == 0 else out.expand(q)
	return out

func overlaps(a: Rect2, b: Rect2) -> bool:
	return a.intersection(b).has_area()

## Positive when \`inner\` is inside \`outer\`: the smallest margin to an edge.
func containment_margin(inner: Rect2, outer: Rect2) -> float:
	return minf(minf(inner.position.x - outer.position.x, inner.position.y - outer.position.y),
		minf(outer.end.x - inner.end.x, outer.end.y - inner.end.y))

func gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(b.position.x - a.end.x, a.position.x - b.end.x)
	var dz := maxf(b.position.y - a.end.y, a.position.y - b.end.y)
	return maxf(dx, dz) if not overlaps(a, b) else -1.0

func install_fixture() -> bool:
	var store := Save.new()
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var state: Variant = raw.payload if raw is Dictionary and raw.has("payload") and raw.payload is String else raw
	if state is String: state = JSON.parse_string(state)
	var book := Save.Inventory.new()
	return state is Dictionary and store.configure(OS.get_cmdline_user_args()) \
		and book.configure(Save.Progress.Levels.campaign_offers()) and book.restore(state) and store.commit(book) == OK

func run() -> void:
	check(install_fixture(), "paid L1 camp fixture installs")
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	for i in 10: await process_frame
	var pad: Node3D = world.offer_floors.get(AXES)
	check(pad != null and world.camp_layout.owned(STOREHOUSE), "axe pad exists and the storehouse is built")
	if pad != null:
		var title: Label3D = pad.title
		check(title.text == "Equip extra axes", "title reads Equip extra axes")
		var title_rect := xz_rect(title)
		var deck := Rect2()
		for part in ["Platform", "Brackets", "Gray"]:
			var mesh := pad.get_node_or_null(part) as MeshInstance3D
			if mesh and mesh.mesh: deck = xz_rect(mesh) if not deck.has_area() else deck.merge(xz_rect(mesh))
		var house: Rect2 = world.camp_layout.placement_footprint(STOREHOUSE, world.camp_layout.center(STOREHOUSE))
		var yaw: float = pad.global_rotation.y
		print("AXES_TITLE_BOUNDS ", JSON.stringify({"level": world.inventory.settlement.level, "pad": [pad.global_position.x, pad.global_position.z],
			"deck_yaw_deg": rad_to_deg(yaw), "title": [title_rect.position.x, title_rect.position.y, title_rect.end.x, title_rect.end.y],
			"deck": [deck.position.x, deck.position.y, deck.end.x, deck.end.y], "storehouse": [house.position.x, house.position.y, house.end.x, house.end.y],
			"title_to_storehouse_gap_m": gap(title_rect, house), "title_deck_margin_m": containment_margin(title_rect, deck)}))
		check(absf(absf(wrapf(yaw, -PI, PI)) - PI * 0.5) < 0.01, "axe deck is turned 90 degrees")
		check(deck.size.y > deck.size.x, "rotated deck is longer along z than along x")
		check(title_rect.has_area() and deck.has_area() and house.has_area(), "all three footprints have area")
		check(not overlaps(title_rect, house), "Equip extra axes title is clear of the storehouse footprint")
		check(containment_margin(title_rect, deck) >= -0.01, "Equip extra axes title stays on its rotated deck")
		# Self-checks: the same predicates must catch deliberate overlaps.
		var on_house := Rect2(house.get_center() - Vector2(0.2, 0.2), Vector2(0.4, 0.4))
		check(overlaps(on_house, house), "self-check: a rect inside the storehouse is caught")
		var straddling := Rect2(Vector2(house.end.x - 0.1, house.position.y + 0.1), Vector2(0.4, 0.4))
		check(overlaps(straddling, house), "self-check: a rect straddling the storehouse edge is caught")
		var off_deck := Rect2(Vector2(deck.position.x - 0.3, title_rect.position.y), title_rect.size)
		check(containment_margin(off_deck, deck) < -0.01, "self-check: a title slid off the deck edge is caught")
		var unrotated := Rect2(deck.get_center() - Vector2(deck.size.y, deck.size.x) * 0.5, Vector2(deck.size.y, deck.size.x))
		check(not unrotated.is_equal_approx(deck), "self-check: the rotated deck differs from its unrotated size")
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("EQUIP_AXES_TITLE_BOUNDS ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(int(not failures.is_empty()))
