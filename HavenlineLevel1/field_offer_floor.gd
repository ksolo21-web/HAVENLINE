extends Node3D

const Progress = preload("res://field_progression.gd")
const StationPad = preload("res://field_station_pad.gd")
const ClassB := preload("res://field_class_b_plots.gd")
const PlotCost := preload("res://plot_cost_label.gd")
const INSET_WIDTH := 2.03 / 0.86
## The storehouse wall covers the west side of the axe deck. Keep the title
## in the clear eastern portion so "Equip extra axes" is not cut to "ip extra axes".
const AXE_TITLE_WIDTH := 1.35
const View := preload("res://field_scene_base.gd")
const Catalog := preload("res://field_camp_catalog.gd")
var readout: Node3D
var title: Label3D
var icon: Sprite3D
var price: Node3D
var dual_price: Label3D
var shown_id := ""
var floor_art
var ink: ShaderMaterial
var corners: ShaderMaterial
var platform: MeshInstance3D
var emblem: Marker3D
var payment_focus := false
var worker_payment_focus := false

func install(environment, id: String, at: Vector3) -> void:
	install_custom(environment,id,at,Progress.offer_title(id),Progress.Levels.campaign_offers()[id].keys())
	_install_glyph(id)

func install_custom(environment, id:String, at:Vector3, caption:String, kinds:Array) -> void:
	floor_art = environment
	name = "Offer_" + id
	position = at + Vector3.UP * .009
	scale = Vector3(.86,1,.86)
	for part in environment.buy_anchor.get_children():
		if part is MeshInstance3D and part.name in [&"Gray",&"Brackets"]:
			var mesh := part.duplicate() as MeshInstance3D
			add_child(mesh)
			if part.name == &"Gray":
				ink = mesh.material_override.duplicate()
				mesh.material_override = ink
				ink.set_shader_parameter("paid",0.)
			else:
				corners = mesh.material_override.duplicate()
				mesh.material_override = corners
				corners.set_shader_parameter("pigment",StationPad.bracket_color(false))
	_set_platform(id)
	readout = Node3D.new()
	readout.name = "Readout"
	add_child(readout)
	set_deck_yaw(rotation.y)
	title = environment.flat_label(readout, Vector3(0, StationPad.FACE_Y + .008, -.80), .0061)
	title.name = "Title"
	_set_title(caption, id)
	title.modulate = Color.WHITE
	_set_price_row(kinds)
	_install_dual_price(id)
	hide()

func set_deck_yaw(yaw: float) -> void:
	rotation.y = yaw
	# Keep the prices and title aligned with the camera when the same
	# physical deck is turned to fit a narrower payment space.
	readout.rotation.y = atan2(View.AUTHORED_CAMERA_OFFSET.x, View.AUTHORED_CAMERA_OFFSET.z) - yaw

func _set_platform(id: String) -> void:
	var role := "build"
	if id == Progress.AXES or id in Progress.ADDITIONAL_AXES or id in ["storage_stone","storage_meat"]:
		role = "upgrade"
	elif id in Progress.LINES:
		role = "input" if id == Progress.SUPPLY_LINE else "output"
	elif id in Progress.STORAGE:
		role = "stock"
	elif id.begins_with("repair_"):
		role = "payment"
	if platform != null:
		remove_child(platform)
		platform.queue_free()
	platform = StationPad.create(role)
	add_child(platform)
	StationPad.ground_color(ink,role)
	if is_instance_valid(emblem):
		remove_child(emblem)
		emblem.queue_free()
	emblem = StationPad.glyph_socket(self,role)
	emblem.visible = not is_instance_valid(icon)

func _install_glyph(id: String) -> void:
	shown_id = id
	if id != Progress.AXES and id not in Progress.ADDITIONAL_AXES and not Progress.MACHINES.values().has(id): return
	icon = Sprite3D.new()
	icon.texture = preload("res://assets/field_camp/orbit_upgrade.svg")
	if Progress.MACHINES.values().has(id):
		var glyphs := {"camp_cooker":preload("res://assets/paid_workshops/cooker_processor_mark.png"), "saw_bench":preload("res://assets/paid_workshops/saw_station_mark.png"), "quarry_drill":preload("res://assets/paid_workshops/quarry_drill_station_mark.png")}
		icon.texture = glyphs[id]
	icon.axis = Vector3.AXIS_Y
	icon.pixel_size = .0038 if id == Progress.AXES or id in Progress.ADDITIONAL_AXES else .0044
	if Progress.MACHINES.values().has(id): icon.pixel_size = .009
	icon.position = Vector3(0,StationPad.FACE_Y+.012,-.19)
	icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(icon)
	emblem.hide()

func change_project(id: String, ledger) -> void:
	if id == shown_id: return
	shown_id = id
	_set_title(Progress.offer_title(id), id)
	_set_platform(id)
	readout.remove_child(price)
	price.queue_free()
	_set_price_row(ledger.costs[id].keys())
	_install_dual_price(id)

static func axe_title_shift() -> float:
	return (INSET_WIDTH - AXE_TITLE_WIDTH) * 0.5

func _set_title(caption: String, id := "") -> void:
	title.text = caption.trim_suffix(" (level-up pad)")
	var axe_title := id == Progress.AXES or id in Progress.ADDITIONAL_AXES
	title.position.x = axe_title_shift() if axe_title else 0.0
	title.pixel_size = .0061
	var limit := AXE_TITLE_WIDTH if axe_title else INSET_WIDTH
	title.pixel_size *= minf(1.0, limit / maxf(.001, PlotCost.text_width(title)))

func _set_price_row(kinds: Array) -> void:
	price = floor_art.cost_row(readout, kinds, .63)
	price.name = "Prices"
	price.position.y += StationPad.FACE_Y
	price.set_meta(&"content_width", INSET_WIDTH)
	PlotCost.reflow(price)

func _install_dual_price(id: String) -> void:
	if is_instance_valid(dual_price):
		dual_price.hide()
		return
	if ClassB.by_receipt(id).is_empty(): return
	dual_price = floor_art.flat_label(readout, Vector3(0, StationPad.FACE_Y + .008, -.12), .0045)
	dual_price.name = "DualPrice"
	dual_price.text = Catalog.LOCKED_COPY
	dual_price.pixel_size *= minf(1.0, INSET_WIDTH / maxf(.001, PlotCost.text_width(dual_price)))
	dual_price.hide()

func set_due(ledger, id: String, active: bool) -> void:
	visible = active
	if is_instance_valid(dual_price): dual_price.visible = active and ledger.gem_plot_open(id)
	if not active: return
	var due: Dictionary = ledger.remaining(id)
	floor_art.show_costs(price,due)
	set_fill(ledger.payment_fraction(id))

func set_fill(fraction: float) -> void:
	ink.set_shader_parameter("paid",fraction)

func set_payment_focus(focused: bool, worker := false) -> void:
	if worker:
		if worker_payment_focus == focused: return
		worker_payment_focus = focused
	else:
		if payment_focus == focused: return
		payment_focus = focused
	corners.set_shader_parameter("pigment",StationPad.bracket_color(payment_focus or worker_payment_focus))

func set_depot(ledger, id: String, owns_bays: bool) -> void:
	# The completed house supplies the loading mat in its own authored model.
	for part in get_children(): part.visible = not owns_bays
	if not owns_bays and not id.is_empty():
		change_project(id,ledger)
		set_due(ledger,id,true)
