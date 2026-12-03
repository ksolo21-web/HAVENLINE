extends RefCounted

const Motion = preload("res://field_roster_motion.gd")
const Effects = preload("res://field_roster_effects.gd")
const Wolf = preload("res://field_enemy.gd")
const MIDNIGHT: = 5
const BRIAR: = 6
const SHADOW: = &"shadow_throw"
const KISS: = &"poison_kiss"
const RETREAT: = &"poison_kiss_retreat"
const VINE: = &"vine_lash"
const ROOT: = &"root_rupture"
const STOMP: = &"heavy_stomp"
const GATHER_RANGE: = 3.6
const COMBAT_RANGE: = 5.4
const CLOSE_RANGE: = 2.45
const RECOVERY: = 0.25
const ROOT_RADIUS: = 0.65
const ROOT_WARNING: = 0.13

var action: StringName
var combo: = ""
var sequence: Array = []
var index: = 0
var phase: = 0.0
var target: Node3D
var target_is_hostile: = false
var last_target_position: = Vector3.INF
var target_velocity: = Vector3.ZERO
var destination: = Vector3.INF
var release: = Vector3.INF
var flight_at: = Vector3.INF
var flight_blocked: = false
var vine_path: = PackedVector3Array()
var incoming: = Vector3.ZERO
var landed: = false
var resolved: = false
var cooldown: = 0.0

func enabled(world) -> bool:
	return world.player_wardrobe.roster_motion != null and not world.player_wardrobe.t06_preview

func available(world) -> bool:
	return world.settlement_loop.can_transact() and not world.snow_truck.mounted\
	and world.player_wardrobe.visual.is_visible_in_tree()\
	and not world.field_env.is_inside_camp(world.actor.global_position)\
	and not world.camp_layout.active and not world.world_map.expanded\
	and world.opening_hud.camp_dock.tab.is_empty() and world.reveal_countdown < 0.0

func target_range(lead: int, hostile: bool, tool_range: float) -> float:
	if hostile: return COMBAT_RANGE
	return GATHER_RANGE if lead == MIDNIGHT else tool_range

func reset(world) -> void :
	if not action.is_empty():
		world.player_wardrobe.present_roster_pose(&"", 0.0)
	action = &""
	combo = ""
	sequence = []
	index = 0
	target = null
	target_is_hostile = false
	phase = 0.0
	destination = Vector3.INF
	release = Vector3.INF
	flight_at = Vector3.INF
	flight_blocked = false
	vine_path.clear()
	landed = false
	resolved = false
	cooldown = 0.0

func _select(world, body: Node3D) -> void :
	var lead: int = world.player_character()
	if not body is Wolf:
		combo = "Shadow Batarang"
		sequence = [SHADOW]
	else:
		var distance: float = world.actor.global_position.distance_to(body.global_position)
		if lead == MIDNIGHT and distance > CLOSE_RANGE:
			combo = "Shadow Batarang"
			sequence = [SHADOW]
		else:
			if lead == MIDNIGHT:
				match body.state:
					"windup", "lunge": combo = "Breakthrough"
					"recover", "stagger": combo = "Rebound"
					_: combo = "Sweep"
			elif distance < CLOSE_RANGE:
				combo = "Thorn Retreat"
			elif distance > 4.15:
				combo = "Briar Trap"
			else:
				combo = "Deadly Bloom"
			sequence = Motion.COMBOS[lead][combo]
	index = 0
	_begin_clip(world, body)

func _begin_clip(world, body: Node3D) -> void :
	target = body
	target_is_hostile = body is Wolf
	last_target_position = body.global_position
	target_velocity = Vector3.ZERO
	action = sequence[index]
	phase = 0.0
	landed = false
	resolved = false
	release = Vector3.INF
	flight_at = Vector3.INF
	flight_blocked = false
	vine_path.clear()
	destination = Vector3.INF
	incoming = Vector3.ZERO
	world._record_field_event("roster_start_" + String(action), world.actor.global_position)

func _point(world, body: Node3D, from: Vector3) -> Vector3:
	var surface: Array = world.surfaces[body]
	var mesh: MeshInstance3D = surface[0]
	var triangles: TriangleMesh = surface[1]
	var bounds: AABB = mesh.get_aabb()
	var limit: = COMBAT_RANGE if target_is_hostile else GATHER_RANGE
	var box: AABB = mesh.global_transform * bounds
	var feet: Vector3 = world.actor.global_position
	if (feet - feet.clamp(box.position, box.end)).slide(Vector3.UP).length() > limit + 0.55:
		return Vector3.INF
	var start: = mesh.to_local(from)
	var center: = bounds.get_center()
	for y in [0.5, 0.32, 0.7]:
		var to: = center
		to.y = bounds.position.y + bounds.size.y * y
		var hit: = triangles.intersect_segment(start, to + start.direction_to(to) * bounds.size.length())
		if not hit.is_empty(): return mesh.to_global(hit.position)
	return Vector3.INF

