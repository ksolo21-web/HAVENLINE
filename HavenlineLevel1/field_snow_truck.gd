extends Node3D

const Art = preload("res://field_snow_truck_art.gd")
const LooseArt = preload("res://field_art.gd")
const Progress = preload("res://field_progression.gd")
const FieldEnemy = preload("res://field_enemy.gd")
const Tuning = preload("res://field_progression.gd")
const BLADE_HIT_INTERVAL := Tuning.TRUCK_BLADE_HIT_INTERVAL
const BLADE_BOSS_HIT_INTERVAL := Tuning.TRUCK_BLADE_BOSS_HIT_INTERVAL
## Loom issue 4 follow-up: stones rest 0.4 s and fly, so each truck stone
## lives about 1 s. The parcels are pooled LooseArt pieces (taken and given
## back, never freed), so the visible cap is sized for several rocks in a row;
## stones past it skip the ground rest and fly straight in rather than being
## deleted. Only past the hard cap (or with reduced motion) is a parcel
## returned to the pool without a flight. Cargo is credited before any visual.
const MAX_BLADE_LOAD_VISUALS := 24
const HARD_BLADE_LOAD_VISUALS := 48
const BLADE_LOAD_FLIGHT_SECONDS := .45
const ResourceRock = preload("res://resource_rock.gd")
const MAX_HP := 80
const GARAGE_X := 7.475 # L27 vehicle.snow_truck axis, clear of Tower B.
const HALF_DOOR := 1.44
const BAY_WIDTH := 1.40
const BAY_DEPTH := 5.18
const VEHICLE_STOP_LAYER := 2
const FRONT := 2.38
const BACK := 1.48
const BODY_FRONT := 1.67
const HALF_WIDTH := 1.18
const BOARDING_REACH := 1.40
const BLADE_HALF_SPAN := Tuning.TRUCK_BLADE_HALF_SPAN
const BLADE_HEIGHT := .21
const BLADE_DEPTH := -1.78
const BLADE_RADIUS := .59
const BLADE_DAMAGE := Tuning.TRUCK_BLADE_DAMAGE
const MAX_SPEED := 8.2
const REVERSE_SPEED := 4.2
const TRACK_SPACING := .61
const PARK := Vector3(0,0,2.72)
const GARAGE_ALIGNMENT_POINT := Vector3(0,0,-3.68)

var world
var body: CharacterBody3D
var garage: Node3D
var art: Node3D
var door: StaticBody3D
var rear_stop: StaticBody3D
var control: HBoxContainer
var hud: VBoxContainer
var status: Label
var health: ProgressBar
var action: Button
var stow: Button
var mounted := false
var opening := 0.0
var drive_speed := 0.0
var wants_to_exit_bay := false
var bay_approach := ""
var bay_reverse := false
var wheel_angle := 0.0
var blade_angle := 0.0
var track_distance := 0.0
var damage_grace := 0.0
var blade_hits := {}
var blade_load_visuals := 0
var park_elapsed := 0.0
var actor_layer := 0
var actor_mask := 0
var loaded_totals: Dictionary = {}
var initialized := false
var held_buttons: Dictionary = {}
var collision_probe: PhysicsShapeQueryParameters3D
var eject_probe: PhysicsShapeQueryParameters3D
var vehicle_nonblocking_enemies: Dictionary = {}
# 0.10.8: seated rock banks the mounted truck drives through (rid -> weakref).
var vehicle_nonblocking_rocks: Dictionary = {}
# 0.10.8: Park button / auto-dock near the open garage door.
var auto_park := false
var park_button: Button

func install(host) -> void:
	world = host
	name = "SnowTruckWorkshop"
	_install_when_available()

func _needs_vehicle() -> bool:
	var request_level: int = Progress.Levels.VEHICLE_UNLOCK_LEVEL - 1
	return owned() or ready_garage() or int(world.inventory.settlement.level) >= request_level

func _install_when_available() -> void:
	if initialized: return
	var Delivery = Art.Delivery
	if not world.asset_delivery.available(Delivery.VEHICLES, Delivery.TRUCK, _needs_vehicle()): return
	if not ResourceLoader.exists(Delivery.GARAGE): return
	garage = Art.garage()
	garage.name = "FenceLineGarage"
	add_child(garage)
	garage.rotation.y = PI
	garage.position = Vector3(GARAGE_X,0,world.field_env.Catalog.palisade_z(world.field_env.Catalog.plan(27)))
	door = _wall(Vector3(0,1.12,0),Vector3(HALF_DOOR*2.0,2.24,.20))
	_wall(Vector3(-1.61,1.12,2.60),Vector3(.27,2.24,5.20))
	_wall(Vector3(1.61,1.12,2.60),Vector3(.27,2.24,5.20))
	rear_stop = _wall(Vector3(0,1.12,BAY_DEPTH+.10),Vector3(3.22,2.24,.20))
	rear_stop.name = "TruckOnlyBayStop"
	rear_stop.collision_mask = 0
	body = CharacterBody3D.new()
	body.name = "DriveableSnowTruck"
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	body.collision_mask = 0
	body.collision_layer = 0
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(HALF_WIDTH * 2.0,1.42, BODY_FRONT+BACK)
	var hull := CollisionShape3D.new()
	hull.shape = shape
	hull.position = Vector3(0,.72,(BACK-BODY_FRONT)*.5)
	body.add_child(hull)
	collision_probe = PhysicsShapeQueryParameters3D.new()
	collision_probe.shape = shape
	collision_probe.collision_mask = 1 | VEHICLE_STOP_LAYER
	collision_probe.exclude = [body.get_rid(),world.actor.get_rid()]
	eject_probe = PhysicsShapeQueryParameters3D.new()
	eject_probe.shape = world.actor_collider.shape
	eject_probe.collision_mask = 1
	eject_probe.exclude = collision_probe.exclude
	art = Art.truck()
	body.add_child(art)
	_install_hud()
	restore_scene()
	initialized = true
	if ready_garage():
		world.field_env.set_perimeter(world.inventory.world_transform.perimeter_stage(), false, true)

func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	wall.add_child(collider)
	garage.add_child(wall)
	wall.position = at
	return wall

func _install_hud() -> void:
	hud = VBoxContainer.new()
	hud.name = "SnowTruckControls"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.opening_hud.add_child(hud)
	hud.hide()
	hud.add_theme_constant_override("separation",6)
	hud.minimum_size_changed.connect(_place_hud.call_deferred)
	hud.visibility_changed.connect(_place_hud.call_deferred)
	world.get_viewport().size_changed.connect(_place_hud)
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_override("font",world.opening_hud.TYPE)
	status.add_theme_font_size_override("font_size",22)
	status.add_theme_color_override("font_color",Color("#f8fbff"))
	var banner:StyleBoxFlat = world.opening_hud._skin(Color("#203648"),Color("#588092"),10)
	banner.set_content_margin_all(5.)
	banner.content_margin_left = 10.
	banner.content_margin_right = 10.
	status.add_theme_stylebox_override("normal",banner)
	hud.add_child(status)
	health = ProgressBar.new()
	health.custom_minimum_size.y = 8
	health.show_percentage = false
	health.max_value = MAX_HP
	health.add_theme_stylebox_override("background",world.opening_hud._skin(Color("#294657"),Color("#3d6478"),4,false))
	health.add_theme_stylebox_override("fill",world.opening_hud._skin(Color("#69db96"),Color("#89e5ac"),4,false))
	hud.add_child(health)
	control = HBoxContainer.new()
	control.alignment = BoxContainer.ALIGNMENT_CENTER
	hud.add_child(control)
	action = Button.new()
	action.custom_minimum_size = Vector2(134,56)
	_style_truck_button(action,Color("#a15d22"),Color("#f7d994"),Color("#fff7e3"))
	action.focus_mode = Control.FOCUS_NONE
	control.add_child(action)
	action.pressed.connect(_context_action)
	stow = Button.new()
	stow.custom_minimum_size = Vector2(108,56)
	_style_truck_button(stow,Color("#fbf1e8"),Color("#c5bdbe"),Color("#142236"))
	stow.focus_mode = Control.FOCUS_NONE
	stow.text = "Load gear"
	control.add_child(stow)
	stow.pressed.connect(_secondary_action)
	park_button = Button.new()
	park_button.custom_minimum_size = Vector2(108,56)
	_style_truck_button(park_button,Color("#2f6f55"),Color("#9fe0b8"),Color("#f2fff7"))
	park_button.focus_mode = Control.FOCUS_NONE
	park_button.text = "Park"
	park_button.hide()
	control.add_child(park_button)
	park_button.pressed.connect(start_auto_park)

