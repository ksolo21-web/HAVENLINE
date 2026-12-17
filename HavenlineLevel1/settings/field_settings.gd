extends RefCounted
## Device preferences only. Audio keeps its original file and bus owners.
const PATH := "user://field-settings.cfg"
const CHOICES := {
	"haptics":["Full","Low","Off"],"contrast":["Off","On"],"cues":["Off","On"],
	"text":["Standard","Large","Extra large"],"stick":["Standard","Low","High"],
	"fps":["Default","60","30"]}
static var values := {}
static var original_limit := -1

static func read(path:=PATH) -> void:
	var file := ConfigFile.new()
	var ok := file.load(path)==OK
	for key in CHOICES:
		var value = file.get_value("device",key,CHOICES[key][0]) if ok else null
		values[key] = value if value is String and value in CHOICES[key] else CHOICES[key][0]

static func save(path:=PATH) -> Error:
	var file := ConfigFile.new()
	for key in CHOICES: file.set_value("device",key,values[key])
	return file.save(path)

static func boot() -> void:
	read()
	cap()

static func cap() -> void:
	if original_limit<0: original_limit = Engine.max_fps
	Engine.max_fps = original_limit if values.fps=="Default" else int(values.fps)

static func text_factor() -> float:
	return {"Large":1.10,"Extra large":1.20}.get(values.get("text"),1.0)

static func movement(delta:Vector2) -> Vector2:
	var factor:float = {"Low":0.8,"High":1.25}.get(values.get("stick"),1.0)
	return (delta*factor/82.0).limit_length()

static func strength(input:float) -> float:
	match values.get("haptics"):
		"Off": return 0.0
		"Low": return input*0.4
	return input

static func cues() -> bool:
	return values.get("cues")=="On"

static func palette(base:Dictionary) -> Dictionary:
	if values.get("contrast")!="On": return base
	var colors := base.duplicate()
	colors.panel = colors.solid
	colors.surface = colors.solid
	colors.edge = colors.ink
	colors.muted = colors.ink
	return colors
