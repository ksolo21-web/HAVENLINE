extends SceneTree

var reports := {}
var field: Node3D
const CASES := {
	"compact-portrait":Vector2i(360,640),
	"tall-phone":Vector2i(540,1080),
	"fold-cover":Vector2i(540,1260),
	"fold-open":Vector2i(984,1092),
	"tablet":Vector2i(1024,768),
	"native-4k":Vector2i(3840,2160),
}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	for i in 8: await physics_frame
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	field.encounters.remaining = 600.
	field.actor.global_position = field.fuel_salvage.SITE + Vector3.RIGHT * 1.42
	field.actor.rotation.y = -PI/2.
	field.camera.global_position = field.actor.position + field.camera_follow_offset
	for kind: String in field.inventory.KINDS:
		for i in 6:
			assert(field.inventory.collect("view-%s-%d" % [kind,i],kind))
	field._inventory_changed()
	field.access.values.large_ui = true
	field.access.values.captions = true
	field.access.values.reduced_motion = true
	field._apply_hud_scale()
	field.opening_hud.set_reduced_motion(true)
	for i in 34: await physics_frame
	var accessible_event: bool = field.events.any(func(row): return row.event == "pry_fuel") and not field.fuel_salvage.impact.visible and field.opening_hud.event_caption.text == "Fuel salvaged"
	field.set_physics_process(false)
	for name: String in CASES:
		root.size = CASES[name]
		await process_frame
		await process_frame
		field.opening_hud.reflow()
		await process_frame
		RenderingServer.force_draw(false, 1. / 60.)
		var plate := root.get_texture().get_image()
		plate.save_jpg(OS.get_environment("T08_RECORD").path_join(name+".jpg"), .88)
		var hud = field.opening_hud
		var cell: Control= hud.cells.fuel
		var view := root.get_visible_rect().grow(.1)
		var cell_rect := cell.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,cell.size)
		var label: String = cell.accessibility_name
		var row := {"raster":str(plate.get_size()),"requested":str(CASES[name]),"size_exact":plate.get_size()==CASES[name],"fuel_visible":cell.is_visible_in_tree(),"fuel_rect_clear":view.encloses(cell_rect),"fuel_name":label,"zoom":field.get_zoom_ratio(),"render_scale": root.scaling_3d_scale, "quality":field.graphics.preset_name()}
		row["accepted_caption_with_reduced_motion"] = accessible_event
		var dock = hud.camp_dock
		var point: Vector2 = dock.pack_button.get_global_rect().get_center()
		var tap := InputEventScreenTouch.new()
		tap.index=5
		tap.position=point
		tap.pressed=true
		root.push_input(tap, true)
		tap = tap.duplicate()
		tap.pressed=false
		root.push_input(tap,true)
		await process_frame
		row["pack_touch_shows_exact_fuel_count"] = dock.tab=="Pack" and dock.subtitle.text.contains(hud.numbers.fuel.text+" fuel")
		row["caption_avoids_pack"] = not hud.event_caption.get_global_rect().intersects(dock.sheet.get_global_rect())
		if name == "fold-cover" and dock.tab=="Pack":
			RenderingServer.force_draw(false,1. / 60.)
			root.get_texture().get_image().save_jpg(OS.get_environment("T08_RECORD").path_join("fold-cover-pack.jpg"), .90)
		dock.dismiss()
		reports[name]=row
		if name=="native-4k":
			field.set_zoom_ratio(2.)
			for i in 10: await process_frame
			RenderingServer.force_draw(false,1. / 60.)
			var pinch := root.get_texture().get_image()
			pinch.save_jpg(OS.get_environment("T08_RECORD").path_join("native-4k-pinch.jpg"), .88)
			row["pinch_size_exact"]=pinch.get_size()==CASES[name]
			row["pinch_zoom"]=field.get_zoom_ratio()
	print("T08_SCALE ",JSON.stringify(reports))
	var failed := reports.values().any(func(row): return not row.size_exact or not row.fuel_visible or not row.fuel_rect_clear or not row.fuel_name.begins_with("Fuel ") or not row.pack_touch_shows_exact_fuel_count or not row.accepted_caption_with_reduced_motion or not row.caption_avoids_pack)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(failed))
