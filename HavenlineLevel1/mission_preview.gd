extends SubViewport
## Menu-only diorama. No actors, collision bodies, ownership checks or gameplay camera changes.
const Effects = preload("res://field_level_complete_effects.gd")
var camera := Camera3D.new()
var scene := Node3D.new()
var hero: Node3D
var dog: Node3D
var owl: Node3D
var chest: Node3D
var key_light: OmniLight3D
var builder
var still := false

func _init() -> void:
	own_world_3d = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED

func _model(path: String, height: float, at: Vector3, yaw := 0.0) -> Node3D:
	var pivot := Node3D.new()
	scene.add_child(pivot)
	var item: Node3D = builder.model(load(path), pivot, height)
	pivot.position = at
	pivot.rotation_degrees.y = yaw
	for player: AnimationPlayer in item.find_children("*","AnimationPlayer",true,false):
		for clip in player.get_animation_list():
			if "idle" in clip.to_lower():
				player.play(clip)
				player.advance(0.4)
				if still: player.pause()
				break
	return pivot

func _glow(at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("ff9945")
	light.light_energy = energy
	light.omni_range = reach
	scene.add_child(light)
	return light

func install(field) -> void:
	builder = field
	still = field.access.values.reduced_motion
	add_child(scene)
	scene.add_child(camera)
	var env := Environment.new()
	camera.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("274668")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8aa6d0")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.021
	env.fog_light_color = Color("436798")
	env.fog_sky_affect = 1
	var sun := DirectionalLight3D.new()
	scene.add_child(sun)
	sun.rotation_degrees = Vector3(-34,40,0)
	sun.shadow_enabled = true
	sun.light_energy = 0.36
	sun.light_color = Color("96b6fc")
	sun.directional_shadow_max_distance = 32
	field.floor_at(scene,Vector3(110,0.30,110),Vector3(0,-0.15,0),Color("cfdef0"))
	for i in 22:
		var at := Vector3((i%11-5)*3.2+floori(i/11.0)*1.7,0,-7-floori(i/11.0)*3-(i%3)*0.6)
		_model("res://assets/reference_forest/pine_%d.glb" % (1+i%3),3.0+(i*7%11)*0.32,at,i*38)
	_model("res://assets/reference_forest/pine_3.glb",3,Vector3(0.9,0,-4))
	_model("res://assets/reference_forest/pine_2.glb",2.2,Vector3(-3.5,0,-0.6))
	_model("res://assets/storage_house/camp_storehouse.glb",3.6,Vector3(4,0,-3),-22)
	_model("res://assets/field_world/eastern_watchtower.glb",4.4,Vector3(-4.7,0,-3.8),24)
	_model("res://assets/field_camp/furnace.glb",1.95,Vector3(-1.4,0,-2),30)
	_glow(Vector3(-0.84,0.62,-0.96),3,3)
	_glow(Vector3(-0.1,1.45,2.75),1.03,3.4)
	_glow(Vector3(4,1.4,-1),1.5,3)
	key_light = _glow(Vector3(0.25,1.3,2.89),0.5,2)
	hero = _model("res://assets/characters/Character1CoatA190.glb",1.93,Vector3(-0.34,0,0.77),-5)

func present(level: int, cache: bool, aspect: float) -> void:
	# Cap the secondary render independently of the native text resolution.
	size = Vector2i(roundi(540*aspect),540)
	if level == 3 and not dog:
		dog = _model(Effects.GUARDIAN,1.13,Vector3(0.73,0,1.5),-50)
	if level == 7 and not owl:
		owl = load(Effects.OWL).instantiate()
		scene.add_child(owl)
		owl.find_child("SkyboundSentinel",true,false).hide()
		owl.find_child("FrostwingPathfinder",true,false).show()
		owl.scale = Vector3.ONE * 1.8
		owl.position = Vector3(0.73,0.45,1.5)
	if (cache or level == 7) and level != 3 and not chest:
		chest = _model(Effects.STRONGBOX,0.64,Vector3(0.83,0,1.48),-15)
		# Use the ceremony's glTF vertex paint without modifying shared resources.
		for mesh: MeshInstance3D in chest.find_children("*","MeshInstance3D",true,false):
			var paint := mesh.get_active_material(0) as BaseMaterial3D
			if paint and paint.resource_name == "Havenline Supply Paint":
				var local := paint.duplicate() as BaseMaterial3D
				local.vertex_color_use_as_albedo = true
				mesh.set_surface_override_material(0,local)
	if dog: dog.visible = level == 3
	if owl: owl.visible = level == 7
	if chest:
		chest.visible = level == 7 or (cache and level != 3)
		chest.scale = Vector3.ONE * (0.45/0.64 if level == 7 else 1.0)
	hero.visible = not cache
	key_light.visible = cache
	if cache:
		camera.position = Vector3(-0.12,0.8,4.24)
		if level == 7:
			camera.look_at(Vector3(0.04,0.85,1.3))
			camera.fov = 42
		elif level == 3:
			camera.look_at(Vector3(0.20,0.62,1.3))
			camera.fov = 32
		else:
			camera.position.y = 1.32
			camera.look_at(Vector3(0.14,0.48,1.3))
			camera.fov = 33
	else:
		camera.position = Vector3(-2.65,1.08,6.65)
		camera.look_at(Vector3(-1.40,0.93,0.4))
		camera.fov = 29
	render_target_update_mode = UPDATE_ONCE if still or (cache and level != 3) else UPDATE_WHEN_VISIBLE
