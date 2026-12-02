extends SceneTree
## T88 phase 1. Equip applies a cosmetic to the right model, the default look
## stays on the imported material, and gameplay numbers do not move.

const Catalog = preload("res://store/catalog.gd")
const Service = preload("res://store/store_service.gd")
const Paint = preload("res://store/cosmetic_apply.gd")
const Art = preload("res://field_snow_truck_art.gd")
const Store = preload("res://field_store_menu.gd")
const HUD = preload("res://field_hud.gd")
const Inventory = preload("res://field_inventory.gd")
const Gait = preload("res://gait_motor.gd")
const Loco = preload("res://orbit_locomotion.gd")
const Opening = preload("res://field_opening.gd")
const Enemy = preload("res://field_enemy.gd")
const Raid = preload("res://field_raid_director.gd")
const Wave = preload("res://field_raid_wave.gd")
const TruckScript = preload("res://field_snow_truck.gd")
const Progress = preload("res://field_progression.gd")
const Crew = preload("res://field_crew.gd")
const Hearth = preload("res://field_hearth_fire.gd")

const EMBER := "cos_c1_coat_ember"
const SPRUCE := "cos_c1_coat_spruce"
const TRUCK := "cos_truck_paint_aurora"
const GARAGE := "cos_garage_paint_aurora"
const FREE := "look_18617"
const TRUCK_PAINT := ["Material_0", "Warm orange enamel", "Orange enamel edge", "Navy cargo bed", "Cargo rib edge", "Recessed navy"]
const GARAGE_PAINT := ["Fitted Meshy garage · etched cobalt panels", "Cobalt enamel.001", "Raised cobalt enamel.001", "Orange enamel recess.001", "Recessed navy.001"]
const UNTOUCHED := ["Impact scorch", "Snow tire", "Snow tire treads", "Amber lamp lens.001", "Material_0.001", "Machined steel edging", "Graphite hardware"]

var checks := {}


class SaveStub:
	extends RefCounted
	var native_profile := false
	var directory := ""


class InventoryStub:
	extends RefCounted
	var settlement := {"level": 2}
	var build_order: Array = []


class ClockStub:
	extends RefCounted
	var phase := "quiet"


class RaidsStub:
	extends RefCounted
	var clock
	func _init() -> void:
		clock = ClockStub.new()


class EncountersStub:
	extends RefCounted
	var raids
	func _init() -> void:
		raids = RaidsStub.new()


class TruckStub:
	extends Node
	var art: Node3D
	var garage: Node3D


class WorldStub:
	extends Node
	var field_save = SaveStub.new()
	var inventory = InventoryStub.new()
	var encounters = EncountersStub.new()
	var opening_hud: Control
	var hero_model: Node3D
	var snow_truck: Node
	var player_wardrobe = null


func _initialize() -> void:
	run.call_deferred()


func check(key: String, passed: bool) -> void:
	checks[key] = passed
	if not passed:
		push_error(key)


func run() -> void:
	var stats_before := _gameplay()
	test_catalog_mask()
	test_slots()
	test_models(stats_before)
	check("equipped cosmetics change no speed, warmth, hp, costs, or raid numbers", _gameplay() == stats_before)
	await test_launcher_guard()
	print("COSMETICS_T88 ", JSON.stringify(checks))
	quit(1 if checks.values().has(false) else 0)


