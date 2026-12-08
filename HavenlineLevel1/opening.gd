extends "res://field_scene_base.gd"
## Retained source entry point for the historical opening scene and fixtures.
const LegacyHUD := preload("res://opening_hud.gd")
const TRIAL_FENCE := preload("res://assets/field_camp/opening_fence_panel.obj")
const TRIAL_POST := preload("res://assets/field_camp/gate_post.obj")
const TRIAL_LEAF := preload("res://assets/field_camp/opening_gate_leaf.obj")

func create_opening_hud() -> OpeningHUD:
	return LegacyHUD.new()

func hearth_node_name() -> String:
	return "CenteredHearth_StudioTrialOnly"

func install_opening_hearth_visual(vessel_root: Node3D) -> void:
	install_trial_hearth(self, vessel_root)

static func install_trial_hearth(host, vessel_root: Node3D) -> void:
	var hearth := load("res://assets/studio/hearth_trial_02.glb") as PackedScene
	host.model(hearth, vessel_root, 1.8)

func setup_trial_camp_ground() -> void:
	install_trial_camp_ground(self)

func trial_gate_leaf() -> Mesh:
	return TRIAL_LEAF

func setup_trial_gate_markers(gate: Dictionary, at: Vector3) -> void:
	install_trial_gate_markers(self, gate, at)

static func install_trial_gate_markers(host, gate: Dictionary, at: Vector3) -> void:
	var axis := Vector3.RIGHT if gate.orientation == "x" else Vector3.BACK
	for side in [-1, 1]:
		var marker_at := at + axis * float(gate.clear_span) * .52 * float(side)
		marker_at.y = .72
		var marker := Node3D.new()
		marker.name = "%s-technical-marker-%d" % [gate.id, side]
		host.camp_built.add_child(marker)
		marker.position = marker_at
		marker.add_child(_fit_boundary(TRIAL_POST, Vector3(.20, 1.44, .20)))

static func _fit_boundary(mesh: Mesh, dims: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.scale = dims / mesh.get_aabb().size
	piece.position = -mesh.get_aabb().get_center() * piece.scale
	return piece

static func install_trial_camp_ground(host) -> void:
	var r: Array = host.layout.camp_rect_xz
	var w := float(r[2]) - float(r[0])
	var d := float(r[3]) - float(r[1])
	var ctr := Vector3((float(r[0]) + float(r[2])) * .5, .006, (float(r[1]) + float(r[3])) * .5)
	host.floor_at(host.camp_built, Vector3(w, .012, d), ctr, Color("#68747a")).name = "CampOnlySurface"
	for row in host.layout.walls_xz:
		var dims := Vector3(float(row[2]), .95, float(row[3]))
		var wall := StaticBody3D.new()
		host.camp_built.add_child(wall)
		wall.position = Vector3(float(row[0]), .475, float(row[1]))
		wall.add_child(_fit_boundary(TRIAL_FENCE, dims))
		host._add_collision(wall, dims)
		host.camp_colliders.append(wall)
