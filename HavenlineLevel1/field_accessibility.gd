extends RefCounted

const Aurora = preload("res://field_aurora.gd")
const PATH: = "user://field-accessibility.cfg"
const OPTIONS: = {"large_ui": false, "reduced_motion": false, "captions": false, "right_stick": false}
const CAPTIONS: = {
	"raid_warning": "Raid approaching", 
	"raid_started": "Raid at the camp", 
	"raid_site_broken": "A camp structure broke", 
	"raid_repelled": "Raid repelled", 
	"raid_site_repaired": "Camp structure repaired", 
	"boss_arrival": "A larger wolf has arrived", 
	"player_hurt": "You took damage", 
	"player_fall": "Returning to safety", 
	"reset": "Returned to safety at full health", 
	"purchase": "Purchase complete", 
	"extract_crude_oil": "Crude oil extracted",
	"deposit_crude_oil": "Crude oil delivered to the refinery",
	"refine_fuel": "Refined fuel added to storage", 
	"deposit_fuel": "Fuel stored"
}
var values: Dictionary = OPTIONS.duplicate()
var appearance: = "System"

func load_preferences() -> void :
	var config: = ConfigFile.new()
	if config.load(PATH) != OK: return
	for key: String in OPTIONS:
		var value: Variant = config.get_value("accessibility", key, OPTIONS[key])
		if value is bool: values[key] = value

	var mode: Variant = config.get_value("display", "appearance", "System")
	if mode in Aurora.MODES: appearance = mode

func cycle_appearance() -> Error:
	var before: = appearance
	appearance = Aurora.MODES[(Aurora.MODES.find(appearance) + 1) % Aurora.MODES.size()]
	var result: = _save()
	if result != OK: appearance = before
	return result

func toggle(key: String) -> Error:
	if not OPTIONS.has(key): return ERR_INVALID_PARAMETER
	values[key] = not values[key]
	var result: = _save()
	if result != OK: values[key] = not values[key]
	return result

func _save() -> Error:
	var config: = ConfigFile.new()
	config.load(PATH)
	config.set_value("display", "appearance", appearance)
	for option: String in OPTIONS:
		config.set_value("accessibility", option, values[option])
	return config.save(PATH)
