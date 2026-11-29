extends "res://tests/qa_t11_combined_objective_anchor_render.gd"
## Inject sustained native danger HUD only while unrelated fixture physics is
## paused by the parent. This tests the layout interface, not wolf AI.
var threat_geometry := {}

func draw_requested_objective(shot: String) -> void:
	var hud = field.opening_hud
	if shot != "closed" and shot != "open":
		super(shot)
		return
	var before: Rect2 = hud.objective_screen_bounds()
	var old_active: bool = hud.nearby_threat
	var old_ratio: float = field.get_zoom_ratio()
	hud.set_threat(true)
	for _tick in 4:
		field.follow_camera(1. / 60.)
	# CanvasItem show() may queue redraw. Hold the real warning across
	# process frames before forcing a draw, without advancing fixture physics.
	await process_frame
	await process_frame
	var with_warning: Rect2 = hud.objective_screen_bounds()
	verify(shot + ": native danger reserves 31 logical vertical units", with_warning.position.is_equal_approx(before.position + Vector2(0., 31.)) and hud.threat_chip.is_visible_in_tree() and hud.threat_text.is_visible_in_tree())
	var cue_clear := verify_cue("threat-" + shot) and geometry_clear()
	var details_clear: bool = hud.objective_compact if shot == "closed" else native_details_are_readable(hud)
	verify(shot + ": threat, Objective, shelter status and subjects stay separate", combined.active and combined.framed and cue_clear and details_clear and field.get_zoom_ratio() == old_ratio)
	threat_geometry[shot] = {"before": str(before), "danger": str(hud.threat_chip.get_global_rect()), "objective": str(with_warning), "card": str(cue.get_global_rect()), "effective": combined.effective_ratio, "combined_fit": combined.framed, "clear": cue_clear and details_clear}
	if shot == "open":
		print("T11_INJECTED_DANGER_LAYOUT " + JSON.stringify(threat_geometry))
	super(shot)
	await process_frame
	hud.set_threat(old_active)
	for _tick in 4:
		field.follow_camera(1. / 60.)
	verify(shot + ": disabling injected warning keeps the configured zoom and restores the objective vertical position", hud.objective_screen_bounds().position.is_equal_approx(before.position) and field.get_zoom_ratio() == old_ratio)
