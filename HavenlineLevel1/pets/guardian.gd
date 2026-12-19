extends Node3D
## Only an equipped guardian has a physics callback. Contacts, routes and
## AnimationPlayer time are session-only. A restored pet always starts at rest.
var world
var service
var movement: Dictionary
var power: Dictionary
var bite: Dictionary
var player: AnimationPlayer
var skeleton: Skeleton3D
var jaw: int
var state := "idle"
var target: Node3D
var token := ""
var age := 0.0
var cooldown := 0.0
var search := 0.0
var struck := false
var second := false
var trail: Array[Vector3] = []

func install(host, owner_service) -> void:
	world = host
	service = owner_service
	var data: Dictionary = service.catalog
	movement = data.movement
	bite = data.bite
	power = data.power
	var model: Node3D = load(data.pets.pet_dog.model).instantiate()
	add_child(model)
	player = model.find_children("*","AnimationPlayer",true,false)[0]
	skeleton = model.find_children("*","Skeleton3D",true,false)[0]
	jaw = skeleton.find_bone("Jaw")
	var at: Vector3 = world.actor.global_position
	global_position = world.field_env.clip_travel(at,at+Vector3.RIGHT*movement.escort,movement.radius)
	_change("fallen" if service.hp()==0 else "idle")
	cooldown = power.reload

func _play(clip:String, rate:=1.0) -> void:
	# Godot strips the loop suffix during import.
	if not player.has_animation(clip): clip = clip.trim_suffix("_loop")
	if player.current_animation!=clip: player.play(clip)
	player.speed_scale = rate

func _change(next:String) -> void:
	age = 0
	state = next
	struck = false
	if next=="bite":
		_play("bite_lunge")
		player.seek(0,true)
	elif next not in ["follow","retrieve","intercept"]:
		_play("idle_loop")

func recall() -> void:
	token = ""
	target = null
	second = false
	cooldown = power.reload
	if state!="fallen": _change("recover")

func can_be_targeted() -> bool:
	return visible and state!="fallen" and not is_queued_for_deletion()

func apply_enemy_contact(enemy, damage:int) -> bool:
	if not can_be_targeted() or damage<=0 or not _valid(enemy) or global_position.distance_to(enemy.global_position)>bite.retaliation: return false
	service.set_hp(maxi(0,service.hp()-damage))
	recall()
	if not service.hp(): _change("fallen")
	world._persist_world()
	return true

func _valid(enemy) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy not in world.enemies or not enemy.can_receive_swirl(): return false
	if enemy.global_position.distance_to(world.actor.global_position)>movement.leash: return false
	if enemy.raid_member:
		if world.encounters.raids.clock.phase=="warning": return false
		if world.field_env.is_inside_camp(enemy.global_position) and not world.encounters.allows_inside_contact(enemy,global_position): return false
	elif not world.encounters.outside(enemy.global_position,enemy.sanctuary_margin()): return false
	return world.field_env.travel_clear(global_position,enemy.global_position,movement.radius)

func _seek() -> void:
	if cooldown<=0:
		for enemy in world.enemies:
			if not _valid(enemy): continue
			if not target or enemy.raid_member:
				target = enemy
				if enemy.raid_member: break
		if target:
			token = ""
			second = false
			_change("intercept")
			return
	if token or world.snow_truck.mounted: return
	for id in world.drops:
		var drop: Dictionary = world.drops[id]
		if drop.kind!="wood" or drop.age<movement.rest+drop.get("rest",0): continue
		if world.actor.global_position.distance_to(drop.at)>movement.pickup_range: continue
		if not world.field_env.travel_clear(global_position,drop.at,movement.radius): continue
		token = id
		_change("retrieve")
		return

func _face(at:Vector3) -> void:
	var dir := (at-global_position).slide(Vector3.UP)
	if not dir.is_zero_approx(): rotation.y = atan2(dir.x,dir.z)

func _step(at:Vector3, dt:float, stop:float) -> bool:
	var goal := Vector3(at.x,global_position.y,at.z)
	var distance := global_position.distance_to(goal)
	if distance<=stop or is_equal_approx(distance,stop): return true
	_face(goal)
	var run: bool = state=="intercept" or distance>movement.walk_distance
	var speed: float = movement.run if run else movement.walk
	var next := global_position.move_toward(goal,minf(speed*dt,distance-stop))
	if world.field_env.travel_clear(global_position,next,movement.radius):
		global_position = next
		_play("run_loop" if run else "walk_loop")
	else: _play("idle_loop")
	return false

func _strike() -> void:
	if struck: return
	struck = true
	if not _valid(target) or global_position.distance_to(target.global_position)>bite.reach: return
	player.seek(bite.contact,true)
	player.advance(0)
	var mouth := skeleton.to_global(skeleton.get_bone_global_pose(jaw).origin)
	var end := mouth+global_basis.z*float(bite.depth)-Vector3.UP*float(bite.radius)
	if not target.contact_segment(mouth-(end-mouth),end): return
	if target.receive_hit(power.damage,end,true):
		world.pet_assist.emit("pet_dog","fight")
		world._persist_world()

func _physics_process(delta:float) -> void:
	if world.is_physics_processing(): advance(delta)

func advance(dt:float) -> void:
	if not world.settlement_loop.can_transact() or world.settlement_loop.completion.active():
		recall()
		return
	dt = minf(dt,movement.step)
	age += dt
	cooldown = maxf(0,cooldown-dt)
	var leader: Vector3 = world.actor.global_position
	if state=="fallen":
		if age>=power.recover:
			service.set_hp(power.hp)
			_change("recover")
			world._persist_world()
		return
	if state=="recover":
		if age<bite.recover: return
		_change("idle")
	if state in ["intercept","pivot","bite"]:
		if not _valid(target):
			recall()
			return
		if state=="intercept":
			# The authored jaw travels 0.81 m at contact. Keep a bite radius
			# between it and the target centre so the muzzle meets the flank.
			var stance: float = bite.reach - bite.depth + bite.radius
			if _step(target.global_position,dt,stance):
				_face(target.global_position)
				_change("bite")
		elif state=="pivot":
			_face(target.global_position)
			if age>=bite.pivot:
				second = true
				_change("intercept")
		else:
			if age>=bite.contact: _strike()
			if age>=bite.clip:
				if second: recall()
				else: _change("pivot")
		return
	search -= dt
	if search<=0:
		search = movement.search
		_seek()
		if target: return
	if token:
		var drop: Dictionary = world.drops.get(token,{})
		if drop.is_empty() or leader.distance_to(drop.at)>movement.pickup_range or not world.field_env.travel_clear(global_position,drop.at,movement.radius):
			token = ""
		elif _step(drop.at,dt,movement.pickup_distance):
			if not world.snow_truck.mounted and world.carry.pickup(token,drop.kind,drop.at,drop.mesh.global_rotation.y):
				if world.inventory.collected.has(token): world._remove_drop(token)
				world.pet_assist.emit("pet_dog","work")
			token = ""
		else: return
	# Follow reachable steps of the player's trail instead of crossing walls.
	if world.field_env.travel_clear(global_position,leader,movement.radius):
		trail.clear()
	elif trail.is_empty() or trail.back().distance_to(leader)>movement.walk:
		trail.append(leader)
		if trail.size()>movement.trail: trail.pop_front()
	var goal := leader
	for i in range(trail.size()-1,-1,-1):
		if world.field_env.travel_clear(global_position,trail[i],movement.radius):
			goal = trail[i]
			trail = trail.slice(i)
			break
	state = "follow"
	if _step(goal,dt,movement.escort if goal==leader else movement.radius): _change("idle")
