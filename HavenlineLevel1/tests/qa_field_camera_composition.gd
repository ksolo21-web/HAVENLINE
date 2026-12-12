extends "res://tests/field_route.gd"

const Session := preload("res://tests/lifecycle_test_profile.gd")
const CameraPolicy := preload("res://field_camera.gd")
const TEST := "res://tests/qa_field_camera_composition.gd"
# The paid Level 1 camp is authored at 10.62 m. Do not take this expected
# value from the live camera; the test still detects scale regressions.
const PAID_L1_SPAN := 10.62 # (22 m core + 1.6 m south recess) × 0.45
const DISPLAYS := [Vector2i(360,840),Vector2i(492,546),Vector2i(896,672),Vector2i(960,540),
	Vector2i(1000,450),Vector2i(960,600),Vector2i(840,360),Vector2i(546,492)]
var checks := {}
var samples := []

func _initialize() -> void:
	if not Session.isolated(self,TEST): run.call_deferred()

func pay(id: String) -> void:
	for kind in field.inventory.remaining(id):
		var amount: int = field.inventory.remaining(id)[kind]
		for i in amount: field.inventory.collect("camera-%s-%s-%d" % [id,kind,i],kind)
		field.inventory.payment(id,kind,false,amount)
	field._finish_purchase(id)

func pose(at: Vector3) -> void:
	field.actor.global_position = at
	field.previous_dry_position = at
	field.actor.velocity = Vector3.ZERO
	for i in 68:
		field.follow_camera(1.0/60.0)
	await process_frame

func visible(at: Vector3) -> bool:
	var canvas := root.get_visible_rect()
	var pixel := camera.unproject_position(at)
	if not canvas.grow(-5.0).has_point(pixel): return false
	var hud = field.opening_hud
	for control in [hud.plate,hud.objective,hud.camp_dock.nav,hud.get_node("HomeCompass")]:
		if control.visible and control.get_global_rect().has_point(pixel): return false
	return not hud.counts_area.has_point(pixel) and not CameraPolicy.quality_plate(hud.quality).has_point(pixel)

func record(label: String, zoom: float, basis: Basis, context: PackedVector3Array, minimum: int) -> void:
	var feet: Vector3 = field.actor.global_position
	var head := feet+Vector3.UP*float(field.layout.actor_height)
	var view := root.get_visible_rect()
	var player_span := camera.unproject_position(head).distance_to(camera.unproject_position(feet)) / minf(view.size.x,view.size.y)
	var baseline := float(field.layout.actor_height)*basis.y.y/PAID_L1_SPAN
	var count := 0
	for point in context:
		if visible(point): count += 1
	checks[label+" uses fixed orthographic angle and body scale"] = camera.projection==Camera3D.PROJECTION_ORTHOGONAL and camera.global_basis.is_equal_approx(basis) and absf(player_span-baseline*zoom)<.002
	checks[label+" keeps the player and nearby action clear of HUD"] = visible(feet) and visible(head) and count>=minimum
	samples.append({"view":label,"screen":str(root.size),"zoom":field.get_zoom_ratio(),"lead_height_short_axis":player_span,"visible_points":count,"context_points":context.size()})

func parked_ticket_fits() -> bool:
	var hud = field.opening_hud
	var card: Rect2 = hud.objective.get_global_rect()
	if not hud.counter_objective_relocated or not hud._safe_rect().encloses(card): return false
	var stick: Control = hud.thumbstick
	var radius: float = stick.EDGE_MARGIN * stick.scale.x
	if stick.visible and card.intersects(Rect2(stick.global_position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)): return false
	if hud.tutorial_skip.visible and not card.encloses(hud.tutorial_skip.get_global_rect()): return false
	if hud.tutorial_prompt.visible and hud.tutorial_prompt.get_line_count() > hud.tutorial_prompt.get_visible_line_count(): return false
	if hud.ticket.fallback: return hud.prompt.get_line_count() <= hud.prompt.get_visible_line_count()
	return hud.ticket.content_height(hud.ticket.size.x) <= hud.ticket.size.y

