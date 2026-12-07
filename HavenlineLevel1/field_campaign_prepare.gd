extends RefCounted

const Levels = preload("res://levels/level_registry.gd")
var world
var stage: Dictionary
var paths := {}
var missing := {}
var next_pad := 0
var failed := false
var failed_pad := ""

func _init(host, ordinal: int) -> void:
	world = host
	Levels.by_ordinal(ordinal)
	stage = world.campaign_stage(ordinal)
	for id: String in stage.ids:
		for asset: String in Levels.offer_definition(id).get("station_kit", []):
			if paths.has(asset) or missing.has(asset) or asset == "pad_stock": continue
			var path: String = world.campaign_art[asset]
			if ResourceLoader.exists(path):
				_queue(asset, path)
			else:
				missing[asset] = path

func _queue(asset: String, path: String) -> void:
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		failed = true
	else:
		paths[asset] = path

func poll() -> void:
	for asset: String in paths.keys():
		var path: String = paths[asset]
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS: pass
			ResourceLoader.THREAD_LOAD_LOADED:
				var start := Time.get_ticks_usec()
				var packed := ResourceLoader.load_threaded_get(path)
				if not stage.is_empty(): stage.assets[asset] = packed
				preload("res://field_wait_trace.gd").finish(&"Campaign.loaded_scene", start)
				paths.erase(asset)
			_:
				failed = true
				paths.erase(asset)

func advance() -> void:
	poll()
	if not missing.is_empty():
		var delivery = world.asset_delivery
		delivery.available(delivery.EXPANDED_CAMP, delivery.CAMP_PROBE)
		for asset: String in missing.keys():
			var path: String = missing[asset]
			if ResourceLoader.exists(path):
				missing.erase(asset)
				_queue(asset, path)
	if failed or not missing.is_empty() or not paths.is_empty(): return
	if next_pad < stage.ids.size():
		var id: String = stage.ids[next_pad]
		failed = not world._stage_campaign_pad(stage, id)
		if failed: failed_pad = id
		next_pad += 1

func ready() -> bool:
	return not failed and missing.is_empty() and paths.is_empty() and next_pad == stage.ids.size()

func drain_at_exit() -> void:
	for path: String in paths.values():
		if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(path)
	paths.clear()

func restage() -> void:
	var ordinal: int = stage.ordinal
	var assets: Dictionary = stage.assets
	cancel()
	stage = world.campaign_stage(ordinal)
	stage.assets = assets
	next_pad = 0
	failed = false
	failed_pad = ""

func cancel() -> void:
	if not stage.is_empty():
		stage.root.queue_free()
		stage = {}

func publish() -> void:
	world.publish_campaign_stage(stage)
	stage = {}
