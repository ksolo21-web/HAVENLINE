extends "res://field_orbit_scene.gd"
## Retained source entry point for historical orbit fixtures.
const LegacyOpening := preload("res://opening.gd")
const LegacyOrbitHUD := preload("res://orbit_hud.gd")

func create_opening_hud() -> OpeningHUD:
	return LegacyOrbitHUD.new()

func setup_trial_camp_ground() -> void:
	LegacyOpening.install_trial_camp_ground(self)

func trial_gate_leaf() -> Mesh:
	return LegacyOpening.TRIAL_LEAF

func setup_trial_gate_markers(gate: Dictionary, at: Vector3) -> void:
	LegacyOpening.install_trial_gate_markers(self, gate, at)

func hearth_node_name() -> String:
	return "CenteredHearth_StudioTrialOnly"

func install_opening_hearth_visual(vessel_root: Node3D) -> void:
	LegacyOpening.install_trial_hearth(self, vessel_root)

func initial_gather_prompt() -> String:
	return "Approach a resource to gather."
