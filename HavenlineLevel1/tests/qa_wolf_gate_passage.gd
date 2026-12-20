extends "res://tests/qa_gate_corner_controls.gd"

const TEST := "res://tests/qa_wolf_gate_passage.gd"
const Progress := preload("res://field_progression.gd")
var checks := {}
var witnessed_bites := 0
var previously_healthy := 0
var bite_cost := 0
var expect_early_kill := false

func _initialize() -> void:
	if not Profile.isolated(self, TEST):
		run.call_deferred()

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera = field.camera
	origin = root.get_visible_rect().size * Vector2(.3, .72)
	for tick in 4:
		await physics_frame
	pay("center_hearth")
	field._apply_hearth(true, false)
	for id in ["expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2"]:
		pay(id)
	for tick in 6:
		await physics_frame
	var want_east := expect_early_kill or OS.get_environment("HAVENLINE_THREAT_GATE") != "south"
	if want_east:
		var ready := await start_level_eleven(1)
		if not ready:
			push_error("Wolf gate fixture needs the commissioned East gate")
			quit(1)
			return
		# The earned L10 fixture has seven axes. The approved damage ladder
		# lets two of its 4-damage hits kill this 8 HP hunter before a bite.
		# Keep the pursuit fixture live with a lower paid rung.
		if expect_early_kill:
			checks["the runner uses the seven-axe loadout"] = field.inventory.equipped_axes() == 7
		else:
			var upgrade: String = Progress.ADDITIONAL_AXES[1]
			for kind: String in field.inventory.paid[upgrade]:
				field.inventory.paid[upgrade][kind] = 0
			field.inventory.build_order.erase(upgrade)
			# vc26 (Kaleb): each orbiting blade now hits independently, so the five-axe
			# rung kills this 8 HP hunter before its first bite. Step down to the
			# preceding three-axe rung to keep this a live pursuit-and-bite fixture.
			var previous_rung: String = Progress.ADDITIONAL_AXES[0]
			for kind: String in field.inventory.paid[previous_rung]:
				field.inventory.paid[previous_rung][kind] = 0
			field.inventory.build_order.erase(previous_rung)
			field.character_kit.set_count(field.inventory.equipped_axes())
			checks["the runner uses the three-axe loadout"] = field.inventory.equipped_axes() == 3
	var gate = field.gates[1 if want_east else 0]
	# The square alpha footprint now needs its corners clear. At 2.10 m
	# encounter restore silently discarded the alpha, leaving a regular wolf.
	var hunter_at: Vector3 = gate.to_global(Vector3(0,0,2.8 if want_east else 4.1))
	# Restore a valid encounter with an alpha parked at the outer lip.
	# The other live pack members start far enough outside to identify the
	# damage from this particular wolf. All hunters keep normal AI and physics.
	var encounter: Dictionary = field.encounters.snapshot()
	var other_count: int = maxi(0, encounter.live.size() - 1)
	for i in other_count:
		var row: Array = encounter.live[i]
		var territory: Vector3 = gate.to_global(Vector3(-9. + i * 4.,0,23.))
		encounter.live[i] = [row[0],row[1],row[2],territory.x,territory.z,territory.x,territory.z]
	if encounter.live.is_empty():
		encounter.serial += 1
		encounter.live.append([encounter.serial])
	var id: int = encounter.live.back()[0]
	encounter.live[-1] = [id,true,preload("res://field_enemy.gd").BOSS_HEALTH,hunter_at.x,hunter_at.z,hunter_at.x,hunter_at.z]
	checks["normal encounter restore accepts the live pack"] = field.encounters.restore(encounter)
	var hunter: Node3D
	for wolf in field.enemies:
		if wolf.spawn_id == id and wolf.is_boss:
			hunter = wolf
			break
	if hunter == null:
		push_error("Encounter restore dropped the exact parked alpha")
		quit(1)
		return
	hunter.player_hit.connect(func(_amount):
		witnessed_bites += 1
		bite_cost += maxi(0, previously_healthy - int(field.player_hp)))
	checks["hunter starts legally outside sanctuary"] = field.encounters.outside(hunter_at,hunter.sanctuary_margin()) and hunter.global_position.is_equal_approx(hunter_at)
	if want_east:
		# Both square towers now cover the east exit. Use a raid-damaged
		# tower site for both loadouts so only the runner can kill the
		# hunter. Otherwise two bolts plus a single axe hit end pursuit.
		var raid = field.encounters.raids
		checks["east pursuit starts with the tower site down"] = raid.damage_site(
				"tower", raid.clock.hp("tower"), true) and raid.clock.is_down("tower")
	var start: Vector3 = gate.to_global(Vector3(0,0,-2.6))
	field.actor.global_position = start
	field.previous_dry_position = start
	field.actor.velocity = Vector3.ZERO
	field.actor.rotation.y = atan2(gate.global_basis.z.x,gate.global_basis.z.z)
	field.gait_motor.travel_speed = 0
	field.camera.position = start + field.camera_follow_offset
	field.player_hp = field.MAX_HP
	var outward: Vector3 = gate.global_basis.z
	var right: Vector3 = camera.global_basis.x
	var stick := Vector2(outward.dot(right),outward.dot(right.cross(Vector3.UP))).normalized()
	var nearest := INF
	var peak_step := 0.
	var still_ticks := 0
	var max_still := 0
	var solid_crossings := 0
	var hunter_crossed_fence := false
	var yielded := false
	var healthy_in_camp := true
	var ticks_to_far := 0
	var exception_at_exit := true
	var hp_at_first_bite: int = field.MAX_HP
	var bite_position := Vector3.INF
	var exited_well := false
	for tick in 270:
		var previous: Vector3 = field.actor.global_position
		previously_healthy = field.player_hp
		if exited_well and is_instance_valid(hunter):
			# Re-enter this hunter's bite reach in the field, even when another
			# member of the pack has reached the runner first.
			var toward: Vector3 = hunter.global_position - previous
			if toward.length() > 1.80:
				steer(Vector2(toward.dot(right),toward.dot(right.cross(Vector3.UP))).normalized())
			else:
				steer(Vector2.ZERO)
		else:
			steer(stick)
		await physics_frame
		var position: Vector3 = field.actor.global_position
		var depth: float = gate.to_local(position).z
		var distance: float = position.distance_to(previous)
		peak_step = maxf(peak_step,distance)
		if not exited_well:
			still_ticks = still_ticks+1 if distance < .0063 else 0
			max_still = maxi(max_still,still_ticks)
		if not field.field_env.travel_clear(previous,position,0.):
			solid_crossings += 1
		if field.field_env.is_inside_camp(position) and field.player_hp < field.MAX_HP:
			healthy_in_camp = false
		if is_instance_valid(hunter):
			nearest = minf(nearest,position.distance_to(hunter.global_position))
			hunter_crossed_fence = hunter_crossed_fence or field.field_env.is_inside_camp(hunter.global_position)
			yielded = yielded or field.actor.get_collision_exceptions().has(hunter.body)
			if witnessed_bites and field.player_hp < field.MAX_HP and not bite_position.is_finite():
				bite_position = position
				hp_at_first_bite = field.player_hp
		if not exited_well and depth>=5.2:
			exited_well = true
			ticks_to_far = tick+1
			exception_at_exit = is_instance_valid(hunter) and field.actor.get_collision_exceptions().has(hunter.body)
		if expect_early_kill and (not is_instance_valid(hunter) or hunter.hp <= 0):
			break
		if exited_well and witnessed_bites and field.player_hp < field.MAX_HP:
			break
	steer(Vector2.ZERO)
	if expect_early_kill:
		checks["seven paid axes kill the same live alpha before its first bite"] = witnessed_bites == 0 and (not is_instance_valid(hunter) or hunter.hp <= 0)
	else:
		checks["runner passes the parked live torso into the field"] = yielded and exited_well and ticks_to_far < 95
		checks["open gateway stays traversable at run speed"] = max_still < 12 and peak_step < .24 and nearest < 2.35
		checks["runner and wolf respect solid fence and safe camp"] = healthy_in_camp and not hunter_crossed_fence and solid_crossings == 0
		checks["open-field torso regains normal collision"] = exited_well and not exception_at_exit
		checks["same live hunter can pursue and damage the runner"] = witnessed_bites > 0 and bite_cost >= preload("res://field_enemy.gd").BOSS_BITE_DAMAGE and hp_at_first_bite < field.MAX_HP and not field.field_env.is_inside_camp(bite_position)
	print("LIVE_GATE_HUNTER ",JSON.stringify({"gate":gate.gate_id,"checks":checks,"metrics":{"ticks_to_5_2m":ticks_to_far,"maximum_still_ticks":max_still,"maximum_step_m":peak_step,"nearest_m":nearest,"solid_crossings":solid_crossings,"wolf_bites":witnessed_bites,"hp_lost_to_this_wolf":bite_cost,"hp_after_first_bite":hp_at_first_bite,"max_hp":field.MAX_HP,"wolves":field.enemies.size()}}))
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Profile.drain_field_audio(self,field)
	field.free()
	quit(int(checks.values().has(false)))
