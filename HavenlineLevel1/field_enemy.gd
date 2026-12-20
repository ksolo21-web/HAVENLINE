extends Node3D
const Finish = preload("res://field_finishes.gd")

signal player_hit(damage: int)
signal damaged(amount: int)
signal defeated(at: Vector3)
const Pressure := preload("res://field_camp_pressure.gd")
const Ground := preload("res://enemy_idle_ground.gd")
const Art = preload("res://field_art.gd")
const ApprovedTools := preload("res://weapon_orbit.gd")
const MAX_HEALTH: = 3
const BOSS_HEALTH: = 8
const BITE_DAMAGE: = 2
const BOSS_BITE_DAMAGE: = 4
var is_boss: = false
var spawn_id: = 0
var raid_member: = false
var aim_role: = "player"
var pressure_type := ""
var pressure_target := ""
var _pressure_kind := {}

# Configure before adding to the tree. A pool can reuse one visual per type.
func set_pressure_type(id: String) -> bool:
	if visual or not Pressure.data.enemy_types.has(id): return false
	pressure_type = id
	_pressure_kind = Pressure.data.enemy_types[id]
	raid_member = true
	is_boss = id == "alpha_wolf"
	return true

func chase_speed() -> float:
	return _pressure_kind.get("speed", CHASE_SPEED)

func site_damage() -> int:
	return _pressure_kind.get("site_dmg", 0)

func player_damage() -> int:
	return _pressure_kind.get("player_dmg", BOSS_BITE_DAMAGE if is_boss else BITE_DAMAGE)

func size_factor() -> float:
	return float(_pressure_kind.stand_in.scale) if not _pressure_kind.is_empty() else (1.58 if is_boss else 1.0)

func sanctuary_margin() -> float:
	return 1.25 * size_factor()

func max_hp() -> int:
	return _pressure_kind.get("hp", BOSS_HEALTH if is_boss else MAX_HEALTH)

const WALK_SPEED: = 1.35
const CHASE_SPEED: = 3.65
const NOTICE_RADIUS: = 14.0
const LEASH: = 29.0
const GIVE_UP_RADIUS: = 19.0
const STRIKE_START: = 2.14
const BITE_RANGE: = 1.52
const STALK_STOP: = 1.66
const CONTACT_DISTANCE: = 1.35

const BITE_DURATION: = 0.26
const JAW_CONTACT: = 0.17
const ALPHA_BITE_DURATION: = 0.32

func _brace_duration() -> float:
	return float(_pressure_kind.tell_f) / 60.0 if not _pressure_kind.is_empty() else (0.45 if is_boss else 0.3)

func _bite_duration() -> float:
	return ALPHA_BITE_DURATION if is_boss else BITE_DURATION

func _recovery_duration() -> float:
	return float(_pressure_kind.cycle_s) - _brace_duration() - _bite_duration() if not _pressure_kind.is_empty() else (0.91 if is_boss else 0.76)
var hp: = MAX_HEALTH
var state: = "guard"
var last_turn: = -1
var last_blade_turns: = {}
var timer: = 0.0
var hurt_timer: = 0.0
var body: AnimatableBody3D
var health_bar: Sprite3D
var health_bar_return: Tween
enum Mark{NONE, PURSUIT, STRIKE}
var health_mark: = Mark.NONE
var _health_key: = Vector3i(-1, -1, -1)
static var _health_textures: Dictionary[Vector3i, ImageTexture] = {}
var hit_surface: TriangleMesh
var target: Node3D
var visual: Node3D
var surface: MeshInstance3D
var animator: AnimationPlayer
var home: Vector3
var patrol_wait: = 0.0
var patrol_leg: = 0
var patrol_goal: = Vector3.ZERO
var attack_direction: = Vector3.FORWARD
var bite_landed: = false
var flank_sign: = 0.0
var gate_runner: CharacterBody3D
var gate_axis := Vector3.ZERO
var pursuing: = false
var route_clock: = 0.0
var route_destination: = Vector2.INF
var route_stage: = -1
var waypoints: = PackedVector2Array()
var configured: = false
var active: = true
var poison_ticks: = 0
var poison_clock: = 0.0
var pin_clock: = 0.0
var roster_push: = Vector3.ZERO
const POISON_INTERVAL: = 0.42
static var _surface_cache: Dictionary = {}
var _tint: ShaderMaterial