func _style_truck_button(button:Button,fill:Color,edge:Color,ink:Color) -> void:
	world.opening_hud._action(button,fill,edge,ink)
	for state_name in ["normal","hover","pressed","hover_pressed"]:
		var skin:StyleBoxFlat = button.get_theme_stylebox(state_name)
		skin.expand_margin_top = 0.
		skin.expand_margin_bottom = 0.

func _place_hud() -> void:
	if not is_instance_valid(hud) or not hud.is_visible_in_tree():return
	var safe:Rect2 = world.opening_hud._safe_rect()
	var target: float=world.opening_hud.min_touch_canvas()
	action.custom_minimum_size=Vector2(maxf(134.,target),maxf(56.,target))
	stow.custom_minimum_size=Vector2(maxf(108.,target),maxf(56.,target))
	var natural := hud.get_combined_minimum_size()
	var width := maxf(252.,natural.x)
	var above_dock:float = world.opening_hud.camp_dock.touch_height(safe)
	hud.size = Vector2(width,natural.y)
	hud.position = Vector2(safe.get_center().x - width*.5,safe.end.y - above_dock - natural.y - 12.)

func state() -> Dictionary:
	if world.inventory.has_method("vehicle_state"):
		return world.inventory.vehicle_state()
	return {}

func visible_cargo() -> Dictionary:
	return state().get("cargo", {}) if mounted or (initialized and parked()) else {}

func owned() -> bool:
	return world.inventory.complete(Progress.TRUCK)

func garage_footprint(boundary:float) -> Rect2:
	return Rect2(GARAGE_X-2.16,boundary-5.20,4.32,5.20)

func can_build() -> bool:
	if not world.camp_layout:return false
	var footprint := garage_footprint(world.field_env.Catalog.palisade_z(world.field_env.Catalog.plan(27))).grow(.12)
	for id in world.camp_layout.NAMES:
		if not world.camp_layout.owned(id):continue
		var at:Vector2 = world.camp_layout.center(id)
		if footprint.intersects(world.camp_layout.footprint(id,at)):return false
		for aisle:Rect2 in world.camp_layout.service_areas(id,at):
			if footprint.intersects(aisle):return false
	return true

func ready_garage() -> bool:
	return world.inventory.complete(Progress.GARAGE)

func garage_return_approach() -> Vector3:
	return garage.to_global(GARAGE_ALIGNMENT_POINT)

func garage_return_park() -> Vector3:
	return garage.to_global(PARK)

func garage_return_aligned() -> bool:
	var at := garage.to_local(body.global_position)
	return absf(at.x) < .55 and at.z > GARAGE_ALIGNMENT_POINT.z-.2 and at.z < BAY_DEPTH

func _river_clearance(basis: Basis) -> float:
	# The fore-aft chassis needs more lateral clearance while turning across
	# the ice. A truck facing along the crossing still fits its full body.
	return maxf(HALF_WIDTH,HALF_WIDTH*absf(basis.x.x) + BODY_FRONT*absf(basis.z.x))

func restore_scene() -> void:
	if not is_instance_valid(body): return
	wants_to_exit_bay = false
	bay_approach = ""
	garage.visible = ready_garage()
	var v := state()
	var has_wreck := not String(v.get("wreck","")).is_empty()
	body.visible = owned() and (int(v.get("hp",0))>0 or has_wreck)
	var driveable := body.visible and not has_wreck
	body.collision_layer = 1 if driveable else 0
	# Collision layers only determine who can find this body. A hidden or
	# wrecked truck must also stop scanning terrain/fence with its own mask.
	body.collision_mask = collision_probe.collision_mask if driveable else 0
	var at: Array = v.get("park",[])
	if at.size() == 3:
		body.position = Vector3(float(at[0]),0,float(at[1]))
		body.rotation.y = float(at[2])
		if garage.visible and body.visible:
			var local := garage.to_local(body.position)
			var hull := _garage_hull(body.position,body.basis)
			if absf(local.x)<BAY_WIDTH and local.z>0. and local.z<BAY_DEPTH and hull.end.y>BAY_DEPTH:
				body.position -= garage.global_basis.z * (hull.end.y-BAY_DEPTH)
				record_position()
		if world.river and body.visible:
			body.position = world.river.safe_feet(body.position,_river_clearance(body.basis))
			v.park = [body.position.x,body.position.z,body.rotation.y]
	else:
		_set_parked_transform()
	for child in garage.get_children():
		if child is StaticBody3D:
			child.collision_layer = (VEHICLE_STOP_LAYER if child == rear_stop else 1) if garage.visible else 0
	if has_wreck:
		Art.set_damage(art,1.)
		Art.set_load(art,{})
	elif body.visible:
		Art.set_damage(art,1.0-float(v.get("hp",0))/MAX_HP)
		Art.set_load(art,v.get("cargo",{}))
	if body.visible and world.actor.position.distance_to(body.position)<1.20:
		world.actor.position = _exit_position()

func _set_parked_transform() -> void:
	body.position = garage.to_global(PARK)
	body.rotation.y = garage.rotation.y

func set_purchased() -> void:
	var v := state()
	if v.is_empty(): return
	v.hp = MAX_HP
	v.purchases = maxi(1,int(v.purchases))
	v.wreck = ""
	_set_parked_transform()
	record_position()
	restore_scene()

func record_position() -> void:
	var v := state()
	if owned() and not v.is_empty() and body.visible:
		v.park = [snappedf(body.position.x,.002),snappedf(body.position.z,.002),snappedf(body.rotation.y,.001)]

func _exit_position() -> Vector3:
	var inside: bool = world.field_env.is_inside_camp(body.position)
	for offset in [Vector3(1.64,0,0), Vector3(-1.64,0,0), Vector3(0,0,2.05), Vector3(0,0,-2.94)]:
		var feet: Vector3 = body.to_global(offset)
		if world.field_env.is_inside_camp(feet) != inside: continue
		if world.river and not world.river.is_dry(Vector2(feet.x,feet.z),float(world.layout.actor_radius)): continue
		eject_probe.transform = Transform3D(world.actor.global_basis, feet) * world.actor_collider.transform
		if world.get_world_3d().direct_space_state.intersect_shape(eject_probe,1).is_empty():
			return feet
	return world.lifecycle.safe_start()

func _dismount() -> void:
	if not mounted: return
	mounted = false
	auto_park = false
	camp_glide = false
	_restore_rock_collisions()
	world.actor.collision_layer = actor_layer
	world.actor.collision_mask = actor_mask
	world.actor.position = _exit_position()
	world.actor.velocity = Vector3.ZERO
	world.previous_dry_position = world.actor.position
	world.hero_model.show()
	world.carry.rack.show()
	drive_speed = 0.0
	wants_to_exit_bay = false
	bay_approach = ""
	track_distance = 0.0
	world.clear_touch()
	if world.tracks: world.tracks.reset_actor(world.actor)

