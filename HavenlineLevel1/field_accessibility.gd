extends RefCounted

const Aurora = preload("res://field_aurora.gd")
const DEFAULT_PATH := "user://field-accessibility.cfg"
const OPTIONS := {"large_ui": false, "reduced_motion": false, "captions": false, "right_stick": false}

const CAPTIONED := {
	"approach": "A wolf approaches",
	"wolf_brace": "A wolf prepares to lunge",
	"boss_arrival": "A larger wolf arrives",
	"boss_defeat": "The larger wolf falls",
	"raid_warning": "Raid approaching",
	"raid_site_broken": "A camp structure breaks",
	"raid_site_repaired": "A camp structure is repaired",
	"player_fall": "Returning to safety",
	"reset": "You return to safety at full health",
	"purchase": "Purchase complete",
	"survivor_rescued": "A survivor joins you",
	"survivor_fallen": "Your survivor falls",
	"owl_fallen": "Your owl falls",
	"truck_wreck": "The truck breaks down",
	"truck_repair": "The truck is repaired",
	"truck_rebuy": "A replacement truck is ready",
	"stag_harvest": "The stag falls",
	"world_complete": "World 1 complete",
}
const CAPTIONS := CAPTIONED

const EXEMPT_ROUTINE := {
	"step_camp": "Repeated footfalls on camp ground.",
	"step_snow": "Repeated footfalls in snow.",
	"swing": "Repeated tool swings.",
	"player_attack": "Repeated attack motion.",
	"impact_wood": "Repeated strikes on timber.",
	"impact_stone": "Repeated strikes on masonry.",
	"impact_coal": "Repeated strikes using the stone cue.",
	"impact_metal": "Repeated strikes using the stone cue.",
	"impact_slate": "Repeated strikes using the stone cue.",
	"carry": "Repeated changes to the carried load.",
	"pickup_partial": "Repeated partial pickups.",
	"pickup_full": "Repeated pickups.",
	"worker_pickup": "Repeated helper pickups.",
	"worker_delivery": "Repeated helper deliveries.",
	"drop_wood": "Repeated timber drops.",
	"drop_stone": "Repeated stone drops.",
	"drop_coal": "Repeated coal drops using the stone cue.",
	"drop_metal": "Repeated metal drops using the stone cue.",
	"drop_slate": "Repeated slate drops using the stone cue.",
	"drop_meat": "Repeated meat drops.",
	"drop_crude_oil": "Short oil drop sound, separate from the extraction.",
	"deposit_wood": "Repeated deliveries to stock.",
	"deposit_stone": "Repeated deliveries to stock.",
	"deposit_meat": "Repeated deliveries to stock.",
	"deposit_coal": "Repeated deliveries using the stone cue.",
	"deposit_metal": "Repeated deliveries using the stone cue.",
	"deposit_slate": "Repeated deliveries using the stone cue.",
	"deposit_fuel": "Repeated deliveries to fuel stock.",
	"deposit_crude_oil": "Repeated deliveries use the short fuel deposit cue.",
	"spend_wood": "Repeated individual payments.",
	"spend_stone": "Repeated individual payments.",
	"spend_meat": "Repeated individual payments.",
	"spend_coal": "Repeated payments use the stone cue.",
	"spend_metal": "Repeated payments use the stone cue.",
	"spend_slate": "Repeated payments use the stone cue.",
	"deplete_wood": "Repeated harvesting feedback.",
	"deplete_stone": "Repeated mining feedback.",
	"deplete_coal": "Repeated harvesting uses the stone cue.",
	"deplete_metal": "Repeated harvesting uses the stone cue.",
	"deplete_slate": "Repeated harvesting uses the stone cue.",
	"regrow_wood": "Routine background resource returns.",
	"regrow_stone": "Routine background resource returns.",
	"regrow_coal": "Routine returns use the stone cue.",
	"regrow_metal": "Routine returns use the stone cue.",
	"regrow_slate": "Routine returns use the stone cue.",
	"gate_latch": "Routine closing sound.",
	"hit": "Repeated hit confirmation.",
	"enemy_attack": "Rapid attack cue follows the discrete windup cue.",
	"owl_dive": "Repeated attack Foley below the caption interval.",
	"owl_hit": "Repeated hit confirmation.",
	"tower_hit": "Repeated hit confirmation.",
	"survivor_hit": "Repeated hit confirmation.",
	"owl_hit_received": "Repeated hit confirmation.",
	"survivor_defends": "Repeated defense strikes use timber impact audio.",
	"meat": "Repeated harvest yield Foley.",
	"meal_handoff": "Repeated customer deliveries.",
	"conveyor_dispatch": "Repeated dispatch motion.",
	"conveyor_delivery": "Repeated conveyor stock delivery.",
}
const EXEMPT_VISIBLE := {
	"gate": "The gate visibly moves.",
	"equip_axe": "The player's equipped tool changes on screen.",
	"equip_pickaxe": "The player's equipped tool changes on screen.",
	"build": "The purchased structure appears.",
	"rise": "Part of the visible construction reveal.",
	"reveal": "The new area or equipment appears.",
	"victory": "The paid axe upgrade and its reveal are visible.",
	"defeat": "The common wolf falls and drops meat.",
	"wolf_return": "The wave appears and the threat indicator updates. Preserve any simultaneous boss warning.",
	"player_hurt": "Health and the damage reaction update on screen. Cue interval is 0.24 seconds.",
	"raid_started": "The raid warning changes to the active threat indicator.",
	"raid_ended": "The repair banner announces the end of the raid.",
	"raid_repelled": "The existing raid completion banner announces the result.",
	"raid_site_hit": "The structure shows an on-screen damage number.",
	"extract_crude_oil": "Extracted oil is shown as a physical drop. The pry cue is below the caption interval.",
	"refine_fuel": "The refinery and fuel stock visibly update. The deposit cue is below the caption interval.",
	"cooker_start": "The kitchen progress bar starts.",
	"meal_ready": "The finished meal appears at the outfeed.",
	"meal_served": "The customer and till show the sale.",
	"next_level": "The chapter indicator changes to Level 2.",
	"level_complete": "Camp complete. Confirming the camp record.",
	"plot_gems_confirmed": "The confirmed plot reveals its fence and floor when camp is safe.",
	"shore_cast": "The cast puts a visible catch onto the dock belt.",
	"shore_catch_arrived": "The catch appears in the crate.",
	"shore_catch_unloaded": "The fishing panel shows the catch moving from crate to carried stock.",
	"shore_catch_delivered": "The fishing panel counts the delivered catch.",
	"process_wood": "The saw and its progress bar are visible.",
	"process_stone": "The drill and its progress bar are visible.",
	"process_done": "The finished product appears at the outfeed.",
	"product_pickup": "Finished goods move to the player's pack.",
	"goods_stored": "Stored goods and the stock counts update.",
	"stock_withdrawn": "Stock moves into the player's pack.",
	"counter_pickup": "Cash moves from the till to the player or helper.",
	"counter_dropoff": "Goods move into the counter stock.",
	"conveyor_hold": "The conveyor visibly stops.",
	"conveyor_restart": "The conveyor visibly resumes.",
	"truck_salvage": "Recovered cargo and stock are visible.",
	"truck_enter": "The player takes control of the truck.",
	"truck_load": "Cargo appears in the truck.",
	"truck_unload": "Cargo transfers to the depot.",
	"truck_garage_door": "The garage door visibly moves.",
	"truck_damage": "The truck's HP display updates after impact.",
	"tower_fire": "Each repeated shot has a visible bolt.",
	"stag_hit": "The stag shows a hit reaction and damage.",
}

var path := DEFAULT_PATH
var values: Dictionary = OPTIONS.duplicate()
var appearance: = "System"

func load_preferences() -> void :
	var config: = ConfigFile.new()
	if _load_config(config) != OK: return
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
	_load_config(config)
	config.set_value("display", "appearance", appearance)
	for option: String in OPTIONS:
		config.set_value("accessibility", option, values[option])
	return config.save(path)

# ConfigFile reports malformed syntax through the global error printer even
# though it also returns an Error. Keep suppression scoped to this parse.
func _load_config(config: ConfigFile) -> Error:
	if not FileAccess.file_exists(path): return ERR_FILE_NOT_FOUND
	var input := FileAccess.open(path, FileAccess.READ)
	if not input: return FileAccess.get_open_error()
	var contents := input.get_as_text()
	input.close()
	if contents.strip_edges().is_empty(): return ERR_INVALID_DATA
	var printing := Engine.print_error_messages
	Engine.print_error_messages = false
	var result := config.parse(contents)
	Engine.print_error_messages = printing
	if result != OK:
		config.clear()
	return result
