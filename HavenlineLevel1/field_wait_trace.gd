extends RefCounted
## A perf probe registers the array only while it is measuring the main thread.
const EVENTS := &"havenline_frame_waits"

static func finish(site: StringName, start_us: int) -> void:
	var elapsed := Time.get_ticks_usec() - start_us
	if elapsed <= 1000 or not Thread.is_main_thread() or not Engine.has_meta(EVENTS): return
	var events: Array = Engine.get_meta(EVENTS)
	events.append({"site": site, "elapsed_ms": elapsed / 1000.0,
		"phase": "physics" if Engine.is_in_physics_frame() else "process"})
