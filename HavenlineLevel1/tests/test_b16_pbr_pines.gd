extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const PINES := [
	preload("res://assets/reference_forest/pine_1.glb"),
	preload("res://assets/reference_forest/pine_2.glb"),
	preload("res://assets/reference_forest/pine_3.glb"),
	preload("res://assets/reference_forest/bank_pine_1.glb"),
	preload("res://assets/reference_forest/bank_pine_2.glb"),
	preload("res://assets/reference_forest/bank_pine_3.glb"),
	preload("res://assets/reference_forest/forester_work_pine.glb"),
]
const GROVE_VARIANTS := 6
const CROWN_SURFACE := 1
const LIP_SURFACE := 2

var failures: Array[String] = []


func _initialize() -> void:
	Session.prepare_headless_fields(self)
	var guard := preload("res://opening_save.gd").new()
	if guard.configure(OS.get_cmdline_user_args()) or not Session.isolated(self, "res://tests/test_b16_pbr_pines.gd"):
		run.call_deferred()


const FROST := &"havenline_frost_blue_needles"

## The frost-blue foliage pass swaps only the shared pine albedo atlas for its
## recoloured copy (same size, marked on the material). Everything else about
## the authored PBR paint must stay untouched.
func paint_values(material: BaseMaterial3D) -> Array:
	return [
		material.albedo_color, material.normal_texture,
		material.roughness_texture, material.metallic_texture, material.ao_texture,
		material.emission_texture, material.emission_enabled,
	]

func albedo_matches(paint: BaseMaterial3D, expected: BaseMaterial3D) -> bool:
	if paint.albedo_texture == expected.albedo_texture:
		return true
	# Frost-blue pass: the recoloured copy of the same atlas, same dimensions.
	return paint.has_meta(FROST) and paint.albedo_texture is ImageTexture \
			and expected.albedo_texture != null \
			and paint.albedo_texture.get_size() == expected.albedo_texture.get_size()


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_paint(material: Material, expected: Array, context: String) -> void:
	var paint := material as BaseMaterial3D
	expect(paint != null, context + " must retain its original PBR material type")
	if paint == null:
		return
	expect(paint == expected[0], context + " replaced its imported material")
	expect(paint_values(paint) == expected[1] and albedo_matches(paint, expected[0]),
		context + " changed its albedo, textures or emission")
	expect(not paint.has_meta(&"snow_pine_tinted"), context + " gained legacy snow-tint metadata")


func run() -> void:
	var field = preload("res://field_opening.tscn").instantiate()
	var specimens: Array[Node3D] = []
	var meshes: Array[MeshInstance3D] = []
	var original: Array[Dictionary] = []
	for scene: PackedScene in PINES:
		var specimen := scene.instantiate() as Node3D
		specimens.append(specimen)
		var parts: Array[MeshInstance3D] = []
		field.meshes(specimen, parts)
		var surfaces: Dictionary = {}
		original.append(surfaces)
		if parts.size() != 1 or parts[0].mesh.get_surface_count() != 3:
			failures.append(scene.resource_path + " must have a mesh with trunk, crown and lip surfaces")
			continue
		var part := parts[0]
		meshes.append(part)
		for surface in [CROWN_SURFACE, LIP_SURFACE]:
			var paint := part.get_active_material(surface) as BaseMaterial3D
			if paint == null:
				failures.append(scene.resource_path + " missing an imported canopy material")
				continue
			expect(paint.albedo_texture != null and paint.normal_texture != null,
				scene.resource_path + " missing imported albedo or normal textures")
			surfaces[surface] = [paint, paint_values(paint)]
	if not failures.is_empty():
		for specimen in specimens:
			specimen.free()
		field.free()
		finish()
		return

	root.add_child(field)
	for frame in 6:
		await physics_frame
	var environment = field.field_env
	var grove_root := field.get_node_or_null("PeripheralSnowForest") as Node3D
	var seen := {}
	if grove_root != null:
		for node in grove_root.get_children():
			var grove := node as MultiMeshInstance3D
			if grove == null:
				continue
			var variant: int = grove.get_meta(&"tree_variant")
			var batch_mesh := grove.multimesh.mesh
			seen[variant] = true
			var context: String = "install_woods " + PINES[variant].resource_path
			for surface in [CROWN_SURFACE, LIP_SURFACE]:
				check_paint(batch_mesh.surface_get_material(surface), original[variant][surface], context)
			expect(environment.resource_sightline.warm_bank_crown(field, batch_mesh).is_empty(),
				context + " must skip the legacy emission warmup")
	expect(seen.size() == GROVE_VARIANTS, "install_woods must render all six grove variants")

	for index in PINES.size():
		for surface in [CROWN_SURFACE, LIP_SURFACE]:
			var frosted := meshes[index].get_active_material(surface) as BaseMaterial3D
			var source_paint: BaseMaterial3D = original[index][surface][0]
			expect(frosted.has_meta(FROST) and frosted.albedo_texture is ImageTexture
					and frosted.albedo_texture.get_size() == source_paint.albedo_texture.get_size(),
				PINES[index].resource_path + " canopy must carry the frost-blue recoloured albedo")
		environment.tint_canopy(specimens[index])
		for surface in [CROWN_SURFACE, LIP_SURFACE]:
			check_paint(meshes[index].get_active_material(surface), original[index][surface],
				"tint_canopy " + PINES[index].resource_path)
		# The live grass/snow renderer can install this pathless graphics
		# copy before the deferred grove pass tints nearby harvest trees.
		field.graphics.configure_mesh(meshes[index])
		var filtered := {}
		for surface in [CROWN_SURFACE, LIP_SURFACE]:
			var paint := meshes[index].get_active_material(surface) as BaseMaterial3D
			expect(paint.resource_path.is_empty(), "Graphics copy must exercise the pathless material case")
			filtered[surface] = [paint, paint_values(paint)]
		environment.tint_canopy(specimens[index])
		for surface in [CROWN_SURFACE, LIP_SURFACE]:
			check_paint(meshes[index].get_active_material(surface), filtered[surface],
				"tint_canopy after graphics setup " + PINES[index].resource_path)
		specimens[index].free()

	var warm_jobs: Array[Array] = environment.resource_sightline.warm_opaque_cutaways(field)
	var live_pine_meshes: Array[Mesh] = []
	for part: MeshInstance3D in field.resource_tree.visual_parts:
		live_pine_meshes.append(part.mesh)
	var warm_live_pine := warm_jobs.any(func(job: Array) -> bool:
		return job[0] is ShaderMaterial and job[1] in live_pine_meshes)
	expect(warm_live_pine, "warm_opaque_cutaways must still prime a live pine cutaway")

	var crown := StandardMaterial3D.new()
	crown.resource_name = "crown"
	crown.resource_path = "res://assets/other/pine_fixture.tres"
	expect(environment.canopy_ink(crown) != crown, "an unrelated pine path must retain legacy canopy ink")
	var tagged := StandardMaterial3D.new()
	tagged.resource_name = "lip"
	tagged.set_meta(&"havenline_pbr_pine", true)
	var tagged_before := paint_values(tagged)
	check_paint(environment.canopy_ink(tagged), [tagged, tagged_before], "PBR metadata")

	field.set_physics_process(false)
	await Session.drain_field_audio(self, field)
	field.queue_free()
	for frame in 4:
		await process_frame
	finish()


func finish() -> void:
	print("B16_PBR_PINES ", JSON.stringify({"failures": failures}))
	quit(0 if failures.is_empty() else 1)