func _commit() -> bool:
	record_position()
	world._checkpoint_lifecycle()
	return not world.persist_blocked

func interact() -> bool:
	if not initialized or world.persist_blocked or not body.visible or world.reset_time > 0.: return false
	if mounted:
		_dismount()
		_commit()
		return true
	if not _in_boarding_reach():return false
	var v := state()
	if v.is_empty(): return false
	if not String(v.wreck).is_empty():
		if v.wreck == "inside" and not v.get("salvage",{}).is_empty():
			if world.inventory.vehicle_recover_salvage() and _commit():
				world._event("truck_salvage",body.position,"pickup_full")
			return true
		return false
	actor_layer = world.actor.collision_layer
	actor_mask = world.actor.collision_mask
	world.actor.collision_layer = 0
	world.actor.collision_mask = 0
	world.hero_model.hide()
	world.carry.rack.hide()
	world.character_kit.rest()
	world.clear_touch()
	world.actor.position = body.position
	mounted = true
	world._event("truck_enter",body.position,"gate")
	return true

func repair_or_replace() -> bool:
	if world.persist_blocked or not owned() or not ready_garage():return false
	if world.actor.position.distance_to(garage.to_global(PARK))>4.0:return false
	var v := state()
	if v.is_empty():return false
	if v.wreck != "":
		if not v.get("salvage",{}).is_empty(): return false
		if not world.inventory.vehicle_repurchase():return false
		set_purchased()
		if _commit(): world._event("truck_rebuy",body.position,"build")
		return true
	if int(v.hp)>=MAX_HP or not parked():return false
	var deficit := MAX_HP-int(v.hp)
	var price: Dictionary = world.inventory.costs[Progress.TRUCK]
	var bill := {}
	for kind: String in price:
		bill[kind] = ceili(0.35 * int(price[kind]) * deficit / float(MAX_HP))
	if world.inventory.vehicle_pay_repair(bill):
		v.hp = MAX_HP
		if _commit(): world._event("truck_repair",body.position,"build")
	return true

func load_player_goods() -> void:
	if mounted or world.persist_blocked or not _in_boarding_reach():return
	if state().get("wreck","")!="":return
	var did_load := false
	for kind in world.inventory.KINDS:
		did_load = world.inventory.vehicle_load_from_player(kind,world.carry.available_to_station(kind)) or did_load
	for kind in ["planks","blocks","meal","money"]:
		var goods: Dictionary = world.inventory.hand_goods()
		did_load = world.inventory.vehicle_load_from_player(kind,int(goods.get(kind,0))) or did_load
	if did_load:
		world.carry.sync(true)
		if _commit(): world._event("truck_load",body.position,"pickup_full")

func _hull_inside(test: Callable) -> bool:
	for x in [-HALF_WIDTH,HALF_WIDTH]:
		for z in [-FRONT,BACK]:
			if not test.call(body.to_global(Vector3(x,0,z))):return false
	return true

func parked() -> bool:
	if not body.visible or not ready_garage() or absf(drive_speed)>.07:return false
	return _inside_bay(_garage_hull(body.position,body.basis))

func _garage_hull(at: Vector3, axes: Basis) -> Rect2:
	var start := garage.to_local(at)
	var basis := garage.global_basis.inverse() * axes
	var middle := start + basis.z * ((BACK - FRONT) * .5)
	var half_length := (FRONT + BACK) * .5
	var half := Vector2(absf(basis.x.x),absf(basis.x.z)) * HALF_WIDTH
	half += Vector2(absf(basis.z.x),absf(basis.z.z)) * half_length
	return Rect2(Vector2(middle.x,middle.z)-half,half*2.)

func _inside_bay(hull: Rect2) -> bool:
	return hull.position.x >= -BAY_WIDTH and hull.end.x <= BAY_WIDTH and hull.position.y >= .15 and hull.end.y <= BAY_DEPTH+.002

func _near_pedestrian_gate() -> bool:
	for gate in world.gates:
		var at: Vector3 = gate.to_local(body.position)
		if absf(at.x) <= gate.HALF_SPAN + HALF_WIDTH and absf(at.z) <= gate.APPROACH_DEPTH + FRONT:
			return true
	return false

func _limit_bay_step(before: Vector3) -> void:
	if not garage.visible: return
	var previous := _garage_hull(before,body.basis)
	var next := _garage_hull(body.position,body.basis)
	# The steel blade extends beyond the chassis collider. Keep its visible
	# envelope behind the rear boundary in either docking orientation.
	if previous.position.y >= BAY_DEPTH or next.end.y <= BAY_DEPTH: return
	if next.position.x >= HALF_DOOR or next.end.x <= -HALF_DOOR: return
	if next.end.y <= previous.end.y: return
	body.position -= garage.global_basis.z * minf(next.end.y-BAY_DEPTH,next.end.y-previous.end.y)
	drive_speed = 0.
	body.velocity = Vector3.ZERO

func _dock_guidance(at: Vector3, wish: Vector3, requested: bool) -> Dictionary:
	var inward := garage.global_basis.z
	var local_wish := garage.global_basis.inverse()*wish
	if not garage.visible or at.z>=BAY_DEPTH or at.z<=-9. or absf(at.x)>=3.15:
		bay_approach = ""
		return {}
	# Guide the whole vehicle through the narrow throat before handing back
	# free steering. A diagonal stick otherwise turns a chassis corner into
	# the jamb while its rear is still inside the building.
	var forward := -body.global_basis.z
	if requested and local_wish.z < -.30 and absf(at.x) < HALF_DOOR and _garage_hull(body.position,body.basis).end.y > -.15:
		bay_approach = "exit"
		return {"wish":-inward,"reverse":forward.dot(-inward)<0.,"turn_only":false}
	if bay_approach == "exit": bay_approach = ""
	if at.z>=.30 and bay_approach.is_empty():return {}
	if not requested:
		return {}
	var keeping_alignment := bay_approach=="enter" and at.z>=-.20
	if local_wish.z<(.15 if keeping_alignment else .62):
		bay_approach = ""
		return {}
	var aligned := absf(forward.dot(inward))>.9999 and absf(at.x)<.12
	# Reacquire the staging point if a collision or interrupted approach
	# left the chassis offset while entering the mouth.
	if bay_approach=="enter" and at.z < -.6 and absf(at.x) > BAY_WIDTH-HALF_WIDTH:
		bay_approach = ""
	if bay_approach.is_empty():
		bay_reverse = forward.dot(inward)<0.
		bay_approach = "enter" if aligned else ("clear" if _garage_hull(body.position,body.basis).end.y>-.64 else "center")
	if bay_approach=="clear":
		if _garage_hull(body.position,body.basis).end.y>-.75:
			return {"wish":forward if bay_reverse else -forward,"reverse":not bay_reverse,"turn_only":false}
		bay_approach = "center"
	if bay_approach=="center":
		if absf(at.x)>=.07 or at.z> -2.96:
			var stage := garage_return_approach()
			var speed_limit := sqrt(34. * body.position.distance_to(stage))
			return {"wish":body.position.direction_to(stage),"reverse":bay_reverse,"turn_only":false,"speed_limit":speed_limit}
		bay_approach = "align"
	if bay_approach=="align" and absf(forward.dot(inward))<.99998:
		return {"wish":inward,"reverse":bay_reverse,"turn_only":true}
	bay_approach = "enter"
	return {"wish":inward,"reverse":bay_reverse,"turn_only":false}