func pinch() -> void:
	var center := root.get_visible_rect().size*.5
	touch(41,center-Vector2(26,0),true)
	touch(42,center+Vector2(26,0),true)
	var event := InputEventScreenDrag.new()
	event.index = 42
	event.position = center+Vector2(112,0)
	root.push_input(event,true)
	touch(41,center-Vector2(26,0),false)
	touch(42,center+Vector2(112,0),false)

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	for i in 6: await physics_frame
	field.set_physics_process(false)
	camera = field.camera
	var basis := camera.global_basis
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker"]: pay(id)
	field.reveal_countdown = -1.0
	field._apply_hearth(true,false)
	checks["paid Level 1 uses its fixed authored 10.62 m span"] = is_equal_approx(camera.size, PAID_L1_SPAN)
	field.settlement_loop.advance(1.0/60.0)
	# Stage the same three guests by ordinary admission, then let them walk the
	# longer authored route before freezing their poses for camera measurements.
	var queue_settled := false
	for i in 600:
		if field.counter.queue.size() == 3: field.counter.arrival_clock = INF
		field.step_technical_gates(1.0/60.0)
		field.counter.advance(1.0/60.0)
		queue_settled = field.counter.queue.size() == 3
		for slot in field.counter.queue.size():
			var guest: Dictionary = field.counter.queue[slot]
			var feet: Vector3 = guest.body.position
			queue_settled = queue_settled and not guest.entering and feet.is_equal_approx(field.counter._slot(slot))
		if queue_settled: break
	checks["ordinary camp purchases expose a live three-customer queue"] = field.counter.active and field.counter.queue.size()==3
	checks["three admitted guests reach their live queue slots"] = queue_settled
	var queue := PackedVector3Array([field.counter.transfer_focus()])
	for visitor in field.counter.queue:
		queue.append(visitor.body.global_position+Vector3.UP*1.52)
	var service: Vector3 = field.counter.service_point.global_position
	checks["queue framing is tested from the real service zone"] = field.counter.at_service(service)
	var first_order: Node3D = field.counter.queue[0].request if not field.counter.queue.is_empty() else null
	for screen in DISPLAYS:
		field.set_zoom_ratio(1.)
		var old_screen := root.size
		var at := root.get_visible_rect().size*Vector2(.45,.63)
		touch(15,at,true)
		root.size = screen
		field.graphics.refresh_window()
		await process_frame
		checks["display %s clears old touch coordinates" % str(screen)] = old_screen==root.size or field.touch_id<0
		await pose(service)
		record("queue %s normal" % str(screen),1.,basis,queue,4)
		checks["display %s keeps the header at normal zoom" % str(screen)] = not field.opening_hud.counter_objective_relocated
		pinch()
		await pose(service)
		record("queue %s pinch" % str(screen),2.,basis,queue,4)
		checks["display %s keeps the paying order visible at pinch" % str(screen)] = is_instance_valid(first_order) and visible(first_order.global_position)
		checks["display %s parked ticket fits with the default stick" % str(screen)] = parked_ticket_fits()
		var original_stick: bool = field.access.values.right_stick
		field.access.values.right_stick = not original_stick
		field.opening_hud.reflow()
		await pose(service)
		record("queue %s mirrored-stick pinch" % str(screen),2.,basis,queue,4)
		checks["display %s keeps the paying order visible with the mirrored stick" % str(screen)] = is_instance_valid(first_order) and visible(first_order.global_position)
		checks["display %s parked ticket fits with the mirrored stick" % str(screen)] = parked_ticket_fits()
		field.access.values.right_stick = original_stick
		field.opening_hud.reflow()
		var source: Node3D = field.carry.receivers.get(field.next_project)
		if is_instance_valid(source) and source.visible:
			await pose(source.global_position + basis.x*2.72 + Vector3.BACK*.78)
			record("plot %s pinch" % str(screen),2.,basis,PackedVector3Array([source.global_position]),1)
			checks["display %s restores the header outside service at pinch" % str(screen)] = not field.opening_hud.counter_objective_relocated
	field.set_zoom_ratio(1.)
	for direction in [-1.0,1.0]:
		var origin_ := Vector3(-4.0*direction,0,2.7)
		await pose(origin_)
		var fastest := 0.0
		for tick in 75:
			var before := camera.global_position
			field.actor.global_position = origin_+Vector3(direction,0,0)*float(tick)*6.25/60.0
			field.follow_camera(1.0/60.0)
			fastest = maxf(fastest,before.distance_to(camera.global_position))
		checks["context changes stay smooth toward %s" % str(direction)] = fastest < .18
	var from_counter := camera.global_position
	await pose(Vector3(-38.,0.,19.))
	checks["leaving every action clears the last context and follows the new position"] = camera.global_position.distance_to(from_counter)>15. and visible(field.actor.global_position)
	var stable := camera.global_position
	for invalid in [0.0,-1.0,NAN,INF]: field.follow_camera(invalid)
	checks["invalid update intervals leave a finite camera unchanged"] = camera.global_position.is_finite() and camera.global_position.is_equal_approx(stable)
	checks["invalid viewport dimensions return a finite short-axis span"] = CameraPolicy.view_span(13.0,Vector2.ZERO)==Vector2(13.,13.)
	print("FIELD_CAMERA_COMPOSITION ",JSON.stringify({"checks":checks,"samples":samples}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(checks.values().has(false)))
