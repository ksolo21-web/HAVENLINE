extends "res://tests/qa_tool_orientation.gd"
## v7 tip-contact gate: at the contact beat the axe bit / pick point is the head's first contact
## (furthest hull point along the travel, within 3 cm), it arrives within 50 deg of square to its
## travel, and the chop bit sits on the baked trunk's bark (within 3 cm), square to it within 20 deg.
## The in-game bark depth is covered by qa_worker_paid_axe_contacts / qa_worker_harvest.

func _initialize() -> void:
	mode = "tip"
	super()
