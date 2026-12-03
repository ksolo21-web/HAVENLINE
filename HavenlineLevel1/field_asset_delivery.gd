extends RefCounted
## field_core is mounted by Android before Godot opens the project. Optional
## payloads are resource packs supplied by Play Asset Delivery.
const VEHICLES := "snow_vehicles"
const EXPANDED_CAMP := "expanded_camp"
const TRUCK := "res://assets/snow_truck/snow_truck.glb"
const GARAGE := "res://assets/snow_truck/snow_garage.glb"
const CAMP_PROBE := "res://assets/station_kit/fuel_canister.glb"
const POLL_MS := 1000
const REQUEST_RETRY_MS := 30000

var locate_pack: Callable = _android_pack
var next_poll := {}
var next_request := {}

func available(pack: String, resource: String, request := true) -> bool:
	if ResourceLoader.exists(resource): return true
	if not request: return false
	var now := Time.get_ticks_msec()
	if now < int(next_poll.get(pack, 0)): return false
	next_poll[pack] = now + POLL_MS
	var fetch := now >= int(next_request.get(pack, 0))
	if fetch: next_request[pack] = now + REQUEST_RETRY_MS
	var directory: String = locate_pack.call(pack, fetch)
	if directory.is_empty(): return false
	var path := directory.path_join(pack + ".pck")
	return FileAccess.file_exists(path) and ProjectSettings.load_resource_pack(path, false) and ResourceLoader.exists(resource)

func _android_pack(pack: String, fetch: bool) -> String:
	if not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return ""
	var android = Engine.get_singleton("AndroidRuntime")
	var wrapper = Engine.get_singleton("JavaClassWrapper")
	var bridge = wrapper.wrap("com.godot.game.HavenlinePacks")
	if bridge == null: return ""
	return bridge.locate(android.getApplicationContext(), pack, fetch)
