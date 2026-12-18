extends SceneTree

const Catalog := preload("res://field_camp_catalog.gd")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const CORE_AREA := 22.0 * 22.0 + 4.8 * Catalog.SOUTH_GATE_RECESS
const EXPECTED_SPAN := 23.6 * 0.45
const BELT_CONNECTIONS := {
	"meat": ["intake.storehouse", "process.cooker"],
	"meal": ["process.cooker", "logistics.meal_receiver"],
	"saw": ["intake.storehouse", "process.saw"],
	"drill": ["intake.storehouse", "process.drill"],
	"catch": ["shore.dock", "shore.rack", "shore.catch_crate", "shore.cooker_inlet"],
	"mill": ["intake.storehouse", "process.feed_mill"],
	"sawmill": ["intake.storehouse", "process.sawmill"],
	"truck": ["intake.storehouse", "vehicle.snow_truck"],
}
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

func clearance(a: Vector2, b: Vector2, boundary: PackedVector2Array) -> float:
	var distance := INF
	for i in boundary.size():
		var closest := Geometry2D.get_closest_points_between_segments(a, b, boundary[i], boundary[(i + 1) % boundary.size()])
		distance = minf(distance, closest[0].distance_to(closest[1]))
	return distance

func footprint(row: Dictionary) -> Rect2:
	var size := Catalog.point(row.size)
	return Rect2(Catalog.point(row.xz) - size * 0.5, size)

func check_geometry(level: int, plan: Dictionary, fence: PackedVector2Array) -> void:
	var sites := {}
	for slot: Dictionary in plan.slots:
		var rect := footprint(slot)
		if slot.id == "service.counter_w":
			expect(rect.get_center().is_equal_approx(Vector2(-11, -.6)) and rect.size.is_equal_approx(Vector2(1.91, 3.65)), "West counter straddles the wall")
		else:
			var enclosed := Catalog.fits_rect(fence, rect)
			for wing: Array in plan.apron:
				if Catalog.bounds(Catalog.polygon(wing)).encloses(rect): enclosed = true
			expect(enclosed, "L%d %s enclosed by core or wing" % [level, slot.id])
		if slot.id != "service.counter_w":
			expect(not rect.intersects(Catalog.lane_rect()), "L%d %s keeps the eight-slot civilian lane clear" % [level, slot.id])
		if String(slot.id).begins_with("shore."):
			expect(rect.position.x >= -22.50, "L%d %s observes the inlet setback" % [level, slot.id])
		if slot.id == "logistics.meal_receiver":
			expect(Catalog.fits_rect(fence, rect.grow(0.38)), "L%d receiver has its 0.38 m margin" % level)
		sites[slot.id] = rect
	var lap := Catalog.polygon(plan.lap)
	for id: String in sites:
		if id in ["intake.storehouse", "service.counter_w"]: continue
		var rect: Rect2 = sites[id]
		var outline := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
		for i in range(1, lap.size()):
			expect(not rect.has_point(lap[i - 1]) and clearance(lap[i - 1], lap[i], outline) >= 0.309,
				"L%d gather lap clears %s" % [level, id])
	var axes := {}
	for key: String in plan.spine:
		var axis := Catalog.polygon(plan.spine[key])
		var t2_supply := level in range(10, 20) and key in ["saw", "drill"]
		if t2_supply:
			var house: Rect2 = sites["intake.storehouse"]
			var mouth_z := -6.7 if key == "drill" else -7.7
			expect(axis[0].is_equal_approx(Vector2(house.end.x, mouth_z))
				and is_equal_approx(axis[1].y, mouth_z) and axis[1].x > axis[0].x,
				"L%d %s leaves its east mouth square to the Storehouse T2 wall" % [level, key])
			expect(axis.size() == (3 if key == "saw" else 4), "L%d %s has its authored T2 mouth and approach" % [level, key])
			expect(is_equal_approx(Catalog.path_length(axis), 11.35 if key == "saw" else 10.16),
				"L%d %s matches its approved T2 run length" % [level, key])
			for i in range(1, axis.size()):
				expect(axis[i].x >= house.end.x + 0.31, "L%d %s stays beyond the T2 mouth after leaving its wall" % [level, key])
		else:
			expect(axis.size() == {"meat":2,"saw":3,"drill":4,"meal":4,"catch":3}[key], "L%d %s uses the authored segment count" % [level, key])
		if key == "catch":
			expect(level >= 11 and absf(Catalog.path_length(axis) - 9.10) <= 0.05, "L%d has one 9.10 m cooking feeder" % level)
			expect(sites["shore.catch_crate"].has_point(axis[0]), "L%d fish feeder starts at the catch crate" % level)
			expect(sites["shore.cooker_inlet"].has_point(axis[-1]), "L%d fish feeder ends in the west inlet" % level)
			var rack: Rect2 = sites["shore.rack"]
			var rack_edge := PackedVector2Array([rack.position, Vector2(rack.end.x, rack.position.y), rack.end, Vector2(rack.position.x, rack.end.y)])
			for segment in range(1, axis.size()):
				expect(not rack.has_point(axis[segment]) and clearance(axis[segment - 1], axis[segment], rack_edge) > 0.31,
					"L%d fish feeder leaves the rack footprint clear" % level)

		for i in range(1, axis.size()):
			var a := axis[i - 1]
			var b := axis[i]
			expect(Catalog.inside(fence, a) == (key != "catch") and clearance(a, b, fence) >= 1.025,
				"L%d %s keeps the fence clear" % [level, key])
			for id: String in sites:
				if id in BELT_CONNECTIONS[key]: continue
				var rect: Rect2 = sites[id]
				var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
				expect(not rect.has_point(a) and clearance(a, b, corners) >= 1.025,
					"L%d %s keeps %s clear" % [level, key, id])
			for other: String in axes:
				var trace: PackedVector2Array = axes[other]
				for j in range(1, trace.size()):
					var points := Geometry2D.get_closest_points_between_segments(a, b, trace[j - 1], trace[j])
					expect(points[0].distance_to(points[1]) > 0.001, "L%d %s and %s do not cross" % [level, key, other])
		axes[key] = axis

