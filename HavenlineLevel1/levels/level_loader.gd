extends RefCounted
const DIRECTORY := "res://levels/data/"
const Schema = preload("res://levels/level_schema.gd")
const LevelDef = preload("res://levels/level_def.gd")
static var _cache := {}

## Files are selected by registry entries, never by paths supplied by a save.
static func load_level(filename: String) -> LevelDef:
	if _cache.has(filename): return _cache[filename]
	if filename != filename.get_file() or not filename.ends_with(".json") or filename.contains(".."):
		push_error("Level loader: invalid filename")
		return null
	var path := DIRECTORY + filename
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Level loader: cannot open " + path)
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_error("Level loader: %s:%d: %s" % [path,json.get_error_line(),json.get_error_message()])
		return null
	var earlier_offers := {}
	if filename != "w1_l01.json" and json.data is Dictionary and json.data.get("campaign_ordinal", 0) != 1:
		var opening := load_level("w1_l01.json")
		if opening == null: return null
		earlier_offers = opening.offers()
	var problems := Schema.validate(json.data, earlier_offers)
	if not problems.is_empty():
		push_error("Level loader: %s: %s" % [path,"; ".join(problems)])
		return null
	var definition := LevelDef.new(json.data)
	_cache[filename] = definition
	return definition
