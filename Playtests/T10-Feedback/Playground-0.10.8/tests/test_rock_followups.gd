extends SceneTree
## Loom issue 4 follow-ups (Forge): reduced motion turns the break dust off at
## the caller while the sections still separate; the truck stone visuals use
## pooled parcels with a cap sized for several rocks; the boot warm-up
## compiles the break materials.
const ResourceRockScript = preload("res://resource_rock.gd")
const MiningResources = preload("res://mining_resources.gd")
const MiningBreak = preload("res://mining_break.gd")
const Truck = preload("res://field_snow_truck.gd")
const Warmup = preload("res://field_art.gd").Warmup
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func _make_rock(kind: String) -> Node3D:
	var rock := ResourceRockScript.new()
	root.add_child(rock)
	var mount := Node3D.new()
	var model := (ResourceRockScript.STONE_BANK.instantiate()) as Node3D
	mount.add_child(model)
	mount.scale = Vector3.ONE * MiningResources.bank_scale(kind)
	var part := mount.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	part.position.y = -part.mesh.get_aabb().position.y
	rock.add_child(mount)
	rock._mesh = part
	rock.attach_bank_body()
	rock.set_meta("resource_kind", kind)
	return rock

func _initialize() -> void:
	await process_frame
	MiningBreak.dust_enabled = false
	var rock := _make_rock("stone")
	rock.strike(ResourceRockScript.ROCK_ID, 1, Vector3.ZERO, Vector3.ZERO, true, 3)
	check(rock.fracture.shards.size() == 4, "reduced motion: sections still separate")
	check(rock.find_children("*", "CPUParticles3D", true, false).is_empty(), "reduced motion: no dust/chip emitters")
	MiningBreak.dust_enabled = true
	var rock2 := _make_rock("stone")
	rock2.strike(ResourceRockScript.ROCK_ID, 1, Vector3.ZERO, Vector3.ZERO, true, 3)
	check(rock2.find_children("*", "CPUParticles3D", true, false).size() == 3, "motion on: dust fires")
	var opening := FileAccess.get_file_as_string("res://field_opening.gd")
	check(opening.count('preload("res://mining_break.gd").dust_enabled = not access.values.reduced_motion') == 2, "field_opening gates the dust from the accessibility setting (boot and on change)")
	check(Truck.MAX_BLADE_LOAD_VISUALS >= 18, "visible truck-stone cap covers 3 rocks of 6 stones (%d)" % Truck.MAX_BLADE_LOAD_VISUALS)
	check(Truck.HARD_BLADE_LOAD_VISUALS > Truck.MAX_BLADE_LOAD_VISUALS, "past the soft cap stones fly without the rest instead of being deleted")
	check(Truck.BLADE_LOAD_FLIGHT_SECONDS >= .4 and Truck.BLADE_LOAD_FLIGHT_SECONDS <= .6, "flight to the bed lengthened for ~5.7 m (%.2f s)" % Truck.BLADE_LOAD_FLIGHT_SECONDS)
	var truck_src := FileAccess.get_file_as_string("res://field_snow_truck.gd")
	var show := truck_src.substr(truck_src.find("func show_blade_load"), 1600)
	check(show.contains("LooseArt.give(parcel)") and not show.contains("queue_free"), "truck-stone parcels go back to the pool, never freed")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var w := Warmup.new()
	root.add_child(w)
	w.install(null)
	var deadline := Time.get_ticks_msec() + 30000
	while not w.finished and Time.get_ticks_msec() < deadline:
		await process_frame
	check(w.warmed_break, "boot warm-up compiled MiningBreak.warm_materials()")
	preload("res://field_art.gd").drain_pool()
	Warmup.resident.clear()
	print("RESULT ", "FAIL " + str(failures) if failures else "ALL PASS")
	quit(1 if failures else 0)
