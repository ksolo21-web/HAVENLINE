extends "res://tests/t11_shelter_inspection_camera.gd"
## QA-only camera adds the actual shelter status card as a jointly solved obstacle.
var card: Control
var local_panels: Callable
var proposed := Rect2()
var probe_card_size := Vector2.ZERO
var last := Vector2.INF

func _strict_fit(player: Rect2, shelter: Rect2, view: Rect2, panels: Array[Rect2], want: Vector2) -> Vector2:
	if not is_instance_valid(card) or not local_panels.is_valid() or not probe_card_size.is_finite() or probe_card_size.x <= 0.:
		proposed = Rect2()
		return Vector2.INF
	var canvas := field.get_viewport().get_visible_rect()
	var hud = field.opening_hud
	var span := view_span(field.camera.size, canvas.size)
	var safe: Rect2 = hud._safe_rect().intersection(canvas).grow(-5.)
	var blocks: Array[Rect2] = local_panels.call()
	# Preserve all native masks even if a native control was not included in the regular fit.
	var obstacles := panels.duplicate()
	for panel: Rect2 in blocks:
		obstacles.append(_screen_rect(panel, canvas, span))
	var want_card := Vector2(safe.position.x, maxf(hud.objective.position.y, safe.position.y))
	var proposed_points: Array[Vector2] = []
	if last.is_finite():
		proposed_points.append(last)
	proposed_points.append(want_card)
	for x: float in [safe.position.x, safe.end.x - probe_card_size.x]:
		proposed_points.append(Vector2(x, safe.position.y))
		proposed_points.append(Vector2(x, safe.end.y - probe_card_size.y))
		for block: Rect2 in blocks:
			proposed_points.append(Vector2(x, block.end.y + 1.))
			proposed_points.append(Vector2(x, block.position.y - probe_card_size.y - 1.))
	proposed = Rect2()
	for point: Vector2 in proposed_points:
		var next := Rect2(point, probe_card_size)
		if not safe.encloses(next) or blocks.any(func(other: Rect2): return other.intersects(next)):
			continue
		var extra := obstacles.duplicate()
		extra.append(_screen_rect(next.grow(9.), canvas, span))
		var translation := super(player, shelter, view, extra, want)
		if translation.is_finite():
			proposed = next
			last = point
			return translation
	return Vector2.INF
