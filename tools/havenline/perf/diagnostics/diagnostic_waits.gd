extends RefCounted
## Observation-only wrappers installed in the disposable #157 comparison checkout.
const WaitTrace = preload("res://field_wait_trace.gd")

static func load_threaded_request(path: String, type := "", subthreads := false) -> Error:
	var start := Time.get_ticks_usec()
	var result := ResourceLoader.load_threaded_request(path, type, subthreads)
	WaitTrace.finish(&"ResourceLoader.load_threaded_request", start)
	return result

static func load_threaded_get_status(path: String) -> int:
	var start := Time.get_ticks_usec()
	var result := ResourceLoader.load_threaded_get_status(path)
	WaitTrace.finish(&"ResourceLoader.load_threaded_get_status", start)
	return result

static func load_threaded_get(path: String) -> Resource:
	var start := Time.get_ticks_usec()
	var result := ResourceLoader.load_threaded_get(path)
	WaitTrace.finish(&"ResourceLoader.load_threaded_get", start)
	return result