func intersects_closed_door(a:Vector3,b:Vector3,radius:float) -> bool:
	if not garage.visible or door.collision_layer==0: return false
	var u := garage.to_local(a)
	var v := garage.to_local(b)
	return world.field_env._intersects_box(Vector2(u.x,u.z),Vector2(v.x,v.z),Vector2(-HALF_DOOR-radius,-.10-radius),Vector2(HALF_DOOR+radius,.10+radius))

func _step_door(dt:float) -> void:
	if not garage.visible:return
	var actor_at := garage.to_local(world.actor.position)
	var truck_at := garage.to_local(body.position)
	var player_near := not mounted and absf(actor_at.x)<2.0 and absf(actor_at.z)<1.55
	var hull := _garage_hull(body.position,body.basis)
	var truck_at_threshold: bool = body.visible and state().get("wreck","")=="" and hull.intersects(Rect2(-HALF_DOOR,-.15,HALF_DOOR*2.,.30),true)
	var approaching := mounted and absf(truck_at.x)<2.3 and absf(truck_at.z)<5.0 and not _inside_bay(hull)
	var departing := mounted and wants_to_exit_bay and absf(truck_at.x)<2.3 and truck_at.z>=0. and truck_at.z<BAY_DEPTH
	var before := opening
	opening = move_toward(opening,1. if player_near or truck_at_threshold or approaching or departing else 0.,dt*2.85)
	var was_open := door.collision_layer==0
	door.collision_layer = 0 if opening >= .94 or (was_open and truck_at_threshold) else 1
	if was_open != (door.collision_layer==0):
		world.field_env.wall_revision+=1
	if (is_zero_approx(before) and opening>0.) or (is_equal_approx(before,1.) and opening<1.):
		world._event("truck_garage_door",garage.position,"gate")
	Art.set_door(garage,opening)
	Art.set_roof_visibility(garage,not (absf(actor_at.x)<1.53 and actor_at.z>.44 and actor_at.z<5.25))

func nearest_hull_point(point: Vector3) -> Vector3:
	var local := body.to_local(point)
	return body.to_global(Vector3(clampf(local.x,-HALF_WIDTH,HALF_WIDTH),0.,clampf(local.z,-BODY_FRONT,BACK)))

func _in_boarding_reach() -> bool:
	if not body.visible:return false
	var feet: Vector3 = world.actor.global_position
	var edge := nearest_hull_point(feet)
	if feet.distance_squared_to(edge)>BOARDING_REACH*BOARDING_REACH:return false
	if garage.visible:
		var local := garage.to_local(feet)
		var hull := garage.to_local(edge)
		if absf(local.x)>HALF_DOOR and local.z>0. and local.z<BAY_DEPTH and absf(hull.x)<HALF_DOOR and hull.z>0. and hull.z<BAY_DEPTH:
			return false
	return world.field_env.travel_clear(feet,edge)

func _keep_enemies_from_pushing() -> void:
	var exclude: Array[RID] = [body.get_rid(),world.actor.get_rid()]
	for enemy: FieldEnemy in world.enemies:
		if not is_instance_valid(enemy.body):continue
		var key := enemy.body.get_rid()
		if not vehicle_nonblocking_enemies.has(key):
			body.add_collision_exception_with(enemy.body)
			vehicle_nonblocking_enemies[key] = weakref(enemy.body)
		exclude.append(key)
	for key in vehicle_nonblocking_enemies.keys():
		if not is_instance_valid(vehicle_nonblocking_enemies[key].get_ref()):
			vehicle_nonblocking_enemies.erase(key)
	collision_probe.exclude = exclude

## 0.10.8: while mounted, seated rocks' layer-1 bank bodies never stop the
## truck; the exceptions are removed on dismount.
func _pass_through_rocks() -> void:
	for rock in world.rocks:
		if not is_instance_valid(rock) or not ("bank_body" in rock) or not is_instance_valid(rock.bank_body): continue
		if rock.phase != "seated": continue
		var key: RID = rock.bank_body.get_rid()
		if vehicle_nonblocking_rocks.has(key): continue
		body.add_collision_exception_with(rock.bank_body)
		vehicle_nonblocking_rocks[key] = weakref(rock.bank_body)

func _restore_rock_collisions() -> void:
	for key in vehicle_nonblocking_rocks.keys():
		var bank = vehicle_nonblocking_rocks[key].get_ref()
		if is_instance_valid(bank): body.remove_collision_exception_with(bank)
	vehicle_nonblocking_rocks.clear()

## Warden issue 5 (truck): the bay guide (_dock_guidance) only engaged inside a
## narrow cone in front of the door (|x| < 3.15 m, stick pointing >= .62
## inward), so a truck driven at the door from the side or at a diagonal ran
## into the jamb and never docked. Heading for the garage from anywhere
## outside the fence within DOCK_ROUTE_RADIUS now routes to the staging point
## in front of the door (around the garage walls when beside them), then hands
## the existing centre/align/enter guide an inward stick.
const DOCK_ROUTE_RADIUS := 10.0
const DOCK_ROUTE_INTENT := .3
const DOCK_STAGE_REACHED := .8
const DOCK_SIDE_LANE := 2.16 + HALF_WIDTH + .9
var dock_route_wish := Vector3.ZERO
## Warden issue 5 (0.10.8): the door only opens to the outside, so a truck
## that ends up inside the fence (beside or behind the garage) has no drivable
## way back to the bay. Steering toward the garage, or pressing Park, glides it
## into the parked pose (an assisted tow, not a physics drive) so docking
## works from every heading.
const CAMP_GLIDE_SPEED := 7.5
const CAMP_GLIDE_TURN := 4.5
var camp_glide := false

func _camp_glide_ready() -> bool:
	if not garage.visible or not ready_garage() or parked(): return false
	var at := garage.to_local(body.position)
	if Vector2(at.x, at.z).length() > DOCK_ROUTE_RADIUS: return false
	# Apron, mouth and bay keep the normal guided drive (and the exit).
	# Side, behind, and door-line approaches — inside the fence or out —
	# use the smooth tow; a physics drive from 90/270/315 rams the wall.
	if absf(at.x) < 2.3 and at.z < BAY_DEPTH + .5:
		return false
	return true

func _camp_glide(wish: Vector3, requested: bool, dt: float) -> bool:
	if not camp_glide:
		# Driving toward a pedestrian gate is not a request to tow through its wall.
		if not auto_park and _near_pedestrian_gate(): return false
		if not requested or not _camp_glide_ready(): return false
		var to_bay := (garage_return_park() - body.position).slide(Vector3.UP).normalized()
		if wish.dot(to_bay) < DOCK_ROUTE_INTENT: return false
		camp_glide = true
	elif requested and wish.dot((garage_return_park() - body.position).slide(Vector3.UP).normalized()) < -.3:
		camp_glide = false
		return false
	var pose := _park_goal_pose()
	var goal: Vector3 = pose.goal
	var yaw: float = pose.yaw
	if _settle_into_park(dt):
		return true
	body.position = body.position.move_toward(goal, CAMP_GLIDE_SPEED * dt)
	body.rotation.y = rotate_toward(body.rotation.y, yaw, CAMP_GLIDE_TURN * dt)
	drive_speed = 0.
	body.velocity = Vector3.ZERO
	# After a glide step, only the tiny exact snap (not another 0.40 m, which
	# stacked over the 0.5 m jump cap at 135°).
	if body.position.distance_to(goal) <= PARK_SNAP_METRES and absf(angle_difference(body.rotation.y, yaw)) <= PARK_SNAP_RAD:
		body.position = goal
		body.rotation.y = yaw
		if parked():
			camp_glide = false
			auto_park = false
	world.actor.position = body.position
	world.actor.rotation.y = body.rotation.y + PI
	return true

