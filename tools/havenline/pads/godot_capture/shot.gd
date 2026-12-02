extends SceneTree
# Pad-piece game-camera capture (cheap harness, not the live Level 1 scene).
# Camera: AUTHORED_CAMERA_OFFSET (7,11,11), ortho 13 (cover, 83.1 px/m at 2520x1080) and ortho 6.5 (2x close-up).
# Lighting: capture_gallery outdoor env (bg #4a6281, ambient #cbe3fb @ 0.69, key #fff4e5 at -54/-28, fill #b2cfff at -26/143).
# Ground: field_snow.gdshader with reveal=0 (plain snow, no court reveal). Full field_opening.tscn is not used.
var OUT=OS.get_environment("W_OUT"); var NAMES=OS.get_environment("W_PIECES").split(",")
var f=0; var cur=null; var fig=null; var idx=0; var phase=0; var cam
func _init():
	get_root().size=Vector2i(2520,1080)
	cam=Camera3D.new(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=13.0; get_root().add_child(cam); cam.current=true
	var key=DirectionalLight3D.new(); key.rotation_degrees=Vector3(-54,-28,0); key.light_color=Color("#fff4e5"); key.light_energy=1.0; key.shadow_enabled=true; get_root().add_child(key)
	var fill=DirectionalLight3D.new(); fill.rotation_degrees=Vector3(-26,143,0); fill.light_color=Color("#b2cfff"); fill.light_energy=0.55; fill.shadow_enabled=false; get_root().add_child(fill)
	var we=WorldEnvironment.new(); var e=Environment.new()
	e.background_mode=Environment.BG_COLOR; e.background_color=Color("#4a6281")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("#cbe3fb"); e.ambient_light_energy=0.69
	we.environment=e; get_root().add_child(we)
	var g=MeshInstance3D.new(); var pm=PlaneMesh.new(); pm.size=Vector2(80,80); g.mesh=pm
	var sm=ShaderMaterial.new(); sm.shader=load("res://field_snow.gdshader"); sm.set_shader_parameter("reveal", 0.0)
	g.material_override=sm; get_root().add_child(g)
func place():
	if cur: cur.queue_free()
	if fig: fig.queue_free()
	cur=load("res://%s.glb"%NAMES[idx]).instantiate(); get_root().add_child(cur)
	var aabb=AABB(); var first=true
	for n in cur.find_children("*","MeshInstance3D",true,false):
		var a=(n as MeshInstance3D).get_aabb(); a=n.global_transform*a
		aabb=a if first else aabb.merge(a); first=false
	var c=aabb.get_center()
	fig=MeshInstance3D.new(); var cm=CapsuleMesh.new(); cm.radius=0.31; cm.height=1.90; fig.mesh=cm; var fm=StandardMaterial3D.new(); fm.albedo_color=Color(0.9,0.45,0.15); fig.material_override=fm
	fig.position=Vector3(c.x+aabb.size.x/2.0+0.9, 0.95, c.z); get_root().add_child(fig)
	var t=Vector3(c.x+0.4, 0.6, c.z); cam.look_at_from_position(t+Vector3(7,11,11), t)
func _process(_d) -> bool:
	f+=1
	if f==3 or (f>3 and (f-3)%24==0):
		if phase==0: place(); cam.size=13.0
	if f%24==14:
		var tag="cover13" if phase==0 else "close2x"
		get_root().get_texture().get_image().save_png("%s/godot_%s_%s.png"%[OUT,NAMES[idx],tag])
		if phase==0:
			phase=1; cam.size=6.5
		else:
			phase=0; idx+=1
			if idx>=NAMES.size(): quit()
	return false
