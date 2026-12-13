extends SceneTree

const Session = preload("res://tests/lifecycle_test_profile.gd")
const Catalog = preload("res://field_camp_catalog.gd")
var world
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	var guard := preload("res://opening_save.gd").new()
	if guard.configure(OS.get_cmdline_user_args()):
		Session.prepare_headless_fields(self)
		run.call_deferred()
	elif not Session.isolated(self,"res://tests/qa_forest_perimeter_safety.gd"): call_deferred("run")

func expect(ok:bool, message:String) -> void:
	if not ok: failures.append(message)

func crown_clearance(pos: Vector3, radius: float) -> float:
	var p := Vector2(pos.x,pos.z)
	var fence: PackedVector2Array = world.field_env.camp_fence
	var distance := p.distance_to(Catalog.nearest_edge(fence, p))
	return (-distance if Catalog.inside(fence, p) else distance) - radius - .15

func purchase(id:String)->void:
	for k:String in world.inventory.remaining(id):
		var qty:int=world.inventory.remaining(id)[k]
		for i in qty: world.inventory.collect("forest-boundary-"+id+k+str(i),k)
		world.inventory.payment(id,k,false,qty)
	world._finish_purchase(id)

func test_stage(stage:int) -> void:
	var env = world.field_env
	var visible_count:=0
	var visible_live:=0
	var min_clear:=INF
	for row:Dictionary in world.forest.records:
		if row.get("occupied",false):
			expect(not row.proxy_visible and not is_instance_valid(row.live),"purchased forest row resurfaced "+row.id)
			continue
		var size:Vector2 = world.field_env.pine_shapes[row.variant]
		var tr:Transform3D = row.transform
		var crown:=tr.basis.get_scale().x*size.x
		var clear := crown_clearance(tr.origin, crown)
		expect(clear > 0.,"visible crown crosses paid fence "+row.id)
		min_clear=minf(min_clear,clear)
		visible_count+=1
		if is_instance_valid(row.live): visible_live+=1
	var measured:=0
	for stem:Node3D in world.trees:
		if stem.is_queued_for_deletion(): continue
		if stem == world.resource_tree:
			var target: Vector3 = stem.global_position
			var waypoint: Vector2 = env.wood_a_position()
			var crown: float = stem.visual_dimensions().x
			var feet := target + Vector3.BACK * 1.10
			expect(Vector2(target.x, target.z).is_equal_approx(waypoint + Vector2.DOWN * crown), "Wood A clears the fixed gathering waypoint by its crown radius")
			expect(crown_clearance(target, crown) > 0.0, "Wood A crown stays clear of the gate notch")
			expect(stem.can_address(feet, Vector3.FORWARD) and env.travel_clear(feet, target, .31), "Wood A remains harvestable from the same exterior side")
			measured += 1
			continue
		var crown:float = stem.crown_size.x*stem.TREE_SCALE*stem.scale.x
		expect(crown>.40 and crown_clearance(stem.position,crown) > 0.,"active harvest crown clips camp "+str(stem.position))
		measured+=1
	var g = world.gates[1] if stage >= 11 else world.gates[0]
	expect(g.active, "authored gate available at L%d" % stage)
	var far:=Vector3(46,0,43)
	var e:Array[Vector4]=[]
	for i in 120:g.advance_automatic(1./60.,far,.31,Vector3.INF,e)
	var west_rows: Array[int] = env.wall_rows("fence-west")
	var wall: Array = world.layout.walls_xz[west_rows[0]]
	for i in west_rows:
		if world.layout.walls_xz[i][2] > wall[2]: wall = world.layout.walls_xz[i]
	var west := Vector3(wall[0], 0., wall[1])
	var normal := Basis(Vector3.UP, wall[4]).z
	if env.is_inside_camp(west + normal * .40): normal = -normal
	var outside := west + normal * .40
	var inside := west - normal * .40
	expect(env.is_inside_camp(inside) and not env.is_inside_camp(outside), "west probe uses opposite sides of an authored wall")
	expect(not env.travel_clear(outside,inside,.06),"west across-wall interaction")
	expect(not env.travel_clear(west + normal * 15., west - normal * 15., .21),"long timestep tunnel")
	expect(not env.travel_clear(g.to_global(Vector3(0,0,1.6)),g.to_global(Vector3(0,0,-1.6)),.31),"closed gate tunnel")
	var k:="boundary-same-"+str(stage)
	world._place_drop(k,"wood",outside,inside,0.,0.)
	var landed:Vector3=world.drops[k].at
	var wall_distance := (landed - west).dot(normal)
	expect(wall_distance >= .27 and not env.is_inside_camp(landed),"scatter escaped into camp")
	world.actor.position=inside
	for i in 28: world._step_drops(1./60.)
	expect(world.drops.has(k) and not world.inventory.collected.has(k),"opposite-side collection through fence")
	world.actor.position=west + normal * .86
	world.actor.rotation.y=atan2(-normal.x, -normal.z)
	world._step_drops(.02)
	expect(not world.drops.has(k),"unobstructed same-side collection lost")
	for i in 100:g.advance_automatic(1./60.,g.to_global(Vector3(0,0,2.)),.31,Vector3.INF,e)
	expect(env.travel_clear(g.to_global(Vector3(0,0,1.6)),g.to_global(Vector3(0,0,-1.6)),.31),"fully open gate wrongly blocked")
	var leaf_side: float = -g.swing_direction * .5
	expect(not env.travel_clear(g.to_global(Vector3(-1.19,0,leaf_side)),g.to_global(Vector3(1.19,0,leaf_side)),.13),"open leaf body ignored")
	rows.append({"level":stage,"gate":g.gate_id,"visible_batch_or_harvest":visible_count,"of_which_live":visible_live,"independent_stems":measured,"smallest_crown_clearance_m":min_clear,"drop_outside_wall_m":wall_distance})