func _blocked_at(world, from: Vector3, at: Vector3, body) -> Vector3:
	if from.is_equal_approx(at): return Vector3.INF
	if not world.field_env.travel_clear(from, at): return from
	var query: = PhysicsRayQueryParameters3D.create(from, at, 1, [world.actor.get_rid()])
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (is_instance_valid(body) and (hit.collider == body or body.is_ancestor_of(hit.collider))):
		return Vector3.INF
	return from.lerp(hit.position, maxf(0.0, 1.0 - 0.07 / maxf(0.07, from.distance_to(hit.position))))

func _step_flight(world) -> void :
	if not release.is_finite() or flight_blocked: return
	var next: = Effects.flight_position(release, destination, phase, Effects.ARRIVAL)
	var obstruction: = _blocked_at(world, flight_at, next, target)
	flight_blocked = obstruction.is_finite()
	flight_at = obstruction if flight_blocked else next

func _step_vine(world, hand: Vector3) -> bool:
	vine_path.clear()
	var previous: = hand
	var side: Vector3 = world.actor.global_basis.x.normalized()
	for index in Effects.VINE_LINKS:
		var next: = Effects.vine_point(hand, destination, side, phase, index)
		var obstruction: = _blocked_at(world, previous, next, target)
		if obstruction.is_finite():
			vine_path.append(obstruction)
			return true
		vine_path.append(next)
		previous = next
	return false

func _valid(world, body) -> bool:
	if not is_instance_valid(body) or not body.is_visible_in_tree() or not world.surfaces.has(body):
		return false
	if body is Wolf:
		return body in world.enemies and body.can_receive_swirl()
	return (body in world.trees and body.phase == "rooted") or (body in world.rocks and body.phase == "seated")

func _focus(world) -> Node3D:
	var context = world.context
	var id: String = context.selected()
	if id.is_empty(): return null
	var kind: String = context.descriptor.kind
	if kind == "enemy" or (kind == "gather" and world.player_character() == MIDNIGHT):
		var body = context.field_targets.get(id)
		if is_instance_valid(body): return body
	return null

func _aim(world, dt: float) -> bool:
	var delta: Vector3 = (target.global_position - world.actor.global_position).slide(Vector3.UP)
	if delta.is_zero_approx(): return true
	var heading: = atan2(delta.x, delta.z)
	world.actor.rotation.y = rotate_toward(world.actor.rotation.y, heading, dt * 12.0)
	return absf(angle_difference(world.actor.rotation.y, heading)) < 0.16

func _step_actor(world, displacement: Vector3) -> void :
	if displacement.is_zero_approx(): return
	var old: Vector3 = world.actor.global_position
	world.actor.move_and_collide(displacement)
	world.previous_dry_position = old
	world.constrain_private_snow_travel()

func _root_point(world, at: Vector3) -> Vector3:
	var lead: = (target_velocity * (Motion.CONTACT - ROOT_WARNING) * float(Motion.CLIPS[ROOT][0])).limit_length(1.72)
	var predicted: = at + lead
	var feet: Vector3 = world.actor.global_position
	var distance: = at.distance_to(feet)
	if distance >= 1.6 and predicted.distance_to(feet) < 1.6:
		predicted = feet + feet.direction_to(at) * 1.6
	return predicted if world.field_env.travel_clear(at, predicted) else at

func _impact(world, origin: Vector3, at: Vector3, vine_blocked: bool) -> bool:
	if not _valid(world, target) or not at.is_finite(): return false
	if release.is_finite() or action == VINE:
		if flight_blocked or vine_blocked: return false
	elif _blocked_at(world, origin, at, target).is_finite(): return false
	if not target_is_hostile:
		return world.roster_resource_contact(target, origin, at)
	if action == ROOT:
		var distance: = (destination - target.global_position).slide(Vector3.UP).length()
		if distance > ROOT_RADIUS + 0.22 * target.size_factor(): return false
	elif action not in [SHADOW, KISS, RETREAT, VINE]:
		var reach: = Effects.STOMP_RADIUS if action == STOMP else 0.91
		if (at - origin).slide(Vector3.UP).length() > reach: return false
	if not target.receive_hit(1, world.actor.global_position, action in [VINE, ROOT]):
		return false
	if target.hp > 0:
		match action:
			KISS, RETREAT: target.apply_roster_poison()
			VINE:
				if combo == "Thorn Retreat":
					target.push_from_roster(incoming)
			ROOT: target.apply_roster_pin()
	world._record_field_event("roster_enemy_contact", at)
	return true

