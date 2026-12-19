extends RefCounted
## Use only the named creature's Field Guide binding. A missing rig leaves
## the written encounter playable. Never load paths from a save or an order.
const Guide = preload("res://field_guide/field_guide_panel.gd")
var entries := {}

func _init() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Guide.FILE))
	for row: Dictionary in source.entries:
		if row.category != "Creatures" or not row.get("model") or not ResourceLoader.exists(row.model): continue
		entries[row.key] = row
		entries[row.name.to_lower()] = row

func show(panel, parent: Control, key: String, action: String, size: float) -> void:
	var entry: Dictionary = entries.get(key.to_lower(),{})
	if entry.is_empty(): return
	Guide.new()._preview(panel,parent,entry.model)
	var box := parent.get_child(-1) as SubViewportContainer
	box.custom_minimum_size = Vector2.ONE * panel.touch * size
	if panel.dock.world.access.values.reduced_motion: return
	var view := box.get_child(0) as SubViewport
	var players := view.find_children("*","AnimationPlayer",true,false)
	if players.is_empty(): return
	var player := players[0] as AnimationPlayer
	var moves := ["Idle"]
	if action == "strike": moves = ["Attack","Bite","Grab"]
	if action == "hit": moves = ["Hit","Hurt"]
	for clip in moves:
		if not player.has_animation(clip): continue
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		player.play(clip)
		if clip != "Idle" and player.has_animation("Idle"):
			player.queue("Idle")
		return