func _init() -> void :
	add_to_group("swirl_hostiles")

func _ready() -> void :
	_setup_visual()

var sack_empty: Node3D
var sack_loaded: Node3D
var carrying_loot := false
var gate_away := 0.0
## Spec §2a. Kept apart from the sack mesh so a death pose can hide the sack
## and the raid loop can still refund the units.
var loot_kind := ""
var loot_amount := 0

func _native_pressure_body() -> bool:
	return _pressure_kind.has("model_scale")

func _make_visual() -> Node3D:
	if _pressure_kind.is_empty():
		return Art.make("wolf", 2.4 * size_factor())
	var scene := load(String(_pressure_kind.model_path)) as PackedScene
	if scene == null: return null
	var model := scene.instantiate() as Node3D
	if _native_pressure_body():
		model.scale *= float(_pressure_kind.model_scale)
		return model
	# Wolf rigs retain their authored ground datum and horizontal fit.
	var boxes: Array[AABB] = []
	Art._bounds(model, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		model.free()
		return null
	var bounds := boxes[0]
	for box: AABB in boxes.slice(1):
		bounds = bounds.merge(box)
	var fit := 2.4 * size_factor() / maxf(bounds.size.x, bounds.size.z)
	var anchor := Node3D.new()
	var ground := Node3D.new()
	anchor.name = "Wolf"
	ground.name = "GroundedModel"
	anchor.add_child(ground)
	ground.add_child(model)
	ground.scale = Vector3.ONE * fit
	ground.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * fit
	return anchor

func _socket(id: String) -> Node3D:
	var socket := visual.find_child(id, true, false) as Node3D
	if socket: return socket
	var rig := visual.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	if rig == null or rig.find_bone(id) < 0: return null
	var attachment := BoneAttachment3D.new()
	attachment.name = id
	attachment.bone_name = id
	rig.add_child(attachment)
	return attachment

func _attach_pressure_art() -> void:
	match pressure_type:
		"raider":
			var socket := _socket("Socket_Weapon_R")
			if socket == null: return
			var weapon := ApprovedTools.AXE.instantiate() as Node3D
			weapon.name = "RaiderAxe"
			socket.add_child(weapon)
			weapon.rotation_degrees.z = 164.0
			weapon.scale = Vector3.ONE * .48
			weapon.position = -(weapon.basis * Vector3(.484, -.54, 0.))
		"pilferer":
			var socket := _socket("Socket_Sack")
			if socket == null: return
			var source := load(String(_pressure_kind.sack_path)) as PackedScene
			if source == null: return
			var sacks := source.instantiate() as Node3D
			socket.add_child(sacks)
			sacks.scale = Vector3.ONE * float(_pressure_kind.sack_scale)
			sack_empty = sacks.find_child("SackEmpty", true, false) as Node3D
			sack_loaded = sacks.find_child("SackLoaded", true, false) as Node3D
			set_loot_loaded(false)

func set_loot_loaded(loaded: bool) -> void:
	carrying_loot = loaded
	if sack_empty: sack_empty.visible = not loaded
	if sack_loaded: sack_loaded.visible = loaded

func grab_loot() -> void:
	if pressure_type != "pilferer": return
	state = "grab"
	timer = animator.get_animation("Grab").length
	_play("Grab", true)

func finish_grab(loaded: bool) -> void:
	if pressure_type != "pilferer": return
	set_loot_loaded(loaded)
	state = "flee"
	_play("Run")

func _setup_visual() -> void :
	if visual: return
	hp = max_hp()
	visual = _make_visual()
	if not visual: return
	add_child(visual)
	# Spec spawn path: Forge's idle correction once the model is in the tree,
	# so the Idle clip's feet sit on the ground (enemy_idle_ground.gd).
	var subject: Node3D = visual
	var grounded := visual.find_child("GroundedModel", true, false)
	if grounded and grounded.get_child_count() > 0:
		subject = grounded.get_child(0)
	Ground.correct_idle(subject, pressure_type)
	body = AnimatableBody3D.new()
	body.name = "WolfTorso"
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var torso: = CapsuleShape3D.new()
	torso.radius = 0.39 * size_factor()
	torso.height = 1.68 * size_factor()
	var shape: = CollisionShape3D.new()
	shape.shape = torso
	shape.position = Vector3(0, 0.76, 0.04) * size_factor()
	shape.rotation.x = PI * 0.5
	body.add_child(shape)
	var meshes: = visual.find_children("*", "MeshInstance3D", true, false)
	var max_volume: = -1.0
	for entry in meshes:
		var part: = entry as MeshInstance3D
		if part.mesh:
			var volume: = part.get_aabb().get_volume()
			if volume > max_volume:
				surface = part
				max_volume = volume
	var players: = visual.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animator = players[0] as AnimationPlayer

		animator.deterministic = true
		for clip in animator.get_animation_list():
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if clip in ["Idle", "Walk", "Run"] else Animation.LOOP_NONE
	if surface:
		if not _pressure_kind.is_empty():
			var tint := Color(_pressure_kind.stand_in.tint)
			if tint != Color.WHITE:
				for i in surface.mesh.get_surface_count():
					var paint := surface.get_active_material(i) as BaseMaterial3D
					if paint == null: continue
					var tinted := paint.duplicate() as BaseMaterial3D
					tinted.albedo_color *= tint
					surface.set_surface_override_material(i, tinted)
		if not _surface_cache.has(surface.mesh): _surface_cache[surface.mesh] = surface.mesh.generate_triangle_mesh()
		hit_surface = _surface_cache[surface.mesh]
	health_bar = Sprite3D.new()
	health_bar.name = "WolfHealth"
	health_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_bar.shaded = false
	health_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	health_bar.pixel_size = 0.0095
	health_bar.position.y = float(_pressure_kind.get("health_y_m", 1.78 * size_factor()))
	health_bar.pixel_size *= 1.32 if is_boss else 1.0
	add_child(health_bar)
	_attach_pressure_art()
	_refresh_health()
	_tint = Finish.tinted(Finish.FLASH, Color(1.0, 0.36, 0.18, 0.36))
	_play("Idle")

func _current_mark() -> Mark:
	if not active or not pursuing or hp <= 0 or aim_role != "player" or not is_instance_valid(target):
		return Mark.NONE
	if global_position.distance_squared_to(_target_point()) > GIVE_UP_RADIUS * GIVE_UP_RADIUS:
		return Mark.NONE
	if state == "windup":
		return Mark.STRIKE
	if state == "lunge" and not bite_landed:
		var contact_time: = _bite_duration() * JAW_CONTACT / BITE_DURATION
		if _bite_duration() - timer < contact_time:
			return Mark.STRIKE
	if state in ["stalk", "stagger", "recover", "guard", "lunge"]:
		return Mark.PURSUIT
	return Mark.NONE

static func _draw_mark(pixels: Image, mark: Mark) -> void :


	var edge: = Color("#17222b")
	var paper: = Color("#fff7df")
	for y in range(1, 32):
		for x in range(1, 32):
			var dx: = absi(x - 16)
			if mark == Mark.PURSUIT:
				var distance: = dx + absi(y - 16)
				if distance <= 15:
					pixels.set_pixel(x, y, paper if distance <= 10 and distance >= 4 else edge)
			else:
				var span: = (y - 1) * 0.52
				if dx <= span and y <= 30:
					var inside: = dx <= (y - 7) * 0.52 and y <= 26
					var exclamation: = dx <= 2 and ((y >= 13 and y <= 20) or (y >= 23 and y <= 25))
					pixels.set_pixel(x, y, paper if inside and not exclamation else edge)

func _health_pixels() -> Image:
	var marked: = health_mark != Mark.NONE
	var pixels: = Image.create_empty(144 if marked else 72, 32 if marked else 8, false, Image.FORMAT_RGBA8)
	pixels.fill(Color.TRANSPARENT)

	var origin: = Vector2i(36, 12) if marked else Vector2i.ZERO
	pixels.fill_rect(Rect2i(origin, Vector2i(72, 8)), Color("#17222b"))
	pixels.fill_rect(Rect2i(origin + Vector2i(2, 2), Vector2i(68, 4)), Color("#25333b"))
	if hp > 0:
		pixels.fill_rect(Rect2i(origin + Vector2i(2, 2), Vector2i(roundi(68.0 * hp / max_hp()), 4)), Color("#ffb953") if is_boss else Color("#58de6c"))
	if marked: _draw_mark(pixels, health_mark)
	return pixels

func _refresh_health() -> void :
	if not health_bar: return
	health_mark = _current_mark()
	health_bar.visible = hp > 0
	var key: = Vector3i(max_hp(), hp, int(health_mark))
	if key == _health_key: return
	_health_key = key
	if not _health_textures.has(key):
		_health_textures[key] = ImageTexture.create_from_image(_health_pixels())
	health_bar.texture = _health_textures[key]

func clear_owl_strike_from_health_bar(lateral: float) -> void :
	if not health_bar or hp <= 0: return
	if health_bar_return: health_bar_return.kill()
	health_bar.offset.x = lateral / health_bar.pixel_size
	health_bar_return = create_tween()
	health_bar_return.tween_property(health_bar, "offset:x", 0.0, 0.23).set_delay(0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func contact_segment(a: Vector3, b: Vector3, _radius: float = 0.0) -> bool:
	if not can_receive_swirl() or not hit_surface: return false
	return not hit_surface.intersect_segment(surface.to_local(a), surface.to_local(b)).is_empty()

func _play(clip: String, restart := false) -> void:
	if not animator: return
	if _native_pressure_body():
		if clip == "Fall": clip = "Death"
		elif clip == "Hurt":
			clip = "Hit"
			restart = true
		elif clip == "Walk" and state == "stalk": clip = "Run"
	if not animator.has_animation(clip): return
	var pace := 1.0
	if clip == "Walk" and state == "stalk": pace = chase_speed() / WALK_SPEED
	if clip == "Run" and state == "flee" and carrying_loot:
		pace = float(_pressure_kind.flee_speed_scale)
	animator.speed_scale = pace
	if restart:
		animator.stop()
	if animator.current_animation != clip:
		animator.play(clip, 0.0 if restart else 0.1)

func _attack_pose(clip: String, elapsed_fraction: float) -> void:
	if not animator: return
	if _pressure_kind.has("attack_impact_fraction"):
		var brace := _brace_duration()
		var bite := _bite_duration()
		var cycle: float = _pressure_kind.cycle_s
		var impact_time := brace + bite * JAW_CONTACT / BITE_DURATION
		var elapsed := elapsed_fraction * brace
		if clip == "Bite": elapsed = brace + elapsed_fraction * bite
		if clip == "Recover": elapsed = brace + bite + elapsed_fraction * _recovery_duration()
		var impact: float = _pressure_kind.attack_impact_fraction
		elapsed_fraction = (lerpf(0.0, impact, elapsed / impact_time) if elapsed <= impact_time
			else lerpf(impact, 1.0, inverse_lerp(impact_time, cycle, elapsed)))
		clip = "Attack"
	if not animator.has_animation(clip): return
	if animator.current_animation != clip:
		animator.play(clip, 0.0)
	animator.speed_scale = 0.0
	animator.seek(animator.get_animation(clip).length * clampf(elapsed_fraction, 0.0, 1.0), true)

func configure(player: Node3D) -> void :
	target = player
	home = global_position
	patrol_wait = 1.6 + 0.34 * (spawn_id % 5)
	configured = true
	_setup_visual()

func retarget(next: Node3D, role: String) -> void :
	if target == next and aim_role == role:
		return
	flank_sign = 0.0
	pursuing = false
	route_destination = Vector2.INF
	target = next
	aim_role = role
	_refresh_health()

func contact_mesh() -> MeshInstance3D:
	return surface

func can_receive_swirl() -> bool:
	return active and configured and hp > 0 and is_visible_in_tree() and is_instance_valid(surface)

func take_swirl_hit(turn: int, amount: int = 1, blade: int = -1) -> bool:
	if not can_receive_swirl(): return false
	if blade >= 0:
		if int(last_blade_turns.get(blade, -1)) >= turn: return false
		last_blade_turns[blade] = turn
		last_turn = maxi(last_turn, turn)
		return receive_hit(amount)
	if turn <= last_turn: return false
	last_turn = turn
	return receive_hit(amount)

func receive_hit(amount: int = 1, impact: Vector3 = Vector3.ZERO, interrupt_windup: = false) -> bool:
	if amount <= 0 or not can_receive_swirl(): return false
	var loss: = mini(hp, amount)
	hp -= loss
	damaged.emit(loss)
	hurt_timer = 0.16
	if surface: surface.material_overlay = _tint
	if hp == 0:
		clear_gate_passage()
		_refresh_health()
		state = "defeated"
		if body: body.collision_layer = 0
		timer = float(_pressure_kind.get("death_hide_s", 0.72))
		set_loot_loaded(false)
		_play("Fall", _native_pressure_body())
		defeated.emit(global_position)
	elif _native_pressure_body() or state not in ["windup", "lunge"] or (interrupt_windup and state == "windup"):
		state = "stagger"
		timer = 0.18
		if impact != Vector3.ZERO:
			_face(impact - global_position, 0.1)
		_play("Hurt", _native_pressure_body())
	_refresh_health()
	return true

func apply_roster_poison() -> void :
	if poison_ticks == 0: poison_clock = POISON_INTERVAL
	poison_ticks = 3

func apply_roster_pin() -> void :
	pin_clock = 0.68
	state = "stagger"
	timer = pin_clock
	_play("Hurt")

func push_from_roster(direction: Vector3) -> void :
	if state == "stagger": roster_push = direction * 0.38

func _face(direction: Vector3, dt: float) -> void :
	if direction.length_squared() > 1e-05:
		rotation.y = rotate_toward(rotation.y, atan2(direction.x, direction.z), 7.4 * dt)

func _move(direction: Vector3, distance: float, sweep: Callable) -> bool:
	var next: = global_position + direction * distance
	next.y = home.y
	if not sweep.is_valid() or sweep.call(global_position, next):
		global_position = next
		return true
	return false

func _pursue(toward: Vector3, step: float, sweep: Callable) -> void :
	if _move(toward, step, sweep): return

	var side: = 1.0 if spawn_id % 2 == 0 else -1.0
	for angle: float in [0.76, - 0.76, 1.48, -1.48, 1.8, -1.8]:
		if _move(toward.rotated(Vector3.UP, angle * side), step, sweep): return

func _walk_to(goal: Vector3, dt: float, sweep: Callable, steer: Callable) -> void :
	var way: Vector3 = steer.call(self, goal) if steer.is_valid() else goal - global_position
	if way.length_squared() > 0.0001:
		_face(way, dt)
		var pace := chase_speed() if state == "return" and global_position.distance_squared_to(home) > 7.0 * 7.0 else WALK_SPEED
		_pursue(way.normalized(), minf(way.length(), dt * pace), sweep)
	_play("Walk")

func _watch_ground(dt: float, sweep: Callable, steer: Callable) -> void :


	if state == "patrol":
		if timer <= 0 or global_position.distance_squared_to(patrol_goal) < 0.12 * 0.12:
			state = "return"
		else:
			_walk_to(patrol_goal, dt, sweep, steer)
			return
	if global_position.distance_squared_to(home) > 0.04 * 0.04:
		state = "return"
		_walk_to(home, dt, sweep, steer)
		return
	if state != "guard":
		patrol_wait = 1.55 + 0.28 * ((spawn_id + patrol_leg) % 5)
	state = "guard"
	_play("Idle")
	patrol_wait -= dt
	if patrol_wait > 0: return
	patrol_leg += 1
	var heading: = fmod(spawn_id * 2.39996 + patrol_leg * 2.12, TAU)
	patrol_goal = home + Vector3(cos(heading), 0, sin(heading)) * (1.45 + 0.23 * (spawn_id % 4))
	timer = 2.15
	state = "patrol"

func _target_point() -> Vector3:
	var host: = get_parent()
	if aim_role == "player" and is_instance_valid(host) and "snow_truck" in host:
		var truck = host.snow_truck
		if is_instance_valid(truck) and truck.mounted:
			return truck.nearest_hull_point(global_position)
	return target.global_position

func clear_gate_passage() -> void:
	if is_instance_valid(gate_runner) and is_instance_valid(body):
		gate_runner.remove_collision_exception_with(body)
	gate_runner = null
	gate_axis = Vector3.ZERO

func update_gate_passage(runner: CharacterBody3D, axis: Vector3) -> void:
	if not is_instance_valid(body): return
	if not axis.is_zero_approx() and gate_runner != runner:
		runner.add_collision_exception_with(body)
		gate_runner = runner
		flank_sign = 0.0
	elif gate_runner == runner and axis.is_zero_approx():
		var offset := global_position - runner.global_position
		var clearance := .84 * size_factor() + .43
		if Vector2(offset.x, offset.z).length_squared() > clearance * clearance:
			clear_gate_passage()
			flank_sign = 0.0
	gate_axis = axis

func advance(delta: float, sweep_allowed: Callable = Callable(), player_exposed: = true, steer: Callable = Callable(), strike_ready: Callable = Callable()) -> void :
	if not configured or not active or not is_instance_valid(target):
		_refresh_health()
		return
	var dt: = clampf(delta, 0.0, 0.08)
	route_clock -= dt
	hurt_timer = maxf(0.0, hurt_timer - dt)
	if hurt_timer <= 0.0 and surface and surface.material_overlay: surface.material_overlay = null
	timer = maxf(0.0, timer - dt)
	if state == "defeated":
		if visual and not _native_pressure_body(): visual.rotation.z = lerp_angle(visual.rotation.z, 0.94, minf(dt * 13, 1.0))
		if timer <= 0.0: hide()
		return
	if state in ["grab", "flee"]:
		return
	if poison_ticks > 0:
		poison_clock -= dt
		if poison_clock <= 0.0:
			poison_ticks -= 1
			poison_clock += POISON_INTERVAL
			receive_hit()
			if hp <= 0: return
	if pin_clock > 0.0:
		pin_clock = maxf(0.0, pin_clock - dt)
		return
	if not roster_push.is_zero_approx():
		var shift: = roster_push.limit_length(dt * 3.6)
		roster_push = roster_push - shift if _move(shift.normalized(), shift.length(), sweep_allowed) else Vector3.ZERO

	if not player_exposed: pursuing = false
	if not player_exposed and state in ["windup", "lunge", "stalk"]:
		state = "return"
		timer = 0.0
	var reach_bonus: = 0.54 if is_boss else 0.0
	var space: = global_position - _target_point()
	space.y = 0.0



	var in_passage := target == gate_runner and not gate_axis.is_zero_approx()
	var clearance: = (CONTACT_DISTANCE if state == "lunge" else STALK_STOP) + reach_bonus
	if space.length() < clearance:
		var away: = space.normalized() if space.length_squared() > 0.0025 else - global_basis.z
		_move(away, minf(clearance - space.length(), 5.8 * dt), sweep_allowed)
	for other in get_tree().get_nodes_in_group("swirl_hostiles"):
		if other == self or not other.can_receive_swirl(): continue
		var separation: Vector3 = global_position - other.global_position
		separation.y = 0.0
		var gap: = separation.length()
		var neighbor_gap: float = 0.405 * (size_factor() + other.size_factor()) if raid_member else sanctuary_margin() + other.sanctuary_margin()
		if gap > 0.01 and gap < neighbor_gap:
			_move(separation / gap, minf((neighbor_gap - gap) * 0.5, dt * 2.2), sweep_allowed)


	var sight: = get_viewport().get_camera_3d()


	var step_to_shoulder: = in_passage and state != "lunge"
	var flank_actor: = not raid_member or aim_role in ["player", "owl", "survivor"]
	var field_flank: = flank_actor and sight and state in ["guard", "stalk", "stagger"] and space.length() < 2.5
	if step_to_shoulder or field_flank:
		var right: = gate_axis if in_passage else sight.global_basis.x
		right.y = 0.0
		right = right.normalized()
		var lateral: = space.dot(right)
		if absf(flank_sign) < 0.1:
			flank_sign = signf(lateral) if absf(lateral) > 0.06 else (1.0 if get_index() % 2 == 0 else -1.0)
		var shoulder: = 1.25 if in_passage else 0.85
		var pace: = chase_speed() if in_passage else 2.2
		if lateral * flank_sign < shoulder:
			_move(right * flank_sign, minf(pace * dt, shoulder - lateral * flank_sign), sweep_allowed)
	elif space.length() > 3.0:
		flank_sign = 0.0
	var target_point: = _target_point()
	var offset: = target_point - global_position
	offset.y = 0.0
	var distance: = offset.length()
	var toward: = offset.normalized()
	match state:
		"stagger":
			if timer <= 0.0: state = "guard"
		"recover":
			_attack_pose("Recover", 1.0 - timer / _recovery_duration())
			if timer <= 0.0: state = "guard"
		"windup":
			_attack_pose("Brace", 1.0 - timer / _brace_duration())
			_face(toward, dt)
			attack_direction = toward
			if timer <= 0.0:
				state = "lunge"
				timer = _bite_duration()
				bite_landed = false
				_attack_pose("Bite", 0.0)
		"lunge":
			var duration: = _bite_duration()
			var elapsed: = duration - timer
			_attack_pose("Bite", elapsed / duration)
			_move(attack_direction, minf(4.6 * dt, maxf(0.0, distance - CONTACT_DISTANCE - reach_bonus)), sweep_allowed)
			var remaining: = _target_point() - global_position
			remaining.y = 0.0
			var contact_at: = duration * JAW_CONTACT / BITE_DURATION
			var crosses_contact: = elapsed >= contact_at and elapsed - dt < contact_at
			if crosses_contact and not bite_landed and player_exposed and remaining.length() <= BITE_RANGE + reach_bonus and (remaining.length_squared() < 0.01 or remaining.normalized().dot(attack_direction) > 0.55):
				bite_landed = true
				if player_damage() > 0: player_hit.emit(player_damage())
			if timer <= 0.0:
				state = "recover"
				timer = _recovery_duration()
				_attack_pose("Recover", 0.0)
		_:
			var local_pursuit: = distance <= (GIVE_UP_RADIUS if pursuing else NOTICE_RADIUS) and target.global_position.distance_to(home) <= LEASH
			pursuing = player_exposed and (raid_member or local_pursuit)
			if pursuing:
				if pressure_type != "pilferer" and distance <= STRIKE_START + reach_bonus + 0.025 and (not strike_ready.is_valid() or strike_ready.call(self, distance)):
					state = "windup"
					timer = _brace_duration()
					attack_direction = toward
					_attack_pose("Brace", 0.0)
				else:
					state = "stalk"
					var intercept: = target_point
					if target is CharacterBody3D and distance > 3.2:
						var velocity: = (target as CharacterBody3D).velocity.slide(Vector3.UP)
						intercept += velocity.limit_length(6.0) * minf(0.38, (distance - 3.2) * 0.08)
					var course: Vector3 = steer.call(self, intercept) if steer.is_valid() else intercept - global_position
					if course.length_squared() > 0.002:
						_face(course, dt)
						_pursue(course.normalized(), minf(course.length(), chase_speed() * dt), sweep_allowed)
					_play("Walk")
			else:
				_watch_ground(dt, sweep_allowed, steer)
	_refresh_health()

func reset_encounter() -> void :
	clear_gate_passage()
	hp = max_hp()
	state = "guard"
	last_turn = -1
	last_blade_turns.clear()
	timer = 0.0
	hurt_timer = 0.0
	poison_ticks = 0
	poison_clock = 0.0
	pin_clock = 0.0
	roster_push = Vector3.ZERO
	flank_sign = 0.0
	pursuing = false
	patrol_wait = 1.6 + 0.34 * (spawn_id % 5)
	patrol_leg = 0
	route_stage = -1
	waypoints.clear()
	active = true
	set_loot_loaded(false)
	if body: body.collision_layer = 1
	if configured: global_position = home
	if visual: visual.rotation.z = 0.0
	if surface: surface.material_overlay = null
	_refresh_health()
	show()
	_play("Idle")
