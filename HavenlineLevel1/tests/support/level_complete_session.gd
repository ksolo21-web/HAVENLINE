extends RefCounted
## Headless suites inject transport replies. The shipping factory has no way
## to select this helper, and the debug export excludes it.
class Backend extends RefCounted:
	var last_confirm := {}
	var last_admit := {}
	var confirm_count := 0
	var admit_count := 0
	var confirmation := {"status": "ok", "grants": [], "sequence_seen": {}}
	var admission := {"status": "ok", "next_level_admitted": true}

	func is_test() -> bool: return false
	func account_id() -> String: return "qa"

	func confirm_level_complete(request: Dictionary) -> Dictionary:
		confirm_count += 1
		last_confirm = request
		return confirmation

	func admit_next_level(request: Dictionary) -> Dictionary:
		admit_count += 1
		last_admit = request
		return admission

static func inject(world) -> Backend:
	var backend := Backend.new()
	if world.settlement_loop.completion.active(): world.settlement_loop.completion.clear()
	world.settlement_loop.announced_finish = false
	world.settlement_loop.completion.backend = backend
	return backend

static func wait_for_continue(tree: SceneTree, world) -> bool:
	var sequence = world.settlement_loop.completion
	world.settlement_loop.check_completion()
	for frame in 360:
		if not world.is_physics_processing(): sequence.advance(1.0 / 60.0)
		if sequence.can_admit():
			world.tutorial.refresh()
			return true
		await tree.process_frame
	return false