const DOCK_ALIGNED_ENTER_SPEED := 4.2
const DOCK_STALL_SECONDS := .05
const DOCK_BACKOFF_SECONDS := .3
var dock_stall := 0.0
var dock_backoff := 0.0

## Snap only the last residual into the exact park pose. Caps stay under
## Warden's 0.5 m / 15° single-frame jump limits, so the inside-fence
## glide stays a smooth tow rather than a teleport.
const PARK_SETTLE_METRES := .48
const PARK_SETTLE_RAD := deg_to_rad(12.)
const PARK_SNAP_METRES := .08
const PARK_SNAP_RAD := deg_to_rad(3.)
## Hard cap for every path in drive() — glide, settle, move_and_slide and
## lakeshore/river constrain. First assist frames near 90°/225° used to
## eject 0.86–1.15 m when a collider overlap was resolved by physics
## (settle ticks do not call move_and_slide at rest).
const ASSIST_MAX_STEP := .49

func _park_goal_pose() -> Dictionary:
	var goal := garage_return_park()
	goal.y = 0.
	# The purchase pose faces the door (garage.rotation.y). The inside-fence
	# glide used the opposite heading; both hulls fit the bay. Settle toward
	# whichever is closer so we never flip 180° in one frame.
	var nose_out := garage.rotation.y
	var nose_in := garage.global_rotation.y + PI
	var yaw := nose_out if absf(angle_difference(body.rotation.y, nose_out)) <= absf(angle_difference(body.rotation.y, nose_in)) else nose_in
	return {"goal": goal, "yaw": yaw}

func _settle_into_park(dt: float) -> bool:
	if not mounted or not ready_garage() or not garage.visible: return false
	var pose := _park_goal_pose()
	var goal: Vector3 = pose.goal
	var yaw: float = pose.yaw
	var dist := body.position.distance_to(goal)
	# Close any residual inside the per-frame move cap. Yaw may still be
	# closing (12° this frame, under the 15° cap) — do not stall 0.1–0.3 m
	# short of the pose because the heading was slightly outside 12°.
	if dist > PARK_SETTLE_METRES:
		return false
	body.position = body.position.move_toward(goal, PARK_SETTLE_METRES)
	body.rotation.y = rotate_toward(body.rotation.y, yaw, PARK_SETTLE_RAD)
	if body.position.distance_to(goal) <= PARK_SNAP_METRES and absf(angle_difference(body.rotation.y, yaw)) <= PARK_SNAP_RAD:
		body.position = goal
		body.rotation.y = yaw
	drive_speed = 0.
	body.velocity = Vector3.ZERO
	world.actor.position = body.position
	world.actor.rotation.y = body.rotation.y + PI
	if parked():
		camp_glide = false
		auto_park = false
	# This frame already used its motion budget. Returning true stops a
	# stacked glide step from pushing the same frame over the 0.5 m cap.
	return true

func _dock_route(at: Vector3, wish: Vector3, requested: bool) -> Vector3:
	var engaged := dock_route_wish != Vector3.ZERO and requested and wish.dot(dock_route_wish) > .8
	if not engaged: dock_route_wish = Vector3.ZERO
	if not requested or not garage.visible or not ready_garage() or not mounted: return Vector3.ZERO
	var inward := garage.global_basis.z
	# In the mouth or the bay: an engaged route keeps pushing inward until the
	# truck is parked; otherwise the existing guide (or free exit) rules.
	if at.z > -.3 and absf(at.x) < HALF_DOOR + .2:
		if engaged and not parked(): return inward
		dock_route_wish = Vector3.ZERO
		return Vector3.ZERO
	if not engaged:
		if Vector2(at.x, at.z).length() > DOCK_ROUTE_RADIUS: return Vector3.ZERO
		# Behind the door line (inside the fence) the door cannot be reached.
		if at.z > .3: return Vector3.ZERO
		var door_at := garage.to_global(Vector3(0, 0, .2))
		var to_door := (door_at - body.position).slide(Vector3.UP).normalized()
		if wish.dot(to_door) < DOCK_ROUTE_INTENT: return Vector3.ZERO
		var local_wish := garage.global_basis.inverse() * wish
		if absf(at.x) < 3.15 and at.z > -9. and local_wish.z >= .62: return Vector3.ZERO
		dock_route_wish = wish
	var target := GARAGE_ALIGNMENT_POINT
	# Beside the walls: first clear the front corner on the same side.
	var beside := absf(at.x) > HALF_DOOR + .2 and at.z > -1.2
	if beside and absf(at.x) < DOCK_SIDE_LANE:
		target = Vector3(signf(at.x) * DOCK_SIDE_LANE, 0, -1.6)
	elif beside:
		target = Vector3(signf(at.x) * DOCK_SIDE_LANE, 0, minf(at.z, -1.6) - 1.0)
	var stage := garage.to_global(target)
	if target == GARAGE_ALIGNMENT_POINT and (body.position.distance_to(stage) < DOCK_STAGE_REACHED or bay_approach in ["align", "enter"]):
		return inward
	return (stage - body.position).slide(Vector3.UP).normalized()

## Zone in front of / inside the garage mouth where docking is guided.
func in_park_zone() -> bool:
	if not garage.visible or not ready_garage(): return false
	var at := garage.to_local(body.position)
	return absf(at.x) < 2.3 and at.z > -5.0 and at.z < BAY_DEPTH

func start_auto_park() -> void:
	if not mounted or parked(): return
	# Drop leftover drive speed so a previous exit cannot jump the first assist frame.
	drive_speed = 0.
	body.velocity = Vector3.ZERO
	if _camp_glide_ready():
		camp_glide = true
	elif _park_reach():
		auto_park = true
	elif Vector2(garage.to_local(body.position).x, garage.to_local(body.position).z).length() <= DOCK_ROUTE_RADIUS:
		# Door-line / side approaches can sit just inside or on the fence, where
		# _camp_glide_ready and _park_reach each defer to the other.
		if world.field_env.is_inside_camp(body.position):
			camp_glide = true
		else:
			auto_park = true

## Park works from the mouth zone and from anywhere outside the fence within
## the dock route radius (the route then steers around the walls).
func _park_reach() -> bool:
	if in_park_zone(): return true
	if not garage.visible or not ready_garage() or world.field_env.is_inside_camp(body.position): return false
	var at := garage.to_local(body.position)
	return at.z < .3 and Vector2(at.x, at.z).length() <= DOCK_ROUTE_RADIUS

## Camera-space stick that points into the bay; _dock_guidance then centres,
## aligns and enters exactly as for a player pushing inward.
func park_input() -> Vector2:
	var right: Vector3 = world.camera.global_basis.x
	var depth := right.cross(Vector3.UP)
	var inward := garage.global_basis.z
	var at := garage.to_local(body.position)
	if at.z < -.3 or absf(at.x) > HALF_DOOR:
		# Outside the mouth: point at the door so _dock_route takes over.
		inward = (garage.to_global(Vector3(0, 0, .2)) - body.position).slide(Vector3.UP).normalized()
	return Vector2(inward.dot(right), inward.dot(depth)).normalized()

