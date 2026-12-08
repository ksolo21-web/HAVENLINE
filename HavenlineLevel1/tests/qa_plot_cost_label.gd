extends SceneTree
## Buy-plot cost label: icon and amount stay separated for 1–4 digit prices.
const Env = preload("res://field_environment.gd")
const OfferFloor := preload("res://field_offer_floor.gd")
const PlotCost = preload("res://plot_cost_label.gd")
const AMOUNTS := [5, 50, 200, 1000, 9999]

var checks := {}
var host := Node3D.new()
var env: Node


func _initialize() -> void:
	run.call_deferred()


func check(key: String, passed: bool) -> void:
	checks[key] = passed
	if not passed:
		push_error(key)


func xz_rect(node: GeometryInstance3D, relative := Transform3D.IDENTITY) -> Rect2:
	var aabb := node.get_aabb()
	var xf := relative * node.global_transform
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for i in 8:
		var corner := Vector3(
			aabb.position.x if (i & 1) == 0 else aabb.end.x,
			aabb.position.y if (i & 2) == 0 else aabb.end.y,
			aabb.position.z if (i & 4) == 0 else aabb.end.z
		)
		var world: Vector3 = xf * corner
		min_x = minf(min_x, world.x)
		max_x = maxf(max_x, world.x)
		min_z = minf(min_z, world.z)
		max_z = maxf(max_z, world.z)
	return Rect2(min_x, min_z, max_x - min_x, max_z - min_z)


func run() -> void:
	root.add_child(host)
	env = Env.new()
	host.add_child(env)
	var views := [
		{"name": "landscape", "size": Vector2i(1280, 720), "canvas": 1.0, "pixel": 1.0},
		{"name": "portrait", "size": Vector2i(360, 840), "canvas": 1.15, "pixel": 1.5},
	]
	for view in views:
		root.size = view.size
		root.content_scale_size = Vector2i(720, 720)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_factor = float(view.canvas)
		for amount in AMOUNTS:
			await _assert_pair(String(view.name), int(amount), float(view.pixel))
	await _assert_hearth_bill()
	await _assert_two_resources()
	env.install_payment(env.buy_anchor, false)
	await _assert_camp_pad()
	print("PLOT_COST_LABEL ", JSON.stringify(checks))
	var failed := 0
	for passed in checks.values():
		if not passed:
			failed += 1
	# These members are created in the field script and are not children yet.
	env.buy_anchor.free()
	env.upgrade_anchor.free()
	env.hearth_fire.free()
	_drop(host)
	quit(0 if failed == 0 else 1)


func _drop(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _assert_pair(view: String, amount: int, pixel_scale: float) -> void:
	var row: Node3D = env.cost_row(host, ["wood"], 0.49)
	var icon := row.get_node("wood_icon") as Sprite3D
	var number := row.get_node("wood") as Label3D
	icon.pixel_size *= pixel_scale
	number.pixel_size *= pixel_scale
	number.text = str(amount)
	PlotCost.reflow(row)
	for i in 2:
		await process_frame
	var icon_rect := xz_rect(icon)
	var number_rect := xz_rect(number)
	var gap := number_rect.position.x - icon_rect.end.x
	var label := "%s x%s amount %d" % [view, snappedf(pixel_scale, 0.01), amount]
	var measured := PlotCost.text_width(number)
	check(label + " icon and amount do not overlap", not icon_rect.intersects(number_rect))
	check(label + " keeps the fixed gap", gap + 0.001 >= PlotCost.GAP)
	check(label + " amount width follows the font", absf(measured - number_rect.size.x) <= 0.002)
	check(
		label + " group is centered on the pad",
		absf((icon_rect.position.x + number_rect.end.x) * 0.5) <= 0.001
	)
	_drop(row)


func _assert_hearth_bill() -> void:
	var row: Node3D = env.cost_row(host, ["wood"], 0.49)
	env.show_costs(row, {"wood": 20})
	for i in 2:
		await process_frame
	var number := row.get_node("wood") as Label3D
	var icon := row.get_node("wood_icon") as Sprite3D
	var gap := xz_rect(number).position.x - xz_rect(icon).end.x
	check("hearth bill displays 200 wood", number.text == "200")
	check("hearth bill keeps the fixed gap", gap + 0.001 >= PlotCost.GAP)
	_drop(row)


func _assert_two_resources() -> void:
	var row: Node3D = env.cost_row(host, ["wood", "stone"], 0.49)
	var wood := row.get_node("wood") as Label3D
	var stone := row.get_node("stone") as Label3D
	wood.text = "9999"
	stone.text = "5"
	PlotCost.reflow(row)
	for i in 2:
		await process_frame
	var wood_icon := xz_rect(row.get_node("wood_icon") as Sprite3D)
	var wood_num := xz_rect(wood)
	var stone_icon := xz_rect(row.get_node("stone_icon") as Sprite3D)
	var stone_num := xz_rect(stone)
	var left := minf(wood_icon.position.x, stone_icon.position.x)
	var right := maxf(wood_num.end.x, stone_num.end.x)
	check("two prices do not overlap each other", wood_num.end.x + PlotCost.PAIR_GAP - 0.001 <= stone_icon.position.x)
	check("two prices stay centered as one group", absf((left + right) * 0.5) <= 0.001)
	_drop(row)

func _assert_camp_pad() -> void:
	var kinds := ["wood", "stone", "meat", "planks", "blocks"]
	for count in [3, 4, 5]:
		var mark := OfferFloor.new()
		host.add_child(mark)
		var kinds_here := kinds.slice(0, count)
		mark.install_custom(env, "L9_project_1", Vector3.ZERO, "Camp works order 1 (level-up pad)", kinds_here)
		var bill := {}
		for kind in kinds_here: bill[kind] = 999
		env.show_costs(mark.price, bill)
		for i in 2: await process_frame
		var parts: Array[Node] = mark.price.get_children()
		parts.append(mark.title)
		if mark.dual_price:
			parts.append(mark.dual_price)
			check("%d resources retain the dual price copy" % count, mark.dual_price.text == "resources, or Gems")
		else:
			check("%d resources have a Gem label" % count, false)
		for i in parts.size():
			var inverse := mark.readout.global_transform.affine_inverse()
			var rect := xz_rect(parts[i], inverse)
			check("%d resources: %s lies inside the visual inset" % [count, parts[i].name],
				absf(rect.get_center().x) + rect.size.x * .5 <= OfferFloor.INSET_WIDTH * .5 + .02 and rect.end.y < 1.19)
			for j in range(i + 1, parts.size()):
				check("%d resources: %s and %s are separated" % [count, parts[i].name, parts[j].name],
					not rect.intersects(xz_rect(parts[j], inverse)))
		_drop(mark)
