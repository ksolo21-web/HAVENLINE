extends "res://tests/t11_objective_disclosure_camera.gd"
## QA-only: the expanded panel temporarily moves the shelter card.
## Restore the prior compact anchor when it is still feasible; the existing
## combined solver checks it against current HUD, mesh and player bounds.
var last_compact := Vector2.INF
var previously_disclosed := false

func update(world, dt: float) -> void:
	var hud = world.opening_hud
	var disclosed: bool = active and hud.objective_inspection and not hud.objective_compact
	if previously_disclosed and not disclosed and active:
		last = last_compact
	super(world,dt)
	if not active:
		last_compact = Vector2.INF
		previously_disclosed = false
		return
	previously_disclosed = hud.objective_inspection and not hud.objective_compact
	if not previously_disclosed and framed and proposed.has_area():
		last_compact = proposed.position

func _leave() -> void:
	super()
	last_compact = Vector2.INF
	previously_disclosed = false
