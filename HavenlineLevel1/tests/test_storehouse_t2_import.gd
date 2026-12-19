extends SceneTree
## Storehouse T2 (L10 slot) import: the real GLB, both LOD files and the collision
## JSON load, the stand-in is not used, and the shell, markers and collision
## agree with the footprint and boxes the JSON and the L10 catalog slot declare.
const T2 := preload("res://field_storage_house_t2.gd")
const Catalog := preload("res://field_camp_catalog.gd")
const SHA256 := {
	"storehouse_t2.glb": "68324fa66ff9d33eaa8098a878797c91b354255ef7ac5e7ebd09c39267d650c8",
	"storehouse_t2_LOD1.glb": "3df947722754623d084e233ce94199bbe6fff933b9bb7ce71dc5a07f4e64d607",
	"storehouse_t2_LOD2.glb": "063625ff100091d67a8282a61b8d007671c5fbc332d1d5be94287a7454dd7a4f",
	"storehouse_t2_collision.json": "5eac41d81343ab4fc58a403f3411a7513bc4e50286815186678e8f70f091a673",
}
const SIZES := {"storehouse_t2.glb": 6057608, "storehouse_t2_LOD1.glb": 5294524, "storehouse_t2_LOD2.glb": 4853528, "storehouse_t2_collision.json": 1480}
const TRIS := [32742, 16370, 7150]
const MESH_NODES := ["Foundation", "Floor", "Frame", "WallFront", "WallBack", "WallWest", "WallEast", "DoorTrack",
	"DoorLeft", "DoorRight", "Mouths", "RoofSnow", "Racks", "Roof", "Monitor", "SnowDrift"]
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", description)

