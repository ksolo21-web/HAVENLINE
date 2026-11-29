extends "res://field_camera.gd"
## QA-only camera decorator driven through FieldOpening.follow_camera.
## No purchase, persistence, collisions or production availability.
const ENTER_RANGE := .80
const EXIT_RANGE := 1.25
const CLEARANCE := .004

class NotificationRelay extends Node:
	var interrupted: Callable
	func _notification(what: int) -> void:
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
			if interrupted.is_valid(): interrupted.call()

var field: Node
var target: MeshInstance3D
var approach: Vector2
var relay: NotificationRelay
var about_to_reenter := false
var active := false
var framed := false
var reason := "outside inspection"
var starts := 0
var exits := 0
var normal_position := Vector3.INF
var cached_basis := Basis.IDENTITY
var cached_mesh_pose := Transform3D.IDENTITY
var cached_quad := Rect2()
var projection_builds := 0

func attach(world: Node, authored: MeshInstance3D, doorstep: Vector2) -> void:
	field = world
	target = authored
	approach = doorstep
	relay = NotificationRelay.new()
	relay.interrupted = interrupt
	# Keep a strong reference only while the experiment is deliberately installed.
	field.add_child(relay)
	field.get_viewport().size_changed.connect(interrupt)

func detach() -> void:
	if not is_instance_valid(field): return
	interrupt()
	field.get_viewport().size_changed.disconnect(interrupt)
	relay.interrupted = Callable()
	relay.queue_free()
	field = null
	target = null

func interrupt() -> void:
	if not is_instance_valid(field): return
	# Don't reopen under an interrupted pointer or a moving fold.
	about_to_reenter = true
	_leave()

func _leave() -> void:
	if active:
		exits += 1
		field.opening_hud.set_objective_inspection(false)
	active = false
	framed = false
	reason = "outside inspection"
	if normal_position.is_finite() and is_instance_valid(field.camera):
		field.camera.global_position = normal_position

func _mesh_projection(basis: Basis) -> Rect2:
	var pose := target.global_transform
	if projection_builds == 0 or not cached_basis.is_equal_approx(basis) or not cached_mesh_pose.is_equal_approx(pose):
		var lo := Vector2.INF
		var hi := -Vector2.INF
		for surface in target.mesh.get_surface_count():
			var points: PackedVector3Array = target.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in points:
				var point := screen_offset(pose*vertex,basis)
				lo = lo.min(point)
				hi = hi.max(point)
		cached_basis = basis
		cached_mesh_pose = pose
		cached_quad = Rect2(lo,hi-lo)
		projection_builds += 1
	return cached_quad

func _strict_fit(player: Rect2, shelter: Rect2, view: Rect2, panels: Array[Rect2], want: Vector2) -> Vector2:
	var valid := _limits(player.merge(shelter),view).grow(-CLEARANCE)
	if not valid.has_area(): return Vector2.INF
	var xs: Array[float] = [valid.position.x,valid.end.x,clampf(want.x,valid.position.x,valid.end.x)]
	var ys: Array[float] = [valid.position.y,valid.end.y,clampf(want.y,valid.position.y,valid.end.y)]
	var excluded: Array[Rect2] = []
	for panel in panels:
		for subject in [player,shelter]:
			var stop := Rect2(subject.position-panel.end,subject.size+panel.size).grow(CLEARANCE)
			excluded.append(stop)
			for x in [stop.position.x-CLEARANCE,stop.end.x+CLEARANCE]:
				if x>=valid.position.x and x<=valid.end.x: xs.append(x)
			for y in [stop.position.y-CLEARANCE,stop.end.y+CLEARANCE]:
				if y>=valid.position.y and y<=valid.end.y: ys.append(y)
	var best := Vector2.INF
	var score := INF
	for x in xs:
		for y in ys:
			var point := Vector2(x,y)
			var distance := point.distance_squared_to(want)
			if distance<score and not excluded.any(func(r:Rect2): return r.has_point(point)):
				best=point
				score=distance
	return best

func update(world, dt:float) -> void:
	var cam: Camera3D = world.camera
	# Keep the ordinary follow filter running on its own transform. Inspection
	# never supplies fake travel, zoom, or an offset to the normal controller.
	if active and normal_position.is_finite(): cam.global_position = normal_position
	super(world,dt)
	normal_position = cam.global_position
	if not is_instance_valid(target): return
	var feet: Vector3 = world.actor.global_position
	var distance := Vector2(feet.x,feet.z).distance_to(approach)
	var hud = world.opening_hud
	var available: bool = target.is_visible_in_tree() and not world.persist_blocked and world.reset_time<=0. 		and not world.camp_layout.active and not world.snow_truck.mounted and hud.camp_dock.tab.is_empty()
	if not available:
		if active: interrupt()
		return
	if distance>EXIT_RANGE:
		about_to_reenter=false
		if active: _leave()
	if not active and not about_to_reenter and distance<=ENTER_RANGE:
		active=true
		starts+=1
		hud.set_objective_inspection(true)
	if not active: return
	var canvas := cam.get_viewport().get_visible_rect()
	var basis := cam.global_basis
	var ground_up := basis.y.slide(Vector3.UP)
	if not canvas.has_area() or ground_up.length_squared()<.01: return
	var span := view_span(cam.size,canvas.size)
	var view := _screen_rect(hud._safe_rect().intersection(canvas).grow(-minf(canvas.size.x,canvas.size.y)*.027),canvas,span)
	var height := float(world.layout.actor_height)*basis.y.y
	var player := Rect2(Vector2(-.51,-height-.105),Vector2(1.02,height+.205))
	var shell := _mesh_projection(basis)
	shell.position -= screen_offset(feet,basis)
	var base: Vector3=feet+world.camera_follow_offset
	var want := screen_offset(normal_position-base,basis)
	var translate := _strict_fit(player,shell,view,_panel_rects(hud,canvas,span),want)
	framed=translate.is_finite()
	reason="fitted" if framed else "no two-subject fit; using ordinary gameplay camera"
	if framed:
		cam.global_position=base+basis.x*translate.x-ground_up*(translate.y/ground_up.length_squared())