func _auto_park_input(input: Vector2) -> Vector2:
	if input.length() > .11:
		# Holding the stick toward the bay must not cancel Park: Warden's
		# redock (and a player steering in) holds both at once. Abort only
		# when the stick points clearly away from the park pose.
		var right: Vector3 = world.camera.global_basis.x
		var wish := (right * input.x + right.cross(Vector3.UP) * input.y).normalized()
		var to_park := (garage_return_park() - body.position).slide(Vector3.UP)
		# A truck sitting on the park pose has no "toward" vector yet. Treat
		# that as neutral so a drive-out does not auto-engage assist, zero
		# drive_speed, and stall short of the official z>8 check (~7.25 m).
		var toward := 0.0 if to_park.length() <= .05 else wish.dot(to_park.normalized())
		if toward < -.3:
			auto_park = false
			camp_glide = false
			return input
		# Auto-engage only when the stick clearly points at the bay (the
		# accepted "steer toward the garage" assist). A held stick that is
		# merely "not away" must not start Park — that trapped the first
		# exit frames inside the bay.
		if not auto_park and not camp_glide and not parked() and toward >= DOCK_ROUTE_INTENT and not _near_pedestrian_gate():
			start_auto_park()
	# Auto-dock: releasing the stick while the guide is already lining up at
	# the open door finishes the manoeuvre.
	if not auto_park and bay_approach in ["center","align","enter"] and opening >= .94:
		auto_park = true
	# Releasing the stick during a routed approach (_dock_route) also finishes it.
	if not auto_park and dock_route_wish != Vector3.ZERO and in_park_zone():
		auto_park = true
	if not auto_park: return input
	# Already in the bay: drop auto-steer so a later exit is free.
	if _inside_bay(_garage_hull(body.position,body.basis)):
		auto_park = false
		return Vector2.ZERO
	# Side / out-of-zone approaches keep the flag (stick toward the bay
	# must not cancel Park) and leave steering alone so camp_glide can tow.
	if not _park_reach():
		return input
	return park_input()

func _clamp_body_step(from: Vector3) -> void:
	var delta := body.position - from
	delta.y = 0.
	var dist := delta.length()
	if dist <= ASSIST_MAX_STEP:
		return
	body.position = from + delta * (ASSIST_MAX_STEP / dist)
	body.position.y = 0.
	body.velocity = Vector3.ZERO
	drive_speed = 0.

func drive(input:Vector2,dt:float) -> void:
	var origin := body.position
	_keep_enemies_from_pushing()
	_pass_through_rocks()
	input = _auto_park_input(input)
	var right:Vector3 = world.camera.global_basis.x
	var camera_depth := right.cross(Vector3.UP)
	var wish := (right*input.x+camera_depth*input.y).normalized()
	var requested := input.length()>.11
	# Only settle during Park / camp-glide assist. Doing this whenever the
	# stick is held in the mouth trapped the official drive-out check: the
	# truck is still within 0.40 m of the pose, so settle snapped it back.
	if auto_park or camp_glide:
		if _settle_into_park(dt):
			_clamp_body_step(origin)
			world.actor.position = body.position
			world.actor.rotation.y = body.rotation.y + PI
			return
	if _camp_glide(wish, requested, dt):
		_clamp_body_step(origin)
		world.actor.position = body.position
		world.actor.rotation.y = body.rotation.y + PI
		return
	var at := garage.to_local(body.position)
	var local_wish := garage.global_basis.inverse()*wish
	var routed := _dock_route(at,wish,requested)
	if routed != Vector3.ZERO:
		wish = routed
		local_wish = garage.global_basis.inverse()*wish
	wants_to_exit_bay = requested and local_wish.z < -.30
	var guide := _dock_guidance(at,wish,requested)
	if not guide.is_empty(): wish = guide.wish
	var forward := -body.global_basis.z
	var turning_near_gate := requested and _near_pedestrian_gate()
	var backing_area := (absf(at.x)<2.15 and absf(at.z)<9.0) or turning_near_gate
	var backwards := requested and backing_area and forward.dot(wish)<(-.48 if turning_near_gate else -.72)
	if not guide.is_empty(): backwards = guide.reverse
	# A routed approach jammed nose-first against a fence corner or wall
	# backs straight off for a moment, then the route turns again.
	dock_backoff = maxf(0.0, dock_backoff - dt)
	if dock_backoff > 0.0 and routed != Vector3.ZERO:
		# Back straight off while the nose swings toward the route.
		wish = -forward
		backwards = true
	if requested:
		var face := -wish if backwards else wish
		if dock_backoff > 0.0 and routed != Vector3.ZERO: face = routed
		var heading := atan2(-face.x,-face.z)
		var trial := rotate_toward(body.rotation.y,heading,dt*2.85)
		var basis := Basis(Vector3.UP,trial)
		collision_probe.transform = Transform3D(basis,body.position+basis*Vector3(0,.72,(BACK-BODY_FRONT)*.5))
		var river_clear: bool = not world.river or world.river.is_dry(Vector2(body.position.x,body.position.z),_river_clearance(basis))
		var proposed := _garage_hull(body.position,basis)
		var current := _garage_hull(body.position,body.basis)
		var turns_past_back := garage.visible and current.position.y < BAY_DEPTH and current.end.y > 0. and absf(at.x) < HALF_DOOR and proposed.end.y > maxf(BAY_DEPTH,current.end.y)
		if river_clear and not turns_past_back and world.get_world_3d().direct_space_state.intersect_shape(collision_probe,1).is_empty():
			body.rotation.y = trial
	var target_speed := 0.0
	if requested and not wish.is_zero_approx() and not guide.get("turn_only",false):
		var alignment := maxf(0.0,(-body.global_basis.z).dot(wish)*(-1. if backwards else 1.))
		target_speed = (-REVERSE_SPEED if backwards else MAX_SPEED)*input.length()*alignment
		# Mouth speed cap; a truck already squared up on the centre line in the
		# guided "enter" state may use full reverse speed (4.2) to roll in.
		var mouth_cap := DOCK_ALIGNED_ENTER_SPEED if bay_approach=="enter" and absf(at.x)<.06 and absf(forward.dot(garage.global_basis.z))>.9999 else 3.45
		if absf(at.x)<2.0 and absf(at.z)<5.35: target_speed = clampf(target_speed,-mouth_cap,mouth_cap)
		var guidance_limit := float(guide.get("speed_limit",MAX_SPEED))
		target_speed = clampf(target_speed,-guidance_limit,guidance_limit)
	# Stick released with the hull already inside the bay: brake firmly so
	# the truck settles in the bay instead of coasting toward the back wall.
	var bay_brake := not requested and garage.visible and _inside_bay(_garage_hull(body.position,body.basis))
	drive_speed = move_toward(drive_speed,target_speed, dt*(17.0 if requested else (100.0 if bay_brake else 22.0)))
	var previous := body.position
	# 0.10.8: cut first, so a target is felled before the chassis touches it.
	if not _touches_camp():
		blade_angle += dt*18.0
		_sweep_blades(requested or absf(drive_speed) > .001, dt)
	body.velocity = -body.global_basis.z*drive_speed
	if absf(drive_speed)>.001: body.move_and_slide()
	body.position.y = 0.
	var safe:Vector3 = world.lakeshore.constrain_motion(previous,body.position,HALF_WIDTH) if world.lakeshore else body.position
	if world.river: safe = world.river.constrain_motion(previous,safe,_river_clearance(body.basis))
	if not safe.is_equal_approx(body.position): body.position = safe
	_limit_bay_step(previous)
	var advanced := body.position.distance_to(previous)
	if world.tracks and advanced > .001:
		track_distance += advanced
		if track_distance >= TRACK_SPACING:
			track_distance -= TRACK_SPACING
			var track_point := body.position.lerp(previous,clampf(track_distance/advanced,0.,1.))
			world.tracks.stamp_truck_tracks(track_point,body.global_basis)
	if body.get_slide_collision_count()>0 and advanced<.006 and absf(drive_speed)>.2 and requested: drive_speed = move_toward(drive_speed,0.,dt*28.)
	if routed != Vector3.ZERO and dock_backoff <= 0.0 and absf(target_speed) > .5 and advanced < .002 and body.get_slide_collision_count() > 0:
		dock_stall += dt
		if dock_stall > DOCK_STALL_SECONDS:
			dock_stall = 0.0
			dock_backoff = DOCK_BACKOFF_SECONDS
	else:
		dock_stall = 0.0
	_clamp_body_step(origin)
	world.actor.position = body.position
	world.actor.rotation.y = body.rotation.y+PI
	wheel_angle += signf(drive_speed)*advanced*2.3
	Art.set_motion(art,wheel_angle,blade_angle)

