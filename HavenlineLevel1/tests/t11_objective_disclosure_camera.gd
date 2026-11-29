extends "res://tests/t11_combined_inspection_camera.gd"
## QA-only composition policy: native details may occupy the 2× shelter fit.
## Try a wider presentation span without changing the player's zoom preference.
## If even the normal span cannot fit the HUD, leave the native details open
## and use the existing normal follow path; never hide details to force a fit.
const ORBIT_ZOOM := preload("res://orbit_camera.gd")
const EXPANDED_FALLBACK_RATIOS := [1.85, 1.7, 1.55, 1.4, 1.25, 1.0]
var requested_ratio := 1.0
var effective_ratio := 1.0
var sync_cue: Callable

func update(world, dt: float) -> void:
	var camera: Camera3D = world.camera
	requested_ratio = world.get_zoom_ratio()
	effective_ratio = requested_ratio
	camera.size = ORBIT_ZOOM.NORMAL_SPAN / requested_ratio
	super(world, dt)
	var hud = world.opening_hud
	if active and not framed and hud.objective_inspection and not hud.objective_compact:
		var canvas := camera.get_viewport().get_visible_rect()
		var feet: Vector3 = world.actor.global_position
		var basis := camera.global_basis
		var ground_up := basis.y.slide(Vector3.UP)
		if canvas.has_area() and ground_up.length_squared() >= .01:
			var player_height := float(world.layout.actor_height) * basis.y.y
			var player := Rect2(Vector2(-.51, -player_height - .105), Vector2(1.02, player_height + .205))
			var shell := _mesh_projection(basis)
			shell.position -= screen_offset(feet, basis)
			var base: Vector3 = feet + world.camera_follow_offset
			var want := screen_offset(normal_position - base, basis)
			for candidate: float in EXPANDED_FALLBACK_RATIOS:
				if candidate >= requested_ratio:
					continue
				camera.size = ORBIT_ZOOM.NORMAL_SPAN / candidate
				var span := view_span(camera.size, canvas.size)
				var safe: Rect2 = hud._safe_rect().intersection(canvas).grow(-minf(canvas.size.x, canvas.size.y) * .027)
				var translate := _strict_fit(player, shell, _screen_rect(safe, canvas, span), _panel_rects(hud, canvas, span), want)
				if not translate.is_finite():
					continue
				camera.global_position = base + basis.x * translate.x - ground_up * (translate.y / ground_up.length_squared())
				framed = true
				effective_ratio = candidate
				reason = "fitted wider for disclosed native Objective"
				break
			if not framed:
				camera.size = ORBIT_ZOOM.NORMAL_SPAN / requested_ratio
				camera.global_position = normal_position
	if sync_cue.is_valid():
		sync_cue.call()

func _leave() -> void:
	super()
	if is_instance_valid(field) and is_instance_valid(field.camera):
		field.camera.size = ORBIT_ZOOM.NORMAL_SPAN / requested_ratio
		effective_ratio = requested_ratio

func detach() -> void:
	sync_cue = Callable()
	super()
