extends RefCounted

const OfferFloor = preload("res://field_offer_floor.gd")
const Notice = preload("res://field_raid_notice.gd")
const FENCE_IDS := [
	"fence-south-west", "fence-south-east", "fence-east-north", "fence-east-south", "fence-north", "fence-west"
]
const BUILDINGS := {"furnace": "center_hearth", "cooker": "camp_cooker", "saw": "saw_bench", "drill": "quarry_drill", "tower": "watchtower"}
const BREACHABLE_FACES := ["fence-east-north", "fence-east-south", "fence-north"]
const TITLES := {
	"gate-south": "South gate", "gate-east": "East gate", "furnace": "Furnace",
	"fence-south-west": "Southwest fence", "fence-south-east": "Southeast fence",
	"fence-east-north": "Northeast fence", "fence-east-south": "Southeast fence",
	"fence-north": "North fence", "fence-west": "West fence",
	"cooker": "Cooker", "saw": "Saw", "drill": "Drill", "tower": "Tower"
}
class FencePort extends Node3D:
	var gate_id := ""
	var active := true
	var breached := false
	var HALF_SPAN := 1.30

var world
var director
var notice: Control
var repair_pad: Node3D
var repair_target := ""
var markers := {}
var ports := {}
var shown_message := ""
var message_left := 0.
var raid_label := ""

func setup(host: Node3D, state: RefCounted) -> void:
	world = host
	director = state

func gate(id: String) -> Node3D:
	for g: Node3D in world.gates:
		if g.gate_id == id and g.active:
			return g
	var row := _main_wall_row(id)
	if row.is_empty() or not id in BREACHABLE_FACES or world.field_env.perimeter_stage <= 0:
		return null
	if not ports.has(id):
		var port := FencePort.new()
		port.gate_id = id
		port.name = "RaidFace_" + id
		world.field_env.add_child(port)
		ports[id] = port
	var face: FencePort = ports[id]
	face.position = Vector3(row[0], 0., row[1])
	face.rotation.y = row[4]
	face.HALF_SPAN = float(row[2]) * 0.5
	face.breached = director.is_down(id)
	return face

func _main_wall_row(id: String) -> Array:
	var longest: Array = []
	for index: int in world.field_env.wall_rows(id):
		var row: Array = world.layout.walls_xz[index]
		if longest.is_empty() or float(row[2]) > float(longest[2]):
			longest = row
	return longest

func outside_normal(g: Node3D) -> Vector3:
	var forward := g.global_basis.z.normalized()
	var test := g.global_position + forward
	return -forward if world.field_env.is_inside_camp(test) else forward

func title(id: String) -> String:
	return String(TITLES.get(id, id))

func building(id: String) -> Node3D:
	if id in BUILDINGS and world.camp_layout and world.camp_layout.owned(BUILDINGS[id]):
		return world.camp_layout.building(BUILDINGS[id])
	return null

func site_position(id: String) -> Vector3:
	var door := gate(id)
	if door:
		return door.global_position
	var row := _main_wall_row(id)
	if not row.is_empty():
		return Vector3(row[0], 0.0, row[1])
	var object := building(id)
	return object.global_position if is_instance_valid(object) else Vector3.INF