func _touches_camp() -> bool:
	if world.field_env.is_inside_camp(body.position):return true
	for x in [-HALF_WIDTH,HALF_WIDTH]:
		for z in [-FRONT,BACK]:
			if world.field_env.is_inside_camp(body.to_global(Vector3(x,0,z))):return true
	return false

func _blade_origin(target: Vector3) -> Vector3:
	# Fill the cutting line between the two mounted disks. The contact
	# envelope keeps the same radius outside each blade pivot.
	return _blade_origin_at(target, body.global_position, body.global_basis)

func _hunt_with_blades() -> bool:
	if not world.survivor or not "wildlife" in world.survivor:return false
	var prey: Node3D = world.survivor.wildlife
	if not is_instance_valid(prey) or not prey.has_method("intersect_blade"):return false
	var origin := _blade_origin(prey.global_position)
	# The stag hurtbox starts at the body. Use its planar footprint at the
	# bottom of that box for a blade at hoof height.
	origin.y = maxf(origin.y, prey.global_position.y + prey.BODY.position.y + .015)
	var direction := (prey.global_position-origin).slide(Vector3.UP).normalized()
	if direction.is_zero_approx(): direction = -body.global_basis.z
	var contact: Vector3 = prey.intersect_blade(origin,origin+direction*BLADE_RADIUS)
	if not contact.is_finite() or not prey.receive_hunting_contact(contact,origin,BLADE_DAMAGE): return false
	world._event("player_attack",contact)
	return true

## Warden issue 1 (0.10.8): the sweep used to scan every tree, rock and enemy
## (and allocate the concatenated list) on every frame outside camp, even with
## the truck parked. A truck that is neither driving nor steering now sweeps on
## its first idle frame and then at most every BLADE_IDLE_SWEEP_SECONDS (the
## spinning blade still catches a wolf or a regrown rock). While moving it
## sweeps on the first frame, then about every BLADE_MOVE_SWEEP_SECONDS, or
## sooner if the chassis has travelled BLADE_SWEEP_STEP, and the contact test
## uses the swept blade segment so a fast truck cannot tunnel past a target.
## BLADE_DAMAGE, the 0.9 s boss re-hit window and HOPPER_SPACING are unchanged.
const BLADE_IDLE_SWEEP_SECONDS := .1
const BLADE_MOVE_SWEEP_SECONDS := .05
const BLADE_SWEEP_STEP := .35
const BLADE_REACH_SQUARED := 12.4
var _idle_sweep_clock := 0.0
var _blade_sweep_clock := 0.0
var _blade_sweep_from := Vector3.ZERO
var _blade_sweep_basis := Basis.IDENTITY
var _blade_have_from := false
var _unswept_distance := 0.0
var blade_sweeps := 0

func _sweep_blades(moving = null, dt := 1.0 / 60.0) -> void:
	if not mounted or world.persist_blocked: return
	var here := body.global_position if is_instance_valid(body) else Vector3.ZERO
	var basis := body.global_basis if is_instance_valid(body) else Basis.IDENTITY
	# A bare _sweep_blades() (official test_truck central-blade checks) is an
	# immediate contact pass, not a drive-loop tick. Defaulting that call to
	# moving=true skipped it after a recent throttled sweep (clock < 0.05 s,
	# unswept distance 0), so pine/bank/wolf/side/stone all missed.
	var forced := moving == null
	var is_moving := true if forced else bool(moving)
	if not forced:
		if is_moving:
			_idle_sweep_clock = 0.0
			_blade_sweep_clock += dt
			if _blade_have_from and is_instance_valid(body):
				_unswept_distance += _blade_sweep_from.distance_to(here)
			var due := (not _blade_have_from) or _blade_sweep_clock >= BLADE_MOVE_SWEEP_SECONDS or _unswept_distance >= BLADE_SWEEP_STEP
			if not due: return
		else:
			_blade_sweep_clock = 0.0
			_unswept_distance = 0.0
			_idle_sweep_clock -= dt
			if _idle_sweep_clock > 0.0: return
			_idle_sweep_clock += BLADE_IDLE_SWEEP_SECONDS
	else:
		_blade_sweep_clock = 0.0
		_unswept_distance = 0.0
		# Leave the idle clock at 0 so the official first idle drive(0)
		# after this pass still sweeps a newly placed rock immediately.
		_idle_sweep_clock = 0.0
	blade_sweeps += 1
	_hunt_with_blades()
	var now: float = world.simulation_time
	for key: int in blade_hits.keys():
		if blade_hits[key] <= now: blade_hits.erase(key)
	var from_pos := _blade_sweep_from if _blade_have_from and is_moving and not forced else here
	var from_basis := _blade_sweep_basis if _blade_have_from and is_moving and not forced else basis
	for group: Array in [world.trees, world.rocks, world.enemies]:
		for node in group:
			_blade_contact(node, now, from_pos, from_basis, here, basis)
	_blade_sweep_from = here
	_blade_sweep_basis = basis
	_blade_have_from = true
	_blade_sweep_clock = 0.0
	_unswept_distance = 0.0

func _blade_origin_at(target: Vector3, pos: Vector3, basis: Basis) -> Vector3:
	var local := basis.inverse() * (target - pos)
	var lateral := clampf(local.x, -BLADE_HALF_SPAN, BLADE_HALF_SPAN)
	return pos + basis * Vector3(lateral, BLADE_HEIGHT, BLADE_DEPTH)

func _blade_segment_reaches(a: Vector3, b: Vector3, point: Vector3, reach: float) -> bool:
	var ab := b - a
	var length_sq := ab.length_squared()
	var t := 0.0 if length_sq < .0000001 else clampf((point - a).dot(ab) / length_sq, 0., 1.)
	return a.lerp(b, t).distance_squared_to(point) <= reach * reach

func _blade_contact(node, now: float, from_pos := Vector3.INF, from_basis := Basis.IDENTITY, to_pos := Vector3.INF, to_basis := Basis.IDENTITY) -> void:
	if not is_instance_valid(node) or not node.is_visible_in_tree() or body.position.distance_squared_to(node.position) > BLADE_REACH_SQUARED: return
	var radius := .35
	var hostile: bool = node is FieldEnemy
	if hostile:
		if node.hp <= 0 or not node.active or blade_hits.has(node.get_instance_id()): return
		radius = .39 * node.size_factor()
	elif node is ResourceRock:
		if node.phase != "seated": return
		radius = .48
	elif node.phase != "rooted":
		return
	if not to_pos.is_finite():
		to_pos = body.global_position
		to_basis = body.global_basis
	if not from_pos.is_finite():
		from_pos = to_pos
		from_basis = to_basis
	var center := _blade_origin_at(node.global_position, to_pos, to_basis)
	var previous := _blade_origin_at(node.global_position, from_pos, from_basis)
	var point := Vector3(node.global_position.x, center.y, node.global_position.z)
	previous.y = point.y
	center.y = point.y
	if not _blade_segment_reaches(previous, center, point, BLADE_RADIUS + radius): return
	if not world.field_env.travel_clear(center, point, .08): return
	if world.truck_contact(node, center, point) and hostile:
		blade_hits[node.get_instance_id()] = now + blade_hit_interval(node)