func test_catalog_mask() -> void:
	var catalog := Catalog.new()
	check("catalog loads with the coat mask hook", catalog.load_file())
	var ember: Dictionary = catalog.get_item(EMBER)
	var spruce: Dictionary = catalog.get_item(SPRUCE)
	check("ember coat mask is the art file", ember.coat_mask == Catalog.COAT_MASK_PATH and ember.coat_mask_placeholder == false)
	check("spruce uses the same real mask", spruce.coat_mask == ember.coat_mask and spruce.coat_mask_placeholder == false)
	check("coat colors live in the catalog", ember.shell == "#e44818" and ember.accent == "#ffc04a" and not ember.has("value_scale") and spruce.shell == "#0f6e38" and spruce.accent == "#e7c56a" and is_equal_approx(float(spruce.value_scale), 0.326) and is_equal_approx(float(spruce.value_max), 0.28))
	check("paint rows are not coat masks", not catalog.get_item(TRUCK).has("coat_mask") and not catalog.get_item(GARAGE).has("coat_mask"))
	var raw := FileAccess.get_file_as_string(Catalog.PATH)
	check("the old placeholder mask path is gone", not raw.contains("placeholder_coat_mask"))
	var parsed: Dictionary = JSON.parse_string(raw)
	var stripped: Dictionary = parsed.duplicate(true)
	stripped.items[0] = stripped.items[0].duplicate(true)
	stripped.items[0].erase("coat_mask")
	var closed := Catalog.new()
	check("a coat without a mask path fails closed", not closed.load_data(stripped))
	check("coat mask file matches the art sha256", FileAccess.get_sha256(Catalog.COAT_MASK_PATH) == "ec3dd3db6c4f489d49f2bbe0e363590805e3787bffcef73929af191d0161044b")
	var shader := FileAccess.get_file_as_string("res://store/coat_tint.gdshader")
	var shader_ok := shader.contains("texture(coat_mask, UV)") and shader.contains("step(0.5") and shader.contains("filter_nearest") and shader.contains("shell_color") and shader.contains("accent_color") and shader.contains("value_scale") and shader.contains("hsv.z * scale") and not shader.contains("coat_mask : filter_linear_mipmap") and not shader.contains("texture(coat_mask, UV2)") and not shader.contains("base * coat_tint")
	check("shader samples UV0 with a hard 0.5 mask and no mipmaps", shader_ok)
	var import_text := FileAccess.get_file_as_string("res://data/store/coat_mask.png.import")
	check("mask import is lossless, linear, and has no mipmaps", import_text.contains("compress/mode=0") and import_text.contains("compress/channel_pack=1") and import_text.contains("mipmaps/generate=false") and import_text.contains("process/hdr_as_srgb=true") and import_text.contains("detect_3d/compress_to=0"))


func test_slots() -> void:
	var path := _prepare("user://anvil-t88-qa/slots")
	var service := Service.new()
	service.boot(path)
	check("save version stays 17", Inventory.SAVE_VERSION == 17)
	check("an unowned truck paint cannot be equipped", not service.select_look(TRUCK) and service.truck_paint().is_empty() and service.equipped() == FREE)
	for id in [EMBER, SPRUCE, TRUCK, GARAGE]:
		check("purchase " + id, service.purchase(id).granted)
	check("three slots equip together", service.select_look(EMBER) and service.select_look(TRUCK) and service.select_look(GARAGE))
	check("coat slot is ember while paints stay equipped", service.equipped() == EMBER and service.truck_paint() == TRUCK and service.garage_paint() == GARAGE)
	check("spruce replaces only the coat", service.select_look(SPRUCE) and service.equipped() == SPRUCE and service.truck_paint() == TRUCK and service.garage_paint() == GARAGE)
	var revived := Service.new()
	revived.boot(path)
	check("slots survive a restart", revived.equipped() == SPRUCE and revived.truck_paint() == TRUCK and revived.garage_paint() == GARAGE)
	check("unequip clears one slot", revived.unequip(TRUCK) and revived.truck_paint().is_empty() and revived.equipped() == SPRUCE and revived.garage_paint() == GARAGE)
	var prefs := ConfigFile.new()
	check("field-store.cfg keeps the garage slot", prefs.load(path) == OK and String(prefs.get_value("equipped", "garage_paint", "")) == GARAGE)
	check("field-store.cfg is not the strict save", not FileAccess.get_file_as_string(path).contains("SAVE_VERSION"))
	revived.refund(SPRUCE)
	check("refund clears the coat slot only", revived.equipped() == FREE and revived.garage_paint() == GARAGE and not revived.owns(SPRUCE))
	_rewrite_legacy_look(path, TRUCK)
	var migrated := Service.new()
	migrated.boot(path)
	check("a legacy single look moves into the truck slot", migrated.truck_paint() == TRUCK and migrated.equipped() == FREE)


