extends "res://tests/field_route.gd"

const Opening = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const VIEW := Vector2i(3840, 2160)
var socket := StreamPeerTCP.new()
var frame := 0
var role := 4
var results := {}
var marks := []
var measure := {}
var last_state := ""

func record_fit() -> void:
	var donor = field.fuel_salvage
	if not donor.working or not donor.tool.visible: return
	var motion = field.character_motion if role == 1 else donor.alternative_motion
	var fit: Dictionary = donor.PRY_FITS[role]
	var right: int = motion.arms[1][2]
	var frame: Transform3D = motion.rig.get_bone_global_pose(right)
	var palm: Vector3 = motion.rig.to_global(frame * (fit.palm as Vector3))
	var handle: Vector3 = donor.tool.to_global(fit.grip)
	measure["palm_samples"] += 1
	measure["max_palm_error_m"] = maxf(measure.max_palm_error_m,palm.distance_to(handle))
	var tip: Vector3 = donor.tool.to_global(donor.TIP)
	if donor.feedback_left > 0. and absf(donor.elapsed/donor.CYCLE-donor.CONTACT_PHASE)<.045:
		measure["contact_samples"] += 1
		measure["max_contact_error_m"] = maxf(measure.max_contact_error_m,tip.distance_to(donor.impact.global_position))


func sample(detail: String, capture := true) -> void:
	await physics_frame
	await process_frame
	record_fit()
	if not capture: return
	var donor = field.fuel_salvage
	var state := "%s/%d/%d/%s" % [detail,donor.supply,field.inventory.carried.fuel,donor.impact.visible]
	if state != last_state:
		last_state = state
		marks.append({"frame":frame,"phase":detail,"stock":donor.supply,"fuel":field.inventory.carried.fuel,
			"glint":donor.impact.visible,"zoom":field.get_zoom_ratio(),"orbit":field.character_kit.active})
	RenderingServer.force_draw(false,1. / 60.)
	var shot := root.get_texture().get_image()
	assert(shot.get_size()==VIEW)
	assert(field.graphics.ultra and is_equal_approx(root.scaling_3d_scale,1.0))
	shot.convert(Image.FORMAT_RGB8)
	assert(socket.put_data(shot.get_data())==OK)
	frame += 1

func inspect_role(number: int) -> void:
	role = number
	measure = {"palm_samples":0,"max_palm_error_m":0.,"contact_samples":0,"max_contact_error_m":0.}
	var donor = field.fuel_salvage
	var at: Vector3 = donor.SITE
	var near := at + Vector3.RIGHT * 1.45
	var far := at + Vector3.RIGHT * 2.7
	field.actor.global_position = far
	camera.global_position = far + field.camera_follow_offset
	field.actor.rotation.y = -PI * .5
	assert(field.set_player_character(role) or field.player_character() == role)
	for i in 9: await sample("settled", false)
	var initial_stock: int = donor.supply
	for i in 75:
		var reached := move_to([near.x, near.z], .18)
		await sample("approach")
		if reached: break
	steer(Vector2.ZERO)
	var hit := false
	for i in 111:
		await sample("work")
		if donor.supply == initial_stock - 1: hit = true
		if hit and donor.working and donor.elapsed < .025:
			break
	var recovered: bool = hit and donor.elapsed < .025
	for i in 15: await sample("second_anticipation")
	var preempted: bool = donor.working and donor.elapsed > .08 and donor.elapsed < donor.CYCLE * donor.CONTACT_PHASE
	for i in 54:
		var reached := move_to([far.x, far.z], .19)
		await sample("leave_before_contact")
		if reached: break
	steer(Vector2.ZERO)
	for i in 90: await sample("ordinary_orbit")
	var safe: bool = field.character_kit.active and not donor.tool.visible and not donor.working
	results[str(role)] = {"one_contact":donor.supply==initial_stock-1, "complete_cycle":recovered,
		"interrupted_before_contact":preempted, "returned_to_orbit":safe}
	print("PRY_ROLE ", role, " ", JSON.stringify({"checks":results[str(role)],"measurement":measure}))

func run() -> void:
	socket.connect_to_host("127.0.0.1", 24991)
	for i in 180:
		socket.poll()
		if socket.get_status()==StreamPeerTCP.STATUS_CONNECTED: break
		OS.delay_msec(10)
		await process_frame
	assert(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	field = Opening.instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	for i in 9: await physics_frame
	origin = field.opening_hud.get_node("MovementThumbstick").position
	for enemy in field.enemies.duplicate(): field.encounters._remove(enemy)
	field.encounters.remaining = 600.
	await inspect_role(role)
	socket.disconnect_from_host()
	print("NATIVE_PRY ", JSON.stringify({"frames":frame,"resolution":[3840,2160],"fps":60,"render_scale":root.scaling_3d_scale,
		"checks":results,"markers":marks,"fuel":field.inventory.carried.fuel,"fixed_camera":root.get_camera_3d()==camera,"ultra":field.graphics.ultra}))
	await Session.drain_field_audio(self, field)
	field.queue_free()
	await process_frame
	quit(int(results.values().any(func(r): return r.values().has(false))))