static func blade_hit_interval(enemy) -> float:
	return BLADE_BOSS_HIT_INTERVAL if bool(enemy.get("is_boss")) else BLADE_HIT_INTERVAL

func receive_damage(amount:int) -> bool:
	if world.persist_blocked or not body.visible or damage_grace>0.: return false
	var v := state()
	if int(v.get("hp",0))<=0:return false
	v.hp = maxi(0,int(v.hp)-amount)
	damage_grace = .62
	if v.hp==0:
		var inside: bool = _hull_inside(func(point:Vector3): return world.field_env.is_inside_camp(point))
		world.inventory.vehicle_wreck(inside)
		_dismount()
		body.collision_layer = 0
		body.collision_mask = 0
		Art.set_load(art,{})
		world._event("truck_wreck",body.position,"player_fall")
	else:
		world._event("truck_damage",body.position,"player_hurt")
		world._combat_number(body.position+Vector3.UP*2.2,"−%d" % amount,Color("#ff9975"))
	Art.set_damage(art,1.-float(v.hp)/MAX_HP)
	_commit()
	return true

func pickup_distance_squared(point:Vector3) -> float:
	var local := body.to_local(point)
	var near := Vector3(clampf(local.x,-HALF_WIDTH,HALF_WIDTH),0.,clampf(local.z,-FRONT,BACK))
	return local.distance_squared_to(near)

func collect_drops(rows:Array[Dictionary]) -> void:
	var claimed:Array[String] = []
	for row in rows:
		if world.inventory.vehicle_collect(row.token,row.kind):
			claimed.append(row.token)
	if claimed.is_empty() or not _commit():return
	for token in claimed:
		world._remove_drop(token)
	world._event("truck_load",body.position,"pickup_full")

func show_blade_load(tokens: Array[String]) -> void:
	for token in tokens:
		var drop: Dictionary = world.drops[token]
		var parcel: Node3D = drop.mesh
		if world.access.values.reduced_motion or blade_load_visuals >= HARD_BLADE_LOAD_VISUALS:
			world._remove_drop(token)
			continue
		world.drops.erase(token)
		blade_load_visuals += 1
		var origin := parcel.global_position
		var tween := create_tween()
		var rest := float(drop.get("rest", 0.0)) if blade_load_visuals <= MAX_BLADE_LOAD_VISUALS else 0.0
		if rest > 0.0:
			# Issue 4: land on the ground (same 0.3 s arc as _step_drops), rest, then fly.
			var ground: Vector3 = parcel.get_parent().to_global(drop.at)
			tween.tween_method(func(t: float):
				parcel.global_position = origin.lerp(ground, t) + Vector3.UP * .3 * sin(PI * t)
			, 0., 1., .3)
			tween.tween_interval(rest)
			origin = ground
		tween.tween_method(func(t: float):
			var bed := body.to_global(Vector3(0., 1.42, .76))
			parcel.global_position = origin.lerp(bed, smoothstep(0., 1., t)) + Vector3.UP * .5 * sin(PI * t)
		, 0., 1., BLADE_LOAD_FLIGHT_SECONDS)
		tween.tween_callback(func():
			blade_load_visuals -= 1
			LooseArt.give(parcel)
		)
	world._event("truck_load", body.global_position, "pickup_full")

func _show_unload(cargo:Dictionary) -> void:
	var exchange = world.settlement_loop.exchange
	for kind: String in cargo:
		var parcel := LooseArt.take(kind)
		if not is_instance_valid(parcel):continue
		add_child(parcel)
		var origin := body.to_global(Vector3(0,1.45,.8))
		var shelf: Vector3 = exchange._shelf(kind)
		var tween := create_tween()
		parcel.position = origin
		tween.tween_method(func(t:float):
			parcel.position = origin.lerp(shelf,smoothstep(0.,1.,t))+Vector3.UP*.75*sin(PI*t),0.,1.,.66)
		tween.tween_callback(LooseArt.give.bind(parcel))

func step(dt:float) -> void:
	if not initialized and _needs_vehicle(): _install_when_available()
	if not initialized: return
	damage_grace = maxf(0.,damage_grace-dt)
	_step_door(dt)
	if not body.visible:
		hud.hide()
		return
	var v := state()
	var cargo:Dictionary = v.get("cargo",{})
	var stationary := parked() and int(v.get("hp",0))>0
	park_elapsed = park_elapsed+dt if stationary else 0.0
	if cargo!=loaded_totals:
		Art.set_load(art,cargo)
		loaded_totals = cargo.duplicate()
	if not world.persist_blocked and park_elapsed>=.34 and not cargo.is_empty() and world.depot.house.tier==3:
		var unloaded := cargo.duplicate()
		if world.inventory.vehicle_bank() and _commit():
			_show_unload(unloaded)
			world._event("truck_unload",garage.to_global(PARK),"deposit_wood")
		park_elapsed = 0.0
		cargo = state().get("cargo",{})
	var near := _in_boarding_reach()
	var near_bay: bool = world.actor.position.distance_to(garage.to_global(PARK))<4.0
	var wreck := String(v.get("wreck",""))
	var recovering: bool = wreck=="inside" and not v.get("salvage",{}).is_empty()
	var dock = world.opening_hud.camp_dock
	hud.visible = (mounted or near or (near_bay and not wreck.is_empty())) and not (dock.sheet.visible or world.camp_layout.active)
	var cargo_size := 0
	for kind in cargo:
		var amount := int(cargo[kind])
		cargo_size += world.inventory.display_units(kind, amount) if kind in world.inventory.KINDS else amount
	status.text = "Snow truck  ·  %d HP  ·  %s aboard" % [int(v.get("hp",0)),str(cargo_size)]
	if stationary and not cargo.is_empty() and world.depot.house.tier<3: status.text = "Truck cargo · %s aboard · Warehouse unavailable" % str(cargo_size)
	if recovering: status.text = "Wreck · Cargo recoverable"
	elif not wreck.is_empty(): status.text = "Truck lost · Rebuy at garage"
	health.value = int(v.get("hp",0))
	health.visible = wreck.is_empty()
	action.text = "Exit truck" if mounted else ("Recover cargo" if recovering else ("Drive" if wreck.is_empty() else "Repurchase"))
	action.visible = mounted or near or (near_bay and not wreck.is_empty())
	park_button.visible = mounted and in_park_zone() and not parked() and not auto_park
	stow.visible = near_bay and not mounted and (stationary or (not wreck.is_empty() and not recovering))
	stow.text = "Repurchase" if not wreck.is_empty() else "Repair"
	if stationary and int(v.get("hp",0))>=MAX_HP and wreck.is_empty():
		stow.text = "Load gear"

func handle_input(event: InputEvent) -> bool:
	if not initialized or not hud.visible:return false
	if event is InputEventKey and event.physical_keycode==KEY_T and event.pressed and not event.echo:
		_context_action()
		return true
	if event is InputEventKey and event.physical_keycode==KEY_P and event.pressed and not event.echo and park_button.visible:
		start_auto_park()
		return true
	if event is InputEventScreenTouch:
		if not event.pressed:
			return held_buttons.erase(event.index)
		for button: Button in [action,stow,park_button]:
			if button.visible and button.get_global_rect().has_point(event.position):
				held_buttons[event.index] = true
				button.pressed.emit()
				return true
	if event is InputEventScreenDrag:
		return held_buttons.has(event.index)
	return false

func _context_action() -> void:
	if not interact():repair_or_replace()

func _secondary_action() -> void:
	if not repair_or_replace():load_player_goods()
