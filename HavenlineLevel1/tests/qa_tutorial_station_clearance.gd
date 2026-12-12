extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const Workshop := preload("res://tests/qa_workshop_profile.gd")
const TEST := "res://tests/qa_tutorial_station_clearance.gd"
const SCREENS := {
	"Fold7 cover": Vector2i(1080, 2520), "Fold7 inner": Vector2i(1968, 2184),
	"Flip7 inner": Vector2i(1080, 2520), "Flip7 cover": Vector2i(948, 1048),
}

class Display extends "res://field_hud_display.gd":
	func read(_window: Window) -> void: pass

var world
var failures := PackedStringArray()
var candidates := 0

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func project(camera: Camera3D, volume: AABB) -> Rect2:
	var result := Rect2(camera.unproject_position(volume.position), Vector2.ZERO)
	for i in 8:
		result = result.expand(camera.unproject_position(volume.get_endpoint(i)))
	return result

func run() -> void:
	if not Workshop.install_earned_start(OS.get_cmdline_user_args(), 2):
		push_error("Could not seed the earned Level 2 layout")
		quit(1)
		return
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	var book = world.inventory
	for id in ["L2_project_1", "camp_cooker", "saw_bench", "quarry_drill"]:
		if not book.complete(id):
			if not Workshop.fund_legacy(book, [id]):
				failures.append("Could not commission " + id)
				continue
			world._finish_purchase(id)
	world.counter.set_active(true, book.settlement.served)
	var camera: Camera3D = world.camera
	var hud = world.opening_hud
	var metrics := Display.new()
	hud.display_metrics = metrics
	for screen: String in SCREENS:
		var size: Vector2i = SCREENS[screen]
		root.size = size
		world.graphics.refresh_window()
		await process_frame
		metrics.mobile = true
		metrics.foldable = screen.begins_with("Fold")
		metrics.density = 2.2
		metrics.physical_density = 2.2
		metrics.safe = Rect2(0.0, 90.0, size.x, size.y - 200.0)
		metrics.fold = Rect2(size.x * 0.5 - 3.0, 0.0, 6.0, size.y) if screen == "Fold7 inner" else Rect2()
		for font: float in [1.0, 1.3]:
			metrics.font_scale = font
			hud.apply_display_fonts()
			await verify(screen, font, camera, hud)
	if candidates != 48: failures.append("Expected all 48 station, screen and font witnesses")
	print("TUTORIAL_STATIONS ", JSON.stringify({"witnesses":candidates, "failures":Array(failures)}))
	await Session.drain_field_audio(self, world)
	world.free()
	quit(int(not failures.is_empty()))

func volume_for(subject: String) -> AABB:
	if subject == "player":
		return AABB(world.actor.global_position - Vector3(0.36, 0.0, 0.36), Vector3(0.72, 1.90, 0.72))
	if subject == "counter hatch":
		return AABB(world.counter.hatch_shelf.global_position - Vector3(0.44, 0.12, 0.70), Vector3(0.88, 0.44, 1.40))
	if subject == "L2_project_2":
		var mesh: MeshInstance3D = world.carry.receivers[subject].get_node("Brackets")
		return mesh.global_transform * mesh.get_aabb()
	var footprint: Rect2 = world.camp_layout.placement_footprint(subject, world.camp_layout.center(subject))
	return AABB(Vector3(footprint.position.x, 0.0, footprint.position.y),
		Vector3(footprint.size.x, world.camp_layout.HEIGHT[subject], footprint.size.y))

func verify(screen: String, font: float, camera: Camera3D, hud) -> void:
	for subject: String in ["camp_cooker", "saw_bench", "quarry_drill", "counter hatch", "L2_project_2", "player"]:
		var step: String = {
			"camp_cooker": "cook", "saw_bench": "plank", "quarry_drill": "quarry_drill",
			"counter hatch": "L2_serve", "L2_project_2": "L2_project_2", "player": "move"
		}[subject]
		world.tutorial.active_step = step
		var offer := subject if world.inventory.costs.has(subject) else ""
		var heading: String = world.tutorial.HEADINGS.get(step, world.Progress.offer_title(offer) if not offer.is_empty() else "Serve the counter")
		hud.field_status(world.inventory.carried, heading, "", offer)
		hud.set_tutorial_prompt(world.tutorial.PROMPTS.get(step, "Bring resources to the marked station."), false)
		hud.reflow()
		await process_frame
		var target := volume_for(subject)
		# Stage a real orthographic view in which the home position hides
		# the subject, then let the ordinary follow and layout code run.
		camera.global_position = target.get_center() + world.camera_follow_offset
		var projected := camera.unproject_position(target.get_center())
		var wanted: Vector2 = hud.objective.get_global_rect().get_center()
		var aspect := root.get_visible_rect().size
		var span := camera.size / minf(aspect.x, aspect.y)
		var pan: Vector2 = (projected - wanted) * span
		camera.global_position += camera.global_basis.x * pan.x - camera.global_basis.y * pan.y
		var initially_covered: bool = hud.objective.get_global_rect().intersects(project(camera, target))
		world.field_camera.previous_feet = world.actor.global_position
		world.follow_camera(1.0 / 60.0)
		var card: Rect2 = hud.objective.get_global_rect()
		if not initially_covered or card.intersects(project(camera, target)) or not hud._safe_rect().encloses(card):
			print("STATION_RECT ",screen," ",font," ",subject," before=",initially_covered," card=",card," safe=",hud._safe_rect())
			failures.append("%s %.1f %s" % [screen, font, subject])
		var body: Rect2 = hud.tutorial_prompt.get_global_rect()
		var skip: Rect2 = hud.tutorial_skip.get_global_rect()
		var hinge: Rect2 = hud._fold_band()
		var font_height: float = hud.tutorial_prompt.get_theme_font("font").get_height(hud.tutorial_prompt.get_theme_font_size("font_size"))
		var prompt_lines := ceili(body.size.y / maxf(1.0, font_height))
		if body.size.x < 120.0 or prompt_lines > 4:
			failures.append("%s %.1f prompt is %d px by %d lines" % [screen, font, int(body.size.x), prompt_lines])
		if not hud.tutorial_prompt.visible or hud.tutorial_prompt.text.is_empty() \
				or body.size.y < hud.tutorial_prompt.get_minimum_size().y \
				or not card.encloses(body) or not card.encloses(skip) \
				or minf(skip.size.x, skip.size.y) < hud.min_touch_canvas() \
				or (hinge.has_area() and card.intersects(hinge)):
			failures.append("%s %.1f lost the tutorial controls" % [screen, font])
		candidates += 1