func test_unreserved_cooling_pine() -> void:
	# Exercise a real reservation/unreservation across the authored north growth.
	# Use a stationary row so the separate moving south harvest edge is irrelevant.
	var wings: Array = Catalog.plan(11).apron
	var target := {}
	for row: Dictionary in world.forest.records:
		var origin: Vector3 = row.transform.origin
		if row.get("occupied", false) or origin.z >= 0.0: continue
		var size: Vector2 = world.field_env.pine_shapes[row.variant]
		var radius: float = (size.x + 0.18 * size.y) * row.transform.basis.get_scale().abs().x
		for outline: Array in wings:
			var p := Vector2(origin.x, origin.z)
			var wing := Catalog.polygon(outline)
			if Catalog.inside(wing, p) or p.distance_to(Catalog.nearest_edge(wing, p)) <= radius + 0.19:
				target = row
				break
		if not target.is_empty(): break
	expect(not target.is_empty(),"growth fixture starts with a free pine")
	if target.is_empty(): return
	var id: String = target.id
	if not is_instance_valid(target.live): world.forest._open_pine(target)
	world.lifecycle.deplete(target.live)
	var previous_level: int = world.inventory.settlement.level
	world.inventory.settlement.level = 11
	world.field_env.set_perimeter(3, false)
	expect(target.occupied,"authored growth reserves the depleted pine")
	world.inventory.settlement.level = previous_level
	world.field_env.set_perimeter(3, false)
	expect(not target.occupied,"returning to the original polygon frees the depleted pine site")
	expect(not target.proxy_visible and not world.is_source_available(id),"freed site must not display a standing tree during cooldown")
	world.lifecycle.advance(4.99)
	world.forest.advance(.20)
	expect(not target.proxy_visible and not world.is_source_available(id),"freed site still respects the five-second timer")
	world.lifecycle.advance(.02)
	world.forest.advance(.20)
	expect((target.proxy_visible or is_instance_valid(target.live)) and world.is_source_available(id),"same pine reappears after five seconds")