func test_models(stats_before: Dictionary) -> void:
	var truck_sha := FileAccess.get_sha256("res://assets/snow_truck/snow_truck.glb")
	var garage_sha := FileAccess.get_sha256("res://assets/snow_truck/snow_garage.glb")
	var hero_sha := FileAccess.get_sha256("res://assets/characters/Character1Fresh.glb")
	var truck_import := FileAccess.get_sha256("res://assets/snow_truck/snow_truck.glb.import")
	var hero_import := FileAccess.get_sha256("res://assets/characters/Character1Fresh.glb.import")
	var truck := Art.truck()
	var garage := Art.garage()
	var hero := (load("res://assets/characters/Character1Fresh.glb") as PackedScene).instantiate() as Node3D
	var mesh := Paint.coat_mesh(hero)
	check("fresh hero mesh is Character1_Meshy", mesh != null and mesh.mesh != null and mesh.mesh.get_surface_count() == 1)
	if mesh == null:
		hero.free()
		truck.free()
		garage.free()
		return
	var scale_before := hero.scale
	var pose_before := mesh.transform
	var truck_before := _records(truck)
	var garage_before := _records(garage)
	var hero_before := _records(hero)
	check("default truck has no material overrides", not _any_override(truck_before))
	check("default garage has no material overrides", not _any_override(garage_before))
	check("default hero has no material override", not _any_override(hero_before))
	var host := WorldStub.new()
	var vehicles := TruckStub.new()
	vehicles.art = truck
	vehicles.garage = garage
	host.snow_truck = vehicles
	host.hero_model = hero
	var menu := Store.new()
	menu.service = Service.new()
	menu.service.boot(_prepare("user://anvil-t88-qa/models"))
	menu.world = host
	menu.apply_equipped_looks()
	check("nothing equipped leaves the truck untouched", _records(truck) == truck_before)
	check("nothing equipped leaves the garage untouched", _records(garage) == garage_before)
	check("nothing equipped leaves the hero untouched", _records(hero) == hero_before)
	check("an unequipped camp does not build the coat mask", Paint.derive_count == 0)
	for id in [EMBER, TRUCK, GARAGE]:
		menu.service.purchase(id)
	menu.select_product(EMBER)
	check("the store shows applying while the first coat builds", menu.showed_applying and menu.status.text == "Selected. Cosmetic only, no gameplay effect." and Paint.derive_count == 1)
	menu.service.select_look(TRUCK)
	menu.service.select_look(GARAGE)
	menu.apply_equipped_looks()
	check("gameplay snapshot is unchanged while cosmetics are on", _gameplay() == stats_before)
	var truck_tint := Color(String(menu.service.catalog.get_item(TRUCK).tint))
	var garage_tint := Color(String(menu.service.catalog.get_item(GARAGE).tint))
	check("aurora truck paint overrides only the named surfaces", _paint_ok(truck, TRUCK_PAINT, truck_tint, truck_before))
	check("aurora garage paint overrides only the named surfaces", _paint_ok(garage, GARAGE_PAINT, garage_tint, garage_before))
	var coat := mesh.get_surface_override_material(0) as ShaderMaterial
	var mask: Texture2D = coat.get_shader_parameter("coat_mask") if coat != null else null
	var mask_image := mask.get_image() if mask != null else null
	check("ember coat is a shader override on the fresh mesh", coat != null and String(coat.shader.resource_path).ends_with("coat_tint.gdshader"))
	var ember_item: Dictionary = menu.service.catalog.get_item(EMBER)
	check("coat mask is the derived runtime mask", mask != null and mask_image != null and mask_image.get_width() == 2048 and String(mask.resource_path).is_empty())
	check("the art mask file is unchanged", FileAccess.get_sha256(Catalog.COAT_MASK_PATH) == "ec3dd3db6c4f489d49f2bbe0e363590805e3787bffcef73929af191d0161044b")
	check("face, fur, shell, and placket fringe follow the derived mask", _coat_texels(mesh, mask_image, Color(ember_item.shell), Color(ember_item.accent)))
	var spruce_item: Dictionary = menu.service.catalog.get_item(SPRUCE)
	check("spruce scales the shell value and ember does not", _spruce_scales(mesh, ember_item, spruce_item))
	var before_builds := Paint.derive_count
	Paint.prepare_coat_mask(load(Catalog.COAT_MASK_PATH), mesh.mesh.surface_get_material(0).albedo_texture)
	menu.refresh_if_changed()
	check("the derived mask is built once and the camp tick does not build it again", before_builds == 1 and Paint.derive_count == 1)
	check("coat override does not replace the imported material", _same_bases(hero_before, _records(hero)))
	check("hero scale and mesh transform stay put", hero.scale == scale_before and mesh.transform == pose_before)
	var opening := FileAccess.get_file_as_string("res://opening.gd")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
	check("the actor scale path is untouched", opening.contains("height / maxf(0.01, bounds.size.y)") and is_equal_approx(float(layout.actor_height), 1.75))
	menu.service.unequip(TRUCK)
	menu.apply_equipped_looks()
	check("unequip restores the truck and leaves the garage painted", not _any_override(_records(truck)) and _paint_ok(garage, GARAGE_PAINT, garage_tint, garage_before))
	menu.service.select_look(FREE)
	menu.service.unequip(GARAGE)
	menu.apply_equipped_looks()
	check("clearing every slot restores the imported materials", not _any_override(_records(truck)) and not _any_override(_records(garage)) and not _any_override(_records(hero)))
	check("imported base materials are the same objects", _same_bases(truck_before, _records(truck)) and _same_bases(garage_before, _records(garage)) and _same_bases(hero_before, _records(hero)))
	check("model files and import sidecars are unchanged", FileAccess.get_sha256("res://assets/snow_truck/snow_truck.glb") == truck_sha and FileAccess.get_sha256("res://assets/snow_truck/snow_garage.glb") == garage_sha and FileAccess.get_sha256("res://assets/characters/Character1Fresh.glb") == hero_sha and FileAccess.get_sha256("res://assets/snow_truck/snow_truck.glb.import") == truck_import and FileAccess.get_sha256("res://assets/characters/Character1Fresh.glb.import") == hero_import)
	hero.free()
	truck.free()
	garage.free()


