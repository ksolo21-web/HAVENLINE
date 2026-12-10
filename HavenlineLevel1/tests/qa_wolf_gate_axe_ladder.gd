extends "res://tests/qa_wolf_gate_passage.gd"

func _initialize() -> void:
	expect_early_kill = true
	if not Profile.isolated(self, "res://tests/qa_wolf_gate_axe_ladder.gd"):
		run.call_deferred()