func repair_position(id: String) -> Vector3:
	var point := site_position(id)
	if not point.is_finite():
		return point
	var door := gate(id)
	if door:
		var offset := .88 if id.begins_with("gate-") else 0.
		return point - outside_normal(door) * 2.15 + door.global_basis.x.normalized() * offset
	if id.begins_with("fence-"):
		var row := _main_wall_row(id)
		var normal := Basis(Vector3.UP, row[4]).z
		if world.field_env.is_inside_camp(point + normal * 0.15):
			return point + normal * 1.9
		return point - normal * 1.9
	# Keep the repair pad on an approachable face in every authored yard.
	var radius: float = world.layout.actor_radius
	for offset: Vector3 in [Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
		var candidate := point + offset * 2.40
		if world.field_env.is_inside_camp(candidate) and world.field_env.travel_clear(candidate, candidate, radius):
			return candidate
	return Vector3.INF

func _nearby_damaged_site() -> String:
	if not world.camp_active or not world.field_env.is_inside_camp(world.actor.global_position):
		return ""
	var radius_squared := 3.15 * 3.15
	var chosen := ""
	for id: String in director.condition:
		var at := repair_position(id)
		if not at.is_finite():
			continue
		var distance: float = world.actor.global_position.distance_squared_to(at)
		if distance < radius_squared:
			chosen = id
			radius_squared = distance
	return chosen

func _nearby_repair_valid(id: String, bill: Dictionary) -> bool:
	return _can_repair(id,bill,world.actor.global_position,world.inventory.carried)

func _can_repair(id: String, bill: Dictionary, at: Vector3, stock: Dictionary) -> bool:
	if id.is_empty() or bill.is_empty() or world.persist_blocked or world.reset_time > 0.:
		return false
	if not world.field_env.is_inside_camp(at):
		return false
	if id.begins_with("fence-") and director.is_down(id) and _breach_occupied(id):
		return false
	return at.distance_squared_to(repair_position(id)) <= 1.95 * 1.95 and bill.keys().all(
			func(kind: String): return int(stock.get(kind, 0)) >= int(bill[kind]))

func _breach_occupied(id: String) -> bool:
	var occupants: Array = [world.actor] + world.enemies
	if is_instance_valid(world.survivor):
		occupants.append(world.survivor.actor)
	for i: int in world.field_env.wall_rows(id):
		var row: Array = world.layout.walls_xz[i]
		var half := Vector2(row[2], row[3]) * 0.5 + Vector2.ONE * 0.55
		var box := Rect2(-half, half * 2.0)
		for actor: Node3D in occupants:
			if not is_instance_valid(actor): continue
			var at := Vector2(actor.global_position.x, actor.global_position.z)
			if box.has_point(world.field_env.wall_local(i, at)):
				return true
	return false

func _attach_notice() -> void:
	notice = Notice.new()
	world.opening_hud.add_child(notice)
	notice.repair.pressed.connect(_repair_pressed)

func flash_status(text: String) -> void:
	shown_message = text
	message_left = 3.8

func _set_repair_pad(id: String, bill: Dictionary) -> void:
	if id != repair_target:
		if is_instance_valid(repair_pad):
			repair_pad.queue_free()
			repair_pad = null
		repair_target = id
		if not id.is_empty():
			repair_pad = OfferFloor.new()
			world.field_env.add_child(repair_pad)
			repair_pad.install_custom(world.field_env, "repair_" + id, repair_position(id), title(id), bill.keys())
			repair_pad.show()
	if is_instance_valid(repair_pad):
		world.field_env.show_costs(repair_pad.price, bill)

func update_notice(delta: float) -> void:
	message_left = maxf(0., message_left - delta)
	var id := _nearby_damaged_site()
	if director.phase == "quiet" and id.is_empty() and message_left == 0. and not is_instance_valid(notice):
		return
	if not is_instance_valid(notice):
		_attach_notice()
	var text := shown_message if message_left > 0. else ""
	if director.phase == "warning":
		var seconds := maxi(0, ceili(director.seconds_left))
		text = "Raid · %s in %d:%02d" % [title(director.entrance), seconds / 60, seconds % 60]
	elif director.phase == "attack":
		var gate_id: String = director.entrance
		text = "Raid · %s breached" % title(gate_id) if director.is_down(gate_id) else "Raid · %s %d HP" % [title(gate_id), director.hp(gate_id)]
	raid_label = text
	var bill: Dictionary = director.repair_bill(id)
	_set_repair_pad(id, bill)
	var verb := "Rebuild " if director.is_down(id) and id in BUILDINGS else "Repair "
	var quote := verb + title(id) if not id.is_empty() else ""
	notice.display(text, quote, _nearby_repair_valid(id, bill))

func _repair_pressed() -> void:
	repair(repair_target)

func repair(id: String) -> bool:
	var bill: Dictionary = director.repair_bill(id)
	if not _nearby_repair_valid(id, bill):
		return false
	var target := repair_position(id)
	if not _commit_repair(id,bill,world.inventory.carried): return false
	for kind: String in bill:
		world.settlement_loop.exchange._draw(kind,int(bill[kind]),target,false)
	world.present_character_contact(&"repair",target)
	return true

func worker_repair(id: String) -> bool:
	if director.phase == "attack" or not world.survivor.can_defend(): return false
	var bill: Dictionary = director.repair_bill(id)
	var stock: Dictionary = world.inventory.settlement.worker_load
	if not _can_repair(id,bill,world.survivor.actor.global_position,stock): return false
	var target := repair_position(id)
	if not _commit_repair(id,bill,stock): return false
	for kind: String in bill:
		world.settlement_loop.exchange.draw_worker_transfer(kind,int(bill[kind]),target,false)
	return true

func _commit_repair(id: String, bill: Dictionary, stock: Dictionary) -> bool:
	var checkpoint: Dictionary = director.snapshot()
	for kind: String in bill:
		stock[kind] -= int(bill[kind])
	director.finish_repair(id)
	apply_condition()
	world._checkpoint_lifecycle()
	if world.persist_blocked:
		director.restore(checkpoint)
		apply_condition()
		return false
	world._event("raid_site_repaired", site_position(id), "build")
	flash_status(title(id) + " ready")
	return true

func _marker(id: String) -> Label3D:
	if markers.has(id):
		return markers[id]
	var label := Label3D.new()
	label.name = "Condition_" + id
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = .004
	label.font_size = 30
	label.outline_size = 6
	label.modulate = Color("#ffdb98")
	label.no_depth_test = false
	world.add_child(label)
	markers[id] = label
	return label

func apply_condition() -> void:
	if not world.camp_active:
		return
	for g: Node3D in world.gates:
		g.set_breached(director.is_down(g.gate_id))
	_apply_east_fence()
	if world.field_env.hearth_shell:
		var down: bool = director.is_down("furnace")
		world.field_env.hearth_shell.visible = not down
		world.field_env.hearth_fire.set_fired(not down)
		world.field_env.hearth_footprint.get_parent().set_deferred("collision_layer", 0 if down else 1)
	if world.lakeshore:
		world.lakeshore.refresh_ownership(false)
	if world.processors:
		world.processors.refresh_ownership(false)
	for id: String in director.condition:
		var point := site_position(id)
		if not point.is_finite():
			continue
		var tag := _marker(id)
		tag.global_position = point + Vector3.UP * (2.2 if id in BUILDINGS else 1.8)
		tag.text = title(id) + (" · Broken" if director.is_down(id) else " · %d HP" % director.hp(id))
		tag.show()
	for id: String in markers.keys():
		if not director.condition.has(id):
			markers[id].queue_free()
			markers.erase(id)

func _apply_east_fence() -> void:
	if not is_instance_valid(world.field_env.palisades): return
	for id: String in BREACHABLE_FACES:
		var broken: bool = director.is_down(id)
		for i: int in world.field_env.wall_rows(id):
			world.field_env.set_wall_breached(i, broken)