func test_launcher_guard() -> void:
	var world := WorldStub.new()
	world.field_save.directory = "user://anvil-t88-qa/guard"
	_prepare(world.field_save.directory)
	root.add_child(world)
	var canvas := CanvasLayer.new()
	world.add_child(canvas)
	var hud := HUD.new()
	world.opening_hud = hud
	canvas.add_child(hud)
	hud.thumbstick.set_process(false)
	hud.camp_dock.set_process(false)
	var quality := Button.new()
	hud.add_child(quality)
	var menu := Store.new()
	hud.add_child(menu)
	menu.install(world)
	hud.position_quality_button(quality, true)
	hud.reflow()
	await process_frame
	check("coats do not call the mask a placeholder", menu.rows[EMBER].root.find_child("CoatMask", true, false) == null and not menu.rows[EMBER].root.find_child("Placeholder", true, false).text.contains("mask"))
	check("truck and garage still show the placeholder label", menu.rows[TRUCK].mark.text == "placeholder" and menu.rows[GARAGE].mark.text == "placeholder" and menu.rows[EMBER].mark.text == "placeholder")
	hud.store_launcher_place_calls = 0
	hud._store_safe = Rect2(-9, -9, -9, -9)
	hud.reflow()
	check("a layout change places the store launcher once", hud.store_launcher_place_calls == 1)
	hud.store_launcher_place_calls = 0
	for _i in 30:
		hud.reflow()
		menu.refresh_if_changed()
	check("stable ticks do not call _place_store_launcher", hud.store_launcher_place_calls == 0)
	menu.queue_free()
	hud.queue_free()
	world.queue_free()
	await process_frame


