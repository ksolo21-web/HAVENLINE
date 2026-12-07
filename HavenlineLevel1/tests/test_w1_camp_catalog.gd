extends SceneTree

const Catalog := preload("res://field_camp_catalog.gd")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const EXPECTED_AREAS := {
	1: 113.1, 7: 219.0, 8: 432.3, 9: 645.7, 10: 857.4, 11: 887.8,
}
const EXPECTED_SPANS := {1: 8.0, 8: 14.04, 9: 16.74, 10: 18.0}
var failures: Array[String] = []

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	var guard := preload("res://opening_save.gd").new()
	if guard.configure(OS.get_cmdline_user_args()) or not Session.isolated(self, "res://tests/test_w1_camp_catalog.gd"):
		run.call_deferred()

func expect(value: bool, message: String) -> void:
	if not value: failures.append(message)

func area(fence: PackedVector2Array) -> float:
	var sum := 0.0
	for i in fence.size():
		sum += fence[i].cross(fence[(i + 1) % fence.size()])
	return absf(sum) * 0.5

func run() -> void:
	var summary := {}
	var prior_area := 0.0
	for level in range(1, 51):
		var plan := Catalog.plan(level)
		var fence := Catalog.polygon(plan.fence)
		var extent := area(fence)
		var caps := Catalog.caps(level)
		expect(not Geometry2D.triangulate_polygon(fence).is_empty(), "L%d fence must triangulate" % level)
		expect(extent >= prior_area - 0.001, "L%d fence must keep the prior extent" % level)
		prior_area = extent
		if EXPECTED_AREAS.has(level):
			expect(absf(extent - EXPECTED_AREAS[level]) <= 0.5, "L%d authored palisade area" % level)
		if EXPECTED_SPANS.has(level):
			expect(absf(Catalog.play_span(plan) - EXPECTED_SPANS[level]) <= 0.01, "L%d camera span" % level)
		var lap := Catalog.path_length(Catalog.polygon(plan.lap))
		expect(lap <= caps.x, "L%d lap cap" % level)
		var belt := 0.0
		for path: Array in plan.spine.values():
			var length := Catalog.path_length(Catalog.polygon(path))
			expect(length >= 5.7 and length <= 11.4, "L%d authored belt length" % level)
			belt += length
		expect(belt <= caps.y, "L%d authored belt total" % level)
		expect(("meal" in plan.belt_bays) == (level >= 7), "L%d meal bay timing" % level)
		expect(("supply" in plan.belt_bays) == (level >= 9), "L%d supply bay timing" % level)
		var wood := Catalog.point(plan.wood_a)
		expect(not Catalog.inside(fence, wood), "L%d wood-a must be outside the palisade" % level)
		for outline: Array in plan.apron:
			expect(not Catalog.inside(Catalog.polygon(outline), wood), "L%d wood-a must be outside the apron" % level)
		if level in [1, 7, 8, 9, 10, 11, 12, 20, 27, 30, 50]:
			summary[level] = {"area": extent, "lap": lap, "belt": belt, "span": Catalog.play_span(plan)}
	expect(Catalog.plan(1).fence.size() == 23, "L1 authored vertex count")
	expect(Catalog.bounds(Catalog.polygon(Catalog.plan(1).fence)).size.is_equal_approx(Vector2(13.3, 13.7)),
		"L1 authored 13.3 by 13.7 envelope")
	expect(Catalog.LOCKED_COPY == "resources, or Gems" and "$" not in Catalog.LOCKED_COPY, "Locked pad copy")
	var world = preload("res://field_opening.tscn").instantiate()
	root.add_child(world)
	for frame in 6: await physics_frame
	expect(world.field_ready and not world.persist_blocked, "Field scene opens with a new profile")
	var environment = world.field_env
	world.set_physics_process(false)
	environment.set_perimeter(1, false)
	expect(environment.is_inside_camp(Vector3(0.8, 0.0, -0.3)), "Hearth is inside the authored fence")
	expect(not environment.is_inside_camp(Vector3(5.0, 0.0, -5.0)), "AABB corner stays outside the irregular fence")
	expect(is_equal_approx(world.camera.size, 8.0), "Playable L1 camera uses the plan")
	expect(environment.locked_plots.get_child_count() >= 3, "Visible locked neighbor labels")
	expect(not environment.travel_clear(Vector3(4.0, 0.0, 4.0), Vector3(4.0, 0.0, 7.0), 0.3),
		"Angled palisade blocks travel")
	expect(world.counter.CAPACITY == 8, "Civilian queue reserves eight slots")
	await Session.drain_field_audio(self, world)
	world.queue_free()
	for frame in 4: await process_frame
	print("W1_CAMP_CATALOG ", JSON.stringify({"checks": summary, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
