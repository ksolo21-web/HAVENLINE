extends "res://tests/qa_hit_point_matrix.gd"
## Read both height bands independently for every actual rig.
const MIN_NORMAL_HIP_RATIO := .85
const MIN_LOW_HIP_RATIO := .70

func verify_rigs() -> void:
	super.verify_rigs()
	for name_key: String in totals:
		var rig: Dictionary = totals[name_key]
		record(is_finite(rig.normal) and rig.normal >= MIN_NORMAL_HIP_RATIO,"normal target hip floor",name_key)
		record(is_finite(rig.low) and rig.low >= MIN_LOW_HIP_RATIO,"low target hip floor",name_key)
