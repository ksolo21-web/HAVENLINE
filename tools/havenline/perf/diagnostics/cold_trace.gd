extends RefCounted
## Installed only in temporary diagnostic copies.
static var events: Array = []
static var phase := "boot"
const FONT = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")

static func snapshot() -> Dictionary:
	return {"us": Time.get_ticks_usec(), "static": OS.get_static_memory_usage(),
		"video": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}

static func record(site: String, before: Dictionary) -> void:
	var after := snapshot()
	events.append({"site": site, "phase": phase, "us": after.us-before.us,
		"static_bytes": after.static-before.static, "video_bytes": after.video-before.video})

static func atlas() -> Dictionary:
	var result := {}
	var server := TextServerManager.get_primary_interface()
	for rid: RID in FONT.get_rids():
		for entry: Dictionary in server.font_get_size_cache_info(rid):
			var key := "%s/%s/%s" % [rid.get_id(), entry.size_px, entry.get("viewport_oversampling", 1)]
			result[key] = [entry.glyphs, entry.textures_size]
	return result

static func challenge(item: RID, scale_factor: Vector2) -> void:
	# These use the same face, size and message construction as the threat label
	# and the first real raid warning/attack. Run in the viewport's _draw context.
	var before := atlas()
	for warning in ["Wolves nearby", "Wolf attacking"]:
		FONT.draw_string(item, Vector2.ZERO, warning, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	const Sites = preload("res://field_raid_sites.gd")
	const Clock = preload("res://field_raid_director.gd")
	for entrance: String in Clock.ENTRANCES:
		for text in ["Raid · %s in 5:00" % Sites.TITLES[entrance], "Raid · %s %d HP" % [Sites.TITLES[entrance], Clock.MAX_HP[entrance]]]:
			FONT.draw_string(item, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	var after := atlas()
	events.append({"site":"glyph_challenge","phase":phase,"scale":str(scale_factor),
		"already_cached":not before.is_empty() and before == after, "caches":after})