func _gameplay() -> Dictionary:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
	var clock := Raid.new()
	clock.phase = "attack"
	clock.damage("gate-south", 8)
	var bill: Dictionary = clock.repair_bill("gate-south")
	var hearth := Hearth.new()
	hearth.fired = true
	hearth.restore_warmth()
	var warmth := hearth.recovery_pulse
	hearth.free()
	return {
		"walk_speed": Loco.WALK_SPEED,
		"run_speed": Loco.RUN_SPEED,
		"stride_speed": Loco.FIELD_STRIDE_SPEED,
		"gait_speed": Gait.MAX_SPEED,
		"truck_speed": TruckScript.MAX_SPEED,
		"truck_reverse": TruckScript.REVERSE_SPEED,
		"wolf_speed": Enemy.WALK_SPEED,
		"wolf_chase": Enemy.CHASE_SPEED,
		"player_max_hp": Opening.MAX_HP,
		"camp_heal_hp": Opening.CAMP_HEAL_HP,
		"wolf_hp": Enemy.MAX_HEALTH,
		"boss_hp": Enemy.BOSS_HEALTH,
		"bite": Enemy.BITE_DAMAGE,
		"boss_bite": Enemy.BOSS_BITE_DAMAGE,
		"truck_hp": TruckScript.MAX_HP,
		"blade_damage": Progress.TRUCK_BLADE_DAMAGE,
		"character_hit": Progress.CHARACTER_HIT_DAMAGE,
		"axe_costs": Progress.AXE_LADDER_COSTS.duplicate(true),
		"furnace_cost_wood": int(layout.furnace_cost.wood),
		"warmth_pulse": warmth,
		"raid_warning": Raid.WARNING_SECONDS,
		"raid_first": Raid.FIRST_WARNING_AFTER,
		"raid_attack": Raid.ATTACK_SECONDS,
		"raid_gate_south": int(Raid.MAX_HP["gate-south"]),
		"raid_gate_east": int(Raid.MAX_HP["gate-east"]),
		"raid_wave_limit": Wave.WAVE_LIMIT,
		"raid_gate_hp_after_hit": clock.hp("gate-south"),
		"raid_repair_wood": int(bill.get("wood", -1)),
		"raid_repair_stone": int(bill.get("stone", -1)),
		"survivor_hp": Crew.SURVIVOR_HP,
		"owl_hp": Crew.OWL_HP,
		"save_version": Inventory.SAVE_VERSION,
	}


func _paint_ok(root: Node, names: Array, tint: Color, before: Dictionary) -> bool:
	var now := _records(root)
	if not _same_bases(before, now):
		return false
	var painted := {}
	for key in now:
		var row: Dictionary = now[key]
		var mat_name := String(row.name)
		if names.has(mat_name):
			painted[mat_name] = true
			if not row.override or row.override_color != tint:
				push_error("paint mismatch " + mat_name)
				return false
		elif row.override:
			push_error("unexpected override " + mat_name)
			return false
		if UNTOUCHED.has(mat_name) and row.override:
			return false
	for mat_name in names:
		if not painted.has(mat_name):
			push_error("missing paint " + mat_name + " on " + _joined_names(root))
			return false
	return true


func _records(root: Node) -> Dictionary:
	var out := {}
	for node in _meshes(root):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		for surface in mesh_node.mesh.get_surface_count():
			var base := mesh_node.mesh.surface_get_material(surface)
			var mat_name := String(base.resource_name) if base != null else ""
			var override := mesh_node.get_surface_override_material(surface)
			var base_color := (base as StandardMaterial3D).albedo_color if base is StandardMaterial3D else Color()
			var override_color := Color()
			if override is StandardMaterial3D:
				override_color = (override as StandardMaterial3D).albedo_color
			var key := "%s/%d/%s" % [mesh_node.name, surface, mat_name]
			out[key] = {
				"name": mat_name,
				"override": override != null,
				"base_id": base.get_instance_id() if base != null else 0,
				"base_color": base_color,
				"override_color": override_color,
			}
	return out


func _same_bases(before: Dictionary, after: Dictionary) -> bool:
	if before.size() != after.size():
		return false
	for key in before:
		if not after.has(key):
			return false
		if int(before[key].base_id) != int(after[key].base_id):
			return false
		if before[key].base_color != after[key].base_color:
			return false
	return true


func _any_override(rows: Dictionary) -> bool:
	for key in rows:
		if rows[key].override:
			return true
	return false


func _meshes(root: Node) -> Array:
	var nodes: Array = []
	if root is MeshInstance3D:
		nodes.append(root)
	nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	return nodes


func _joined_names(root: Node) -> String:
	var names: PackedStringArray = []
	for key in _records(root):
		names.append(String(_records(root)[key].name))
	return " ".join(names)


const FACE := Vector2i(200, 1160)
const FUR := Vector2i(1992, 1352)
const SHELL := Vector2i(464, 200)
const FRINGE := Vector2i(520, 23)
const SEAM := Vector2i(596, 60)


