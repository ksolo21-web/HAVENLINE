extends Node3D
const Progress=preload("res://field_progression.gd")
const FieldArt=preload("res://field_art.gd")
var offer_floors:={}
var campaign_art:={}
var campaign_pieces:={}
var campaign_art_waiting:={}
var camp_layout:=Plot.new()
class Plot:
	func _plot_rect(_mark:Node3D,_center:Vector2)->Rect2:
		return Rect2(-1,-1,2,2)
func _present_paid_project(id: String) -> void:
	var mark: Node3D = offer_floors[id]
	mark.show()
	if campaign_pieces.has(id): return
	var row := Progress.Levels.offer_definition(id)
	var assets: Array = row.get("station_kit", [])
	if assets.is_empty():
		mark.price.hide()
		mark.set_fill(1.0)
		campaign_pieces[id] = mark
		return
	if assets.any(func(asset): return asset != "pad_stock" and not ResourceLoader.exists(String(campaign_art[asset]))):
		# Keep the real payment marker and receipt available while Play supplies
		# the optional finished asset. The final mesh fits inside this pad.
		mark.price.hide()
		mark.set_fill(1.0)
		campaign_pieces[id] = mark
		campaign_art_waiting[id] = true
		return
	var piece := Node3D.new()
	piece.name = row.visible_piece.id
	mark.add_child(piece)
	var top := 0.0
	if "pad_stock" in assets:
		var platform := preload("res://field_station_pad.gd").create("stock")
		piece.add_child(platform)
		var platform_bounds: AABB = platform.transform * platform.get_aabb()
		top = platform_bounds.end.y
	for asset: String in assets:
		if asset == "pad_stock": continue
		var packed := load(String(campaign_art[asset])) as PackedScene
		var model := packed.instantiate() as Node3D
		var boxes: Array[AABB] = []
		FieldArt._bounds(model, Transform3D.IDENTITY, boxes)
		if boxes.is_empty():
			model.free()
			continue
		var bounds: AABB = boxes[0]
		for box: AABB in boxes: bounds = bounds.merge(box)
		var footprint: Rect2 = camp_layout._plot_rect(mark, Vector2.ZERO)
		var fit := minf(1.0, minf(footprint.size.x / maxf(bounds.size.x,0.001), footprint.size.y / maxf(bounds.size.z,0.001)))
		model.scale *= fit
		model.position += Vector3(-bounds.get_center().x*fit, top-bounds.position.y*fit, -bounds.get_center().z*fit)
		top += bounds.size.y * fit
		piece.add_child(model)
	for child: Node3D in mark.get_children():
		if child != piece: child.hide()
	campaign_pieces[id] = piece