func triangles(node: Node) -> int:
	var total := 0
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(s)
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			total += (index.size() if not index.is_empty() else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	return total

func hull_aabb(shape: ConvexPolygonShape3D) -> AABB:
	var box := AABB(shape.points[0], Vector3.ZERO)
	for p in shape.points: box = box.expand(p)
	return box

func run() -> void:
	# The four files from Loom's approved commit are byte-exact.
	for file: String in SHA256:
		var path: String = T2.DIR + file
		check(FileAccess.file_exists(path) and FileAccess.get_sha256(path) == SHA256[file] and FileAccess.get_file_as_bytes(path).size() == SIZES[file], "%s is Loom's file (sha256 and size)" % file)
	check(ResourceLoader.exists(T2.SHELL_PATH) and ResourceLoader.exists(T2.LOD_PATHS[0]) and ResourceLoader.exists(T2.LOD_PATHS[1]), "the three GLBs are imported")

	# The L10 slot asks for this form and size.
	var plan := Catalog.plan(10)
	var slot := Catalog.slot(plan, T2.SLOT_ID)
	check(T2.is_t2_slot(slot), "the L10 intake.storehouse slot form is storehouse_t2")
	check(not T2.is_t2_slot(Catalog.slot(Catalog.plan(9), T2.SLOT_ID)), "L9 is not the T2 form")
	var slot_size := Catalog.point(slot.size)
	check(slot_size.is_equal_approx(T2.FOOTPRINT.size), "slot size %s matches the T2 footprint %s" % [slot_size, T2.FOOTPRINT.size])
	var centre := Catalog.point(slot.xz)

	# The real shell builds with no stand-in.
	var house = T2.new()
	house.position = Vector3(centre.x, 0, centre.y)
	root.add_child(house)
	house.build()
	check(not house.fallback_used and house.get_node_or_null("StorehouseT2StandIn") == null, "the real GLB is used, not the stand-in")
	check(house.shell != null and house.shell.name == "StorehouseT2Shell" and house.shell.get_node_or_null("Foundation") != null, "the shell scene is the T2 GLB")
	for part: String in MESH_NODES:
		check(house.shell.get_node_or_null(part) is MeshInstance3D, "mesh node %s present" % part)
	check(house.shell.find_children("*", "MeshInstance3D", true, false).size() == 16, "16 mesh nodes (16 draw calls at LOD0)")
	check(triangles(house.shell) == TRIS[0], "LOD0 has %d triangles" % TRIS[0])

	# Both LOD files load, are lower poly, share LOD0's materials and chain their ranges.
	check(house.lods.size() == 2, "both LOD files are attached")
	var base_mats := {}
	for mesh: MeshInstance3D in house.shell.find_children("*", "MeshInstance3D", true, false):
		base_mats[String(mesh.name)] = mesh.mesh.surface_get_material(0)
	for i in house.lods.size():
		var lod: Node3D = house.lods[i]
		check(triangles(lod) == TRIS[i + 1], "LOD%d has %d triangles" % [i + 1, TRIS[i + 1]])
		check(lod.find_children("*", "MeshInstance3D", true, false).size() == 16, "LOD%d has the same 16 nodes" % [i + 1])
		var shared := true
		for mesh: MeshInstance3D in lod.find_children("*", "MeshInstance3D", true, false):
			var mat: Material = mesh.mesh.surface_get_material(0)
			shared = shared and mat == base_mats[String(mesh.name)] and mat.resource_path.begins_with(T2.DIR + "materials/")
		check(shared, "LOD%d uses LOD0's external material resources" % [i + 1])
		var mesh0: MeshInstance3D = lod.get_node("Frame")
		check(is_equal_approx(mesh0.visibility_range_begin, T2.LOD_RANGES[i]) and is_equal_approx(mesh0.visibility_range_end, T2.LOD_RANGES[i + 1]), "LOD%d covers %.0f to %.0f m" % [i + 1, T2.LOD_RANGES[i], T2.LOD_RANGES[i + 1]])
	var frame0: MeshInstance3D = house.shell.get_node("Frame")
	check(is_equal_approx(frame0.visibility_range_begin, 0.0) and is_equal_approx(frame0.visibility_range_end, T2.LOD_RANGES[0]), "LOD0 covers 0 to %.0f m" % T2.LOD_RANGES[0])
	var tex := {}
	for mat: BaseMaterial3D in base_mats.values():
		for t: Texture2D in [mat.albedo_texture, mat.normal_texture, mat.metallic_texture]:
			if t: tex[t] = Vector2i(t.get_width(), t.get_height())
	check(tex.size() == 6 and tex.values().all(func(v): return v == Vector2i(1024, 1024)), "six 1024 x 1024 maps on two materials")
	# One shared texture set for all three LODs: the LOD scenes bring in no textures of their own.
	var all_tex := {}
	for lod: Node3D in [house.shell] + house.lods:
		for mesh: MeshInstance3D in lod.find_children("*", "MeshInstance3D", true, false):
			var m: BaseMaterial3D = mesh.mesh.surface_get_material(0)
			for t: Texture2D in [m.albedo_texture, m.normal_texture, m.metallic_texture, m.roughness_texture]:
				if t: all_tex[t] = t.resource_path
	check(all_tex.size() == 6 and all_tex.values().all(func(p): return String(p).begins_with(T2.DIR + "shared/")), "LOD0, LOD1 and LOD2 together use exactly 6 textures, all under t2/shared/ (%d)" % all_tex.size())
	var raw_mats := {}
	for path in [T2.SHELL_PATH] + T2.LOD_PATHS:
		var raw: Node = (load(path) as PackedScene).instantiate()
		for mesh: MeshInstance3D in raw.find_children("*", "MeshInstance3D", true, false):
			raw_mats[mesh.mesh.surface_get_material(0)] = true
		raw.free()
	check(raw_mats.size() == 2, "the three GLBs resolve to the same two material resources (%d)" % raw_mats.size())

	# Footprint: the visible shell stays inside the slot rectangle.
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in house.shell.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		box = AABB(box.position - house.global_position, box.size)
		bounds = box if first else bounds.merge(box)
		first = false
	var grown := T2.FOOTPRINT.grow(0.01)
	check(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z).intersection(grown) == Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z), "shell lies inside the 5.00 x 4.50 slot footprint")
	check(absf(bounds.size.x - 5.0) < 0.02 and absf(bounds.size.z - 4.5) < 0.02, "shell fills the slot: %.2f x %.2f m" % [bounds.size.x, bounds.size.z])
	check(absf(bounds.end.y - T2.HEIGHT) < 0.02 and bounds.position.y > -0.02, "shell is %.2f m tall" % bounds.end.y)

	# Collision JSON: eight boxes, the same ones the GLB carries as convex hulls, and the door gap stays open.
	var data := T2.collision_data()
	check(data.boxes.size() == 8, "the JSON lists 8 boxes")
	var raw: Node3D = (load(T2.SHELL_PATH) as PackedScene).instantiate()
	var matched := 0
	for box: Dictionary in T2.collision_boxes(true):
		var body := raw.get_node_or_null("Collision/%s" % box.name)
		var hull: AABB = hull_aabb(body.get_child(0).shape) if body else AABB()
		var want := AABB(box.center - box.size * 0.5, box.size)
		if body and hull.position.distance_to(want.position) < 0.005 and hull.size.distance_to(want.size) < 0.005: matched += 1
		else: printerr("hull ", box.name, " ", hull, " vs ", want)
	check(matched == 8, "all 8 GLB convex hulls equal the JSON boxes (%d)" % matched)
	raw.free()
	check(house.collision != null and house.collision.collision_layer == 1 and house.collision.get_child_count() == 7, "7 box shapes on layer 1 (ColRoof off by default)")
	check(house.shell.get_node_or_null("Collision") == null, "the GLB's convex hulls are not duplicated")
	var roofed = T2.new()
	roofed.build(true)
	root.add_child(roofed)
	check(roofed.collision.get_child_count() == 8 and roofed.collision.get_node_or_null("ColRoof") != null, "ColRoof is available on request")
	var wall_union := Rect2()
	var gap: Array = data.door_gap.x
	var door_blocked := false
	for box: Dictionary in T2.collision_boxes():
		var rect := T2.box_rect(box, Vector2.ZERO)
		wall_union = rect if wall_union.size == Vector2.ZERO else wall_union.merge(rect)
		if box.center.z > 2.0 and rect.intersects(Rect2(gap[0], rect.position.y, gap[1] - gap[0], rect.size.y)): door_blocked = true
	check(not door_blocked and (data.door_gap.clear_height as float) == 2.3 and absf(gap[1] - gap[0] - 2.12) < 0.001, "the 2.12 x 2.30 m door gap is clear of collision")
	check(wall_union.is_equal_approx(T2.FOOTPRINT), "collision boxes span the footprint exactly: %s" % wall_union)

	# Markers sit where the L10 belts and the gate lap expect them.
	check(house.marker_local("Door").is_equal_approx(Vector3(0, 0, 2.25)) and house.marker_local("ApronEntry").is_equal_approx(Vector3(0, 0, 2.45)), "door and apron markers on the south face")
	for id: String in T2.MARKERS:
		check(house.marker_local(id) != Vector3.INF, "marker %s present" % id)
	var apron := centre + Vector2(0, 2.45)
	# The square lap visits the unload mat, not the door threshold.
	var mat := Catalog.point(plan.lap[4])
	check(mat.is_equal_approx(Vector2(-6.6,-4.2)) and (mat-apron).is_equal_approx(Vector2(.4,.35)), "unload mat connects to south apron")
	var spine: Dictionary = plan.spine
	var out_wood := centre + Vector2(house.marker_local("port_out_wood_0").x, house.marker_local("port_out_wood_0").z)
	var out_stone := centre + Vector2(house.marker_local("port_out_stone_0").x, house.marker_local("port_out_stone_0").z)
	for item in [["wood",out_wood,spine.saw],["stone",out_stone,spine.drill]]:
		var endpoint := Catalog.point(item[2][0])
		var socket := Vector3(endpoint.x,.45,endpoint.y)
		var guide := house.feed_guide(item[0],socket)
		check(Vector2(guide[0].x,guide[0].z).is_equal_approx(item[1]),item[0]+" feed starts at authored mouth")
		check(guide[-1].is_equal_approx(socket),item[0]+" feed terminates at square spine")
		for point in guide:
			check(point.x <= centre.x + T2.FOOTPRINT.end.x, "guide stays inside the east wall")

	# Belt clash report: not a pass/fail, Codex owns the reroute.
	for pair in [["saw", 0.242], ["saw", 0.33], ["drill", 0.242], ["drill", 0.33]]:
		var pts: Array = spine[pair[0]]
		for i in pts.size() - 1:
			var a := Catalog.point(pts[i])
			var b := Catalog.point(pts[i + 1])
			for box: Dictionary in T2.collision_boxes():
				var hit := T2.segment_overlap(a, b, pair[1], T2.box_rect(box, centre))
				if hit.length > 0.0:
					print("BELT %s seg%d %s->%s half %.3f hits %s length %.2f depth %.3f" % [pair[0], i, a, b, pair[1], box.name, hit.length, hit.depth])

	# Missing file falls back to the labelled stand-in.
	var missing = T2.new()
	missing.shell_path = "res://assets/storage_house/t2/does_not_exist.glb"
	root.add_child(missing)
	missing.build()
	check(missing.fallback_used and missing.get_node_or_null("StorehouseT2StandIn") != null and missing.get_node("StorehouseT2StandIn").find_children("*", "Label3D", true, false)[0].text.contains("placeholder"), "missing-file fallback still works")
	print("Storehouse T2 import checks: ", checks, ", failures: ", failures)
	quit(0 if failures == 0 else 1)