func _coat_texels(mesh: MeshInstance3D, mask_image: Image, shell: Color, accent: Color) -> bool:
	if mask_image == null or mask_image.get_width() != 2048 or mask_image.get_height() != 2048:
		push_error("mask image size")
		return false
	var base_mat := mesh.mesh.surface_get_material(0) as StandardMaterial3D
	if base_mat == null or base_mat.albedo_texture == null:
		return false
	var albedo := base_mat.albedo_texture.get_image()
	if albedo == null or albedo.get_width() != 2048:
		push_error("albedo image")
		return false
	var art := (load(Catalog.COAT_MASK_PATH) as Texture2D).get_image()
	var face_ok := _texel_same(albedo, mask_image, FACE, shell, accent, false)
	var fur_ok := _texel_same(albedo, mask_image, FUR, shell, accent, false)
	var shell_ok := _shell_recolored(albedo, mask_image, shell, accent)
	var fringe_ok := art.get_pixel(FRINGE.x, FRINGE.y).r < 0.5 and _texel_same(albedo, mask_image, FRINGE, shell, accent, true)
	var seam_ok := art.get_pixel(SEAM.x, SEAM.y).r < 0.5 and _texel_same(albedo, mask_image, SEAM, shell, accent, true)
	if not face_ok:
		push_error("face texel changed")
	if not fur_ok:
		push_error("fur texel changed")
	if not shell_ok:
		push_error("shell texel did not change hue")
	if not fringe_ok:
		push_error("placket fringe was not recolored")
	if not seam_ok:
		push_error("outer placket seam was not recolored")
	return face_ok and fur_ok and shell_ok and fringe_ok and seam_ok


func _spruce_scales(mesh: MeshInstance3D, ember_item: Dictionary, spruce_item: Dictionary) -> bool:
	var base_mat := mesh.mesh.surface_get_material(0) as StandardMaterial3D
	if base_mat == null or base_mat.albedo_texture == null:
		return false
	var base := base_mat.albedo_texture.get_image().get_pixel(SHELL.x, SHELL.y)
	var spruce_shell := Color(String(spruce_item.shell))
	var spruce_accent := Color(String(spruce_item.accent))
	var full := Paint.shaded_albedo(base, 1.0, spruce_shell, spruce_accent)
	var dark := Paint.shaded_albedo(base, 1.0, spruce_shell, spruce_accent, float(spruce_item.value_scale), 0.0, float(spruce_item.value_max))
	var ember_shell := Color(String(ember_item.shell))
	var ember_accent := Color(String(ember_item.accent))
	var ember := Paint.shaded_albedo(base, 1.0, ember_shell, ember_accent)
	var ember_plain := Paint.shaded_albedo(base, 1.0, ember_shell, ember_accent, 1.0, 0.0, 1.0)
	return dark.get_luminance() < full.get_luminance() * 0.6 and dark.g > dark.r and dark.g > dark.b and ember.is_equal_approx(ember_plain)


func _shell_recolored(albedo: Image, mask_image: Image, shell: Color, accent: Color) -> bool:
	var base := albedo.get_pixel(SHELL.x, SHELL.y)
	var mask_value := mask_image.get_pixel(SHELL.x, SHELL.y).r
	var shaded := Paint.shaded_albedo(base, mask_value, shell, accent)
	return mask_value >= 0.5 and base.b > base.r and shaded.r > shaded.b and shaded != base


func _texel_same(albedo: Image, mask_image: Image, at: Vector2i, shell: Color, accent: Color, should_change: bool) -> bool:
	var base := albedo.get_pixel(at.x, at.y)
	var mask_value := mask_image.get_pixel(at.x, at.y).r
	var shaded := Paint.shaded_albedo(base, mask_value, shell, accent)
	if should_change:
		return mask_value >= 0.5 and shaded != base
	return mask_value < 0.5 and shaded == base


func _mask_has_both(image: Image) -> bool:
	if image == null or image.is_empty():
		return false
	var on := false
	var off := false
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).r > 0.9:
				on = true
			elif image.get_pixel(x, y).r < 0.1:
				off = true
			if on and off:
				return true
	return false


func _rewrite_legacy_look(path: String, product_id: String) -> void:
	var prefs := ConfigFile.new()
	prefs.load(path)
	prefs.set_value("equipped", "look", product_id)
	for key in ["coat", "truck_paint", "garage_paint"]:
		if prefs.has_section_key("equipped", key):
			prefs.erase_section_key("equipped", key)
	prefs.save(path)


func _prepare(dir: String) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("field-store.cfg")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return path
