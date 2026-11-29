extends "res://tests/qa_t11_reinforced_shared_robust.gd"
## Lead/door jamb visual separation in the exact same alternate fixture.
const LOCKED_SITE := Vector2(-3.5, 2.325)
const LOCKED_STAND := Vector2(-4.8, 4.53893)
## Deliberately larger than the inset tread witness. It includes the wider
## external stone step and vertical jamb silhouette, not just an opening slot.
const EXTERIOR := AABB(Vector3(-.49,-.883,.64),Vector3(.98,1.283,.48))
var doorway_trials := {}

func projected_exterior() -> Rect2:
	var upgrade: Node3D = shelter.get_child(0)
	var world := upgrade.global_transform
	var first: bool = true
	var door_box := Rect2()
	for corner in range(8):
		var local := EXTERIOR.get_endpoint(corner)
		var p: Vector2 = field.camera.unproject_position(world * local)
		door_box = Rect2(p,Vector2.ZERO) if first else door_box.expand(p)
		first = false
	return door_box

func projected_player() -> Rect2:
	var camera: Camera3D = field.camera
	var canvas:Rect2 = root.get_visible_rect()
	var span := CampCamera.view_span(camera.size,canvas.size)
	var basis := camera.global_basis
	var head := float(field.layout.actor_height)*basis.y.y
	var foot := camera.unproject_position(field.actor.global_position)
	return Rect2(foot+Vector2(-.51,-head-.105)/span*canvas.size,Vector2(1.02,head+.205)/span*canvas.size)

func doorway_actor_screen_probe() -> Dictionary:
	var ext := projected_exterior()
	var avatar := projected_player()
	var gap := Vector2(maxf(ext.position.x-avatar.end.x,avatar.position.x-ext.end.x),maxf(ext.position.y-avatar.end.y,avatar.position.y-ext.end.y)).max(Vector2.ZERO).length()
	return {"outer_rectangle":str(ext),"player_rectangle":str(avatar),"projected_surfaces_disjoint":not ext.grow(5.).intersects(avatar),"screen_separation_logical_px":gap}

func probe_fit(stand:Vector2,zoom:float) -> bool:
	if not selected_site.is_equal_approx(LOCKED_SITE) or not is_zero_approx(shelter.rotation.y):
		return false
	if not super(stand,zoom):
		return false
	var report := doorway_actor_screen_probe()
	doorway_trials["%s_%s"%[str(stand),str(zoom)]]=report
	return report.projected_surfaces_disjoint

func find_candidate(shell:Rect2,area:Dictionary) -> bool:
	var found := super(shell,area) if DisplayServer.get_name()=="headless" else revalidate_pinned(shell)
	inspection["doorway_diagnostics"] = doorway_trials
	verify("same reviewed site, actual native perimeter and external route admission",found and selected_site.is_equal_approx(LOCKED_SITE) and is_zero_approx(shelter.rotation.y) and not chosen_placement.is_empty() and chosen_placement.native_padded_perimeter_clearance)
	if found:
		chosen_placement["evaluated_exterior_proxy_model_space"]=str(EXTERIOR)
		chosen_placement["lateral_doorway_camera_trials"]=doorway_trials
	return found

func read_frame(zoom:float,save:bool) -> void:
	await super(zoom,save)
	if selected_kind!="candidate":
		return
	var report := doorway_actor_screen_probe()
	inspection["candidate-zoom-%.1f"%zoom]["doorway_player_screen_separation"] = report
	verify("zoom-%.1f exterior closed leaf and stoop stay visually separate from player proxy"%zoom,report.projected_surfaces_disjoint)

func revalidate_pinned(shell: Rect2) -> bool:
	# The headless pass finds (not assumes) this point. Cold graphical captures
	# revalidate it without retaining scripted GPU-side search allocations.
	selected_site = LOCKED_SITE
	shelter.global_position = Vector3(LOCKED_SITE.x,0.,LOCKED_SITE.y)
	shelter.rotation.y = 0.
	var starter := shallow_audit(LOCKED_SITE,starter_footprint,0.)
	var reinforced := shallow_audit(LOCKED_SITE,shell,0.)
	if not starter.valid or not reinforced.valid or minf(starter.door_margin,reinforced.door_margin) < .10:
		return false
	var stand := LOCKED_STAND
	var floor:Rect2 = layout.bounds()
	var radius := float(field.layout.actor_radius)
	var body:Rect2 = reinforced.body
	var at := Vector3(stand.x,0.,stand.y)
	var door:Vector2 = reinforced.door
	var local_clear: bool = field.settlement_loop.conveyors.network.pedestrian_clear(at,at)
	var wall_clear: bool = field.field_env.travel_clear(at,at,radius+.16)
	var pad_clear: bool = not body.grow(radius+.10).has_point(stand) and floor.grow(-radius-.50).has_point(stand)
	if not local_clear or not wall_clear or not pad_clear:
		return false
	var starter_access := goal_access(starter.geometry,LOCKED_SITE)
	var upgraded_access := goal_access(reinforced.geometry,LOCKED_SITE)
	if not starter_access.regressed_goals.is_empty() or not upgraded_access.regressed_goals.is_empty():
		return false
	var all_routes := routes(LOCKED_SITE,reinforced.geometry,layout.obstacles(),{"stand":stand,"exterior":door})
	var starter_route := routes(LOCKED_SITE,starter.geometry,layout.obstacles(),{"exterior":starter.door})
	var door_segment: bool = field.settlement_loop.conveyors.network.pedestrian_clear(Vector3(door.x,0.,door.y+.25),Vector3(door.x,0.,door.y))
	if all_routes.is_empty() or starter_route.is_empty() or not door_segment or not probe_fit(stand,2.) or not probe_fit(stand,1.):
		return false
	chosen_placement = {"site":str(LOCKED_SITE),"stand":str(stand),"yaw":0.,"native_padded_perimeter_clearance":wall_clear,
		"standing_floor_edge_margin_m":floor.end.y-stand.y, "mode":"exact point revalidated; not exploratory search",
		"starter_door_margin_m":starter.door_margin,"reinforced_door_margin_m":reinforced.door_margin, "starter_goals":starter_access,
		"reinforced_goals":upgraded_access, "external_door_points":all_routes.exterior,"external_stand_points":all_routes.stand}
	return true