func run()->void:
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	for i in 6:await physics_frame
	if not world.field_ready or world.persist_blocked or world.forest.records.is_empty():quit(2);return
	world.encounters.remaining = 120.0
	for wolf in world.enemies.duplicate(): world.encounters._remove(wolf)
	for size:Vector2 in world.field_env.pine_shapes: expect(size.x>1. and size.y>2.,"mesh bounds missing")
	world.actor.position=Vector3(-2.2,0,4.85)
	purchase("center_hearth")
	world._apply_hearth(true,false)
	world.persist_requested = false
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	for stage in [1,2,3,11]:
		world.inventory.settlement.level = stage
		var receipt: String = Catalog.PLOT_RECEIPTS.get(stage, "")
		if not receipt.is_empty():
			world.inventory.paid[receipt] = world.inventory.costs[receipt].duplicate()
			world.inventory.build_order.append(receipt)
		world.field_env.set_perimeter(mini(stage, 3), false)
		world._rebuild_campaign_pads()
		for i in 8:await physics_frame
		expect(world.field_env.camp_layout_level == stage, "fixture reached authored level %d" % stage)
		test_stage(stage)
	world.inventory.settlement.level = 3
	world.field_env.set_perimeter(3, false)
	world._rebuild_campaign_pads()
	# Exercise the full planar fall envelope at the closest rooted timber source.
	# Include streamed pines, since the permanent timber row moved south.
	for row: Dictionary in world.forest.records:
		if row.get("occupied", false) or is_instance_valid(row.live): continue
		var shape: Vector2 = world.field_env.pine_shapes[row.variant]
		if crown_clearance(row.transform.origin, shape.x * row.transform.basis.get_scale().x) < 2.0:
			world.forest._open_pine(row)
	var tree: Node3D
	var clearance := INF
	for stem: Node3D in world.trees:
		if stem == world.resource_tree or stem.phase != "rooted": continue
		var free := crown_clearance(stem.global_position, stem.visual_dimensions().x)
		if free > .04 and free < clearance:
			tree = stem
			clearance = free
	expect(is_instance_valid(tree) and clearance < 2.0, "near-wall fall fixture has room for its standing crown")
	if not is_instance_valid(tree):
		printerr(failures)
		quit(1)
		return
	var p:=tree.global_position
	var nearest := Catalog.nearest_edge(world.field_env.camp_fence, Vector2(p.x, p.z))
	var wallward := p.direction_to(Vector3(nearest.x, p.y, nearest.y))
	for i in 3:
		tree.cooldown=0.
		expect(tree.strike(tree.TREE_ID,tree.last_sequence+1,p-wallward,wallward,wallward,Vector3.INF,true),"real trunk did not accept contact")
	var size: Vector2 = tree.visual_dimensions()
	var crown := size.x
	var height := size.y
	for i in 19:
		var u:=i/18.
		expect(crown_clearance(p+tree.fall_direction*height*u,crown) > 0.,"fallen crown passes through fence")
	expect(world.field_env.travel_clear(p,p+tree.fall_direction*height,crown),"standing pine falls through fence")
	var tree_id:String=tree.get_meta("field_source_id")
	world.lifecycle.deplete(tree)
	world.lifecycle.advance(4.99)
	expect(tree.phase=="credited" and not world.is_source_available(tree_id),"wood regrew early")
	world.lifecycle.advance(.02)
	expect(tree.phase=="rooted" and world.is_source_available(tree_id) and crown_clearance(tree.position,crown) > 0.,"regrowth crossed perimeter")
	test_unreserved_cooling_pine()
	var receipt={"scene":"res://field_opening.tscn","stages":rows,"fall_probe":{"root":str(p),"direction":str(tree.fall_direction),"crown_radius_m":crown,"clearance_m":crown_clearance(p,crown)},"failures":failures}
	print("FOREST_PERIMETER ",JSON.stringify(receipt))
	world.set_physics_process(false)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	for i in 4:await process_frame
	quit(0 if failures.is_empty() else 1)