func run() -> void:
	var summary := {}
	var prior_area := 0.0
	for level in range(1, 51):
		var plan := Catalog.plan(level)
		if level <= 10:
			for slot: Dictionary in plan.slots:
				if slot.role not in ["hearth","intake","process","defense"]: continue
				var box := footprint(slot)
				var distance := minf(11.0 - maxf(absf(box.position.x),absf(box.end.x)), 11.0 - maxf(absf(box.position.y),absf(box.end.y)))
				expect(distance >= 1.5, "L%d %s wall clearance" % [level,slot.id])
		if level >= 2:
			var se := Catalog.slot(plan, "defense.tower_se")
			expect(Catalog.point(se.xz).is_equal_approx(Vector2(8.5,3.5)),
				"L%d approved southeast tower position" % level)
		if level >= 11:
			var east := Catalog.slot(plan, "defense.tower_east_free")
			expect(Catalog.point(east.xz).is_equal_approx(Vector2(4.5,8.45)), "L%d approved east tower position" % level)
		var fence := Catalog.polygon(plan.fence)
		var extent := area(fence)
		var caps := Catalog.caps(level)
		expect(not Geometry2D.triangulate_polygon(fence).is_empty(), "L%d fence must triangulate" % level)
		check_geometry(level, plan, fence)
		expect(extent >= prior_area - 0.001, "L%d fence must keep the prior extent" % level)
		prior_area = extent
		expect(absf(extent - CORE_AREA) <= 0.001, "L%d square plus south recess" % level)
		expect(absf(Catalog.play_span(plan) - EXPECTED_SPAN) <= 0.01, "L%d camera span" % level)
		var lap := Catalog.path_length(Catalog.polygon(plan.lap))
		expect(lap <= caps.x, "L%d lap cap" % level)
		if level in [27, 30, 50]:
			var target: float = Catalog.data.lap_targets_m.get(str(level), -1.0)
			expect(absf(lap - target) <= 0.0005, "L%d lap %.3f m matches the %.3f m target" % [level, lap, target])
		var belt := 0.0
		for key: String in plan.spine:
			var path: Array = plan.spine[key]
			var length := Catalog.path_length(Catalog.polygon(path))
			expect(is_equal_approx(length, 1.75) if key == "meat" else length >= 5.7 and length <= 11.4, "L%d authored belt length" % level)
			belt += length
		expect(belt <= caps.y, "L%d authored belt total" % level)
		expect(("meal" in plan.belt_bays) == (level >= 7), "L%d meal bay timing" % level)
		expect(("supply" in plan.belt_bays) == (level >= 9), "L%d supply bay timing" % level)
		var house := Catalog.slot(plan, "intake.storehouse")
		var house_front: float = float(house.xz[1]) + float(house.size[1]) * 0.5
		var gate_gap: float = float(plan.south_gate_z) - house_front
		expect(gate_gap >= 3.0 - 0.0005, "L%d storehouse front clears the south gate by %.3f m (needs 3.0)" % [level, gate_gap])
		expect(gate_gap >= float(Catalog.data.door_clear), "L%d storehouse-to-gate gap exceeds door_clear" % level)
		var wood := Catalog.point(plan.wood_a)
		expect(not Catalog.inside(fence, wood), "L%d wood-a must be outside the palisade" % level)
		for outline: Array in plan.apron:
			expect(not Catalog.inside(Catalog.polygon(outline), wood), "L%d wood-a must be outside the apron" % level)
		if level in [1, 7, 8, 9, 10, 11, 12, 20, 27, 30, 50]:
			summary[level] = {"area": extent, "lap": lap, "belt": belt, "span": Catalog.play_span(plan)}
	var ports := {"PW": Vector2(-11,-3.7), "PN": Vector2(-1,-11), "PE": Vector2(11,-1.5), "PS": Vector2(-6.5,11)}
	for key in ports:
		expect(Catalog.point(Catalog.data.trunk_ports[key][0]).is_equal_approx(ports[key]), "Reserved trunk " + key)
	expect(Catalog.point(Catalog.data.trunk_ports.PW[1]).is_equal_approx(Vector2(-9,-3.7)), "West junction")
	var tower := Catalog.point(Catalog.slot(Catalog.plan(2), "watchtower").xz)
	expect(tower.distance_to(Catalog.gate_position(Catalog.plan(2), "gate-south")) <= 13, "T1 protects south")
	for radius in [13.0,14.5,16.0]:
		var reach: float = sqrt(radius * radius - pow(11 - tower.x, 2))
		var percent := roundi((minf(11,tower.y+reach)-maxf(-11,tower.y-reach))*100/22)
		expect(percent == {13.0:92,14.5:99,16.0:100}[radius], "East wall coverage at %s" % radius)
	expect(Catalog.plan(1).fence.size() == 8, "Square plus gate recess")
	expect(Catalog.bounds(Catalog.polygon(Catalog.plan(1).fence)).size.is_equal_approx(Vector2(22, 23.6)), "Core envelope")
	expect(Catalog.LOCKED_COPY == "resources, or Gems" and "$" not in Catalog.LOCKED_COPY, "Locked pad copy")
	var world = preload("res://field_opening.tscn").instantiate()
	root.add_child(world)
	for frame in 6: await physics_frame
	expect(world.field_ready and not world.persist_blocked, "Field scene opens with a new profile")
	var environment = world.field_env
	var inventory = world.inventory
	world.set_physics_process(false)
	var hearth_cost: int = inventory.costs["center_hearth"].wood
	inventory.carried.wood = hearth_cost
	expect(inventory.payment("center_hearth", "wood", false, hearth_cost), "Hearth uses the normal payment path")
	world._apply_hearth(true, false)
	expect(environment.is_inside_camp(Vector3(0.8, 0.0, -0.3)), "Hearth is inside the authored fence")
	expect(not environment.is_inside_camp(Vector3(10, 0, 12)), "AABB corner stays outside the gate recess")
	expect(world.layout.camp_rect_xz != [-5,-4,5,4] and environment.camp_fence == Catalog.polygon(Catalog.plan(1).fence),
		"L1 live camp uses the authored polygon and its derived broad-phase bounds")
	expect(is_equal_approx(world.camera.size, EXPECTED_SPAN), "Playable L1 camera uses the plan")
	world.counter.set_active(true, 0)
	var north := -INF
	var south := INF
	for row in world.layout.walls_xz:
		if not is_equal_approx(row[0], -11.0): continue
		if row[1] < -0.6: north = maxf(north, row[1] + row[2] * 0.5)
		else: south = minf(south, row[1] - row[2] * 0.5)
	expect(is_equal_approx(north, -2.37) and is_equal_approx(south, 1.17), "West wall and collider butt into the two counter posts")
	world.counter.set_active(false, 0)
	expect(environment.locked_plots.get_child_count() >= 3, "Visible locked neighbor labels")
	expect(not environment.travel_clear(Vector3(4.0, 0.0, 4.0), Vector3(4.0, 0.0, 12.0), 0.3),
		"South palisade blocks travel")
	expect(world.counter.CAPACITY == 6, "At most six customers are visible, including departures")
	expect(environment.palisades.multimesh.mesh.get_surface_count() == 1,
		"Palisade is one batched material")
	var mesh: ArrayMesh = environment.palisades.multimesh.mesh
	var panel_count := 0
	for chunk: MultiMeshInstance3D in environment.palisade_chunks:
		expect(chunk.multimesh.mesh == mesh, "Each visible regional palisade batch shares the same material and mesh")
		panel_count += chunk.multimesh.instance_count
	expect(panel_count == environment.palisade_transforms.size() and environment.palisade_chunks.size() > 1,
		"Each authored panel is represented exactly once in a bounded regional batch")
	expect(mesh.surface_get_array_index_len(0) == 9000 * 3,  # Loom 2026-12-12 Meshy frontier palisade (was 14680)
		"Near camera palisade retains all donor triangles")

	inventory.settlement.level = 2
	expect(Catalog.extent_level(inventory) == 1, "Entering L2 alone does not open the east wing")
	expect(not environment.camp_plan().apron.any(func(outline): return Catalog.inside(Catalog.polygon(outline), Vector2(13,4))), "Unbought east wing stays outside")
	inventory.paid["L2_project_1"] = inventory.costs["L2_project_1"].duplicate()
	inventory.paid["quarry_drill"] = inventory.costs["quarry_drill"].duplicate()
	var presentation := {}
	environment.perimeter_changed.connect(func():
		presentation["floor_exists"] = environment.camp_plan().apron.any(func(outline): return Catalog.inside(Catalog.polygon(outline), Vector2(13,4)))
		presentation["drill_visible"] = world.processors.machines.stone.visible, CONNECT_ONE_SHOT)
	world.encounters.raids.clock.phase = "warning"
	world._refresh_field()
	expect(world.pending_plot_extent == 2 and presentation.is_empty(), "Raid warnings defer plot presentation")
	world.encounters.raids.clock.phase = "quiet"
	world.step_technical_gates(1.0 / 60.0)
	expect(presentation.get("floor_exists", false) and not presentation.get("drill_visible", true),
		"Confirmation commits the expanded floor before showing the drill")
	expect(world.processors.machines.stone.visible, "Paid drill is presented after floor")
	var at: Vector2 = world.camp_layout.center("quarry_drill")
	expect(not world.camp_layout.relocate("quarry_drill", Vector2(0, environment.south_gate_z())),
		"Relocate rejects the south gate")
	expect(world.camp_layout.center("quarry_drill") == at, "Rejected relocation preserves the current snap")
	await Session.drain_field_audio(self, world)
	world.queue_free()
	for frame in 4: await process_frame
	print("W1_CAMP_CATALOG ", JSON.stringify({"checks": summary, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
