extends Control

const DRAG_LIMIT: = 82.0
const DRAG_DISPLAY_SCALE: = 0.52
const RING_RADIUS: = 50.0
const THUMB_SHADOW_RADIUS: = 21.0

const EDGE_MARGIN: = DRAG_LIMIT * DRAG_DISPLAY_SCALE + THUMB_SHADOW_RADIUS + 2.0

var world
var offset: = Vector2.ZERO
var resting: = true


func install(host) -> void :
	world = host
	name = "MovementThumbstick"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _process(_delta: float) -> void :
	if not is_instance_valid(world) or not world.get("field_ready"):
		return
	if world.trial_camera.pinching or (world.world_map and world.world_map.expanded):
		hide()
		return
	var hud = get_parent()
	if not hud.has_method("_safe_rect") or not world.field_ready or (world.camp_layout and world.camp_layout.active):
		hide()
		return
	var area: Rect2 = hud._safe_rect()
	if not area.has_area():
		hide()
		return
	var display_scale: = minf(1.0, minf(area.size.x, area.size.y) / (2.0 * EDGE_MARGIN))
	scale = Vector2.ONE * display_scale
	var centers: = area.grow( - EDGE_MARGIN * display_scale)
	if world.touch_id < 0:
		if hud.camp_dock and not hud.camp_dock.tab.is_empty():
			hide()
			return
		var edge_x: = area.end.x - 65.0 if world.access.values.right_stick else area.position.x + 65.0
		position = Vector2(edge_x, area.end.y - maxf(135.0, hud.camp_dock.touch_height(area) + 58.0)).clamp(centers.position, centers.end)
		resting = true
		offset = Vector2.ZERO
		queue_redraw()
		show()
		return
	resting = false
	var offset_now: Vector2 = (world.touch_now - world.touch_origin).limit_length(DRAG_LIMIT) * DRAG_DISPLAY_SCALE
	if not visible or offset.distance_squared_to(offset_now) > 0.04:
		offset = offset_now
		queue_redraw()

	position = world.touch_origin.clamp(centers.position, centers.end)
	show()


func _draw() -> void :
	var strength: = 0.52 if resting else 0.83
	var palette: Dictionary = get_parent().aurora
	var edge: Color = palette.edge
	var accent: Color = palette.accent
	var surface: Color = palette.surface
	draw_circle(Vector2.ZERO, RING_RADIUS, Color(surface, 0.48 * strength), true, -1, true)
	draw_arc(Vector2.ZERO, RING_RADIUS, 0.0, TAU, 48, Color(edge, 0.68 * strength), 2.25, true)
	draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 48, Color(accent, 0.7 * strength), 1.75, true)
	for i in 4:
		var dir: = Vector2.UP.rotated(i * PI * 0.5)
		var side: = dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([dir * 43.0, dir * 35.0 + side * 5.0, dir * 35.0 - side * 5.0]), Color(accent, 0.9 * strength))
	draw_circle(offset + Vector2(0, 1), THUMB_SHADOW_RADIUS, Color(0.12, 0.16, 0.22, 0.2), true, -1, true)
	draw_circle(offset, 20.0, Color(surface, 0.9 * strength), true, -1, true)
