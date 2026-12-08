extends "res://field_scene_base.gd"
## Retained source entry point for the historical opening scene and fixtures.
const LegacyHUD := preload("res://opening_hud.gd")

func create_opening_hud() -> OpeningHUD:
	return LegacyHUD.new()

func hearth_node_name() -> String:
	return "CenteredHearth_StudioTrialOnly"

func setup_trial_camp_ground() -> void:
	install_trial_camp_ground(self)

static func install_trial_camp_ground(host) -> void:
	var r: Array = host.layout.camp_rect_xz
	var w := float(r[2]) - float(r[0])
	var d := float(r[3]) - float(r[1])
	var ctr := Vector3((float(r[0]) + float(r[2])) * .5, .006, (float(r[1]) + float(r[3])) * .5)
	host.floor_at(host.camp_built, Vector3(w, .012, d), ctr, Color("#68747a")).name = "CampOnlySurface"
	for row in host.layout.walls_xz:
		var wall: StaticBody3D = host._install_fence_block(Vector3(float(row[2]),.95,float(row[3])),Vector3(float(row[0]),.475,float(row[1])))
		host.camp_colliders.append(wall)