func advance(world, dt: float) -> void :
	if not enabled(world): return
	if not available(world) or world.runner_requested_motion or world.hurt_time > 0.0 or world.actor.velocity.length() >= 0.2:
		if not action.is_empty():
			world._record_field_event("roster_cancel_" + String(action), world.actor.global_position)
		reset(world)
		return
	cooldown = maxf(0.0, cooldown - dt)
	if action.is_empty():
		if cooldown > 0.0: return
		var body: = _focus(world)
		if _valid(world, body): _select(world, body)
		else: return
	var focus_kind: String = world.context.descriptor.get("kind", "")
	if not target_is_hostile and (focus_kind not in ["", "gather"] or world.context.selected() == world.fuel_salvage.ID):
		reset(world)
		return
	if phase == 0.0:
		if not _valid(world, target):
			reset(world)
			return
		if not _aim(world, dt): return
		incoming = world.actor.global_basis.z.normalized()
	elif phase < 0.4 and action not in [&"spinning_backfist", RETREAT] and target_is_hostile and _valid(world, target):
		_aim(world, dt)
		incoming = world.actor.global_basis.z.normalized()
	var before: = phase
	var clip: Array = Motion.CLIPS[action]
	phase = minf(1.0, phase + dt / float(clip[0]))
	var projectile: = action in [SHADOW, KISS, RETREAT]
	var contact_phase: = Effects.ARRIVAL if projectile else Motion.CONTACT
	var melee: = not projectile and action not in [VINE, ROOT, STOMP]
	var contact_open: = contact_phase - 0.045 if melee else contact_phase
	var contact_end: = contact_phase + 0.085 if melee else contact_phase
	var palm: Vector3 = world.player_wardrobe.roster_motion.palm(clip[5])
	if clip[6] >= 0 and not projectile:
		palm = world.player_wardrobe.roster_motion.ankle(clip[6])
	if action == RETREAT:
		var step: = smoothstep(0.38, 0.79, phase) - smoothstep(0.38, 0.79, before)
		_step_actor(world, - incoming * 0.46 * step)
	elif action == &"advancing_punch":
		var step: = smoothstep(0.18, 0.57, phase) - smoothstep(0.18, 0.57, before)
		_step_actor(world, incoming * 0.43 * step)
	elif action == &"side_step_kick":
		var step: = smoothstep(0.16, 0.59, phase) - smoothstep(0.16, 0.59, before)
		_step_actor(world, (incoming * 0.3 + incoming.cross(Vector3.UP) * 0.18) * step)
	if phase >= Motion.CONTACT and before < Motion.CONTACT and projectile:
		release = palm
		flight_at = release
		world._record_field_event("roster_release_" + String(action), release)
	var origin: = release if release.is_finite() else palm
	var valid_target: = is_instance_valid(target) and _valid(world, target)
	var needs_point: = not resolved and (projectile or action == VINE or phase >= contact_open)
	var point: = _point(world, target, origin) if valid_target and needs_point else Vector3.INF
	if action == ROOT:
		if valid_target and before < ROOT_WARNING:
			var at: = target.global_position
			target_velocity = target_velocity.lerp((at - last_target_position) / dt, 0.5)
			last_target_position = at
			destination = _root_point(world, at)
	elif action == STOMP:
		if before < contact_phase: destination = Vector3(palm.x, world.actor.global_position.y, palm.z)
	elif point.is_finite():
		destination = point
	elif not destination.is_finite():
		destination = palm + incoming * COMBAT_RANGE
	if projectile and before < contact_phase: _step_flight(world)
	var show_vine: = action == VINE and phase > 0.3 and phase < 0.94
	var vine_blocked: = _step_vine(world, palm) if show_vine else false
	if not resolved and phase >= contact_open:
		landed = _impact(world, origin, point, vine_blocked)
		if landed or phase >= contact_end:
			resolved = true
			var result: = "roster_hit_" if landed else "roster_miss_"
			var resolution_point: = flight_at if flight_blocked else (vine_path[-1] if vine_blocked else destination)
			world._record_field_event(result + String(action), resolution_point)
	world.player_wardrobe.present_roster_pose(action, phase, destination, landed, release, flight_at, vine_path, 
		palm if show_vine else Vector3.INF)
	if phase >= 1.0:
		var next: = _focus(world)
		if index + 1 < sequence.size() and next is Wolf and _valid(world, next):
			index += 1
			_begin_clip(world, next)
		else:
			reset(world)
			cooldown = RECOVERY

func feedback() -> String:
	if action.is_empty() or phase <= 0.0: return ""
	var title: = "Shadow Batarang" if action == SHADOW else String(action).capitalize()
	return title if not resolved or landed else title + " · Miss"
