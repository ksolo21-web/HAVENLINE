extends SceneTree
# Pad-piece game-camera capture: ortho cam offset (7,11,11) from the target, size 13 (cover, 83.1 px/m at 1080 high) and size 6.5 (2x close-up).
# Light = game world_light rotation (-48,-28,0), shadows on, Compatibility renderer. A 1.90 m / 0.62 m capsule stands beside each piece.
var OUT=OS.get_environment("W_OUT"); var NAMES=OS.get_environment("W_PIECES").split(",")
var f=0; var cur=null; var fig=null; var idx=0; var phase=0; var cam
func _init():
	get_root().size=Vector2i(2520,1080)
	cam=Camera3D.new(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=13.0; get_root().add_child(cam); cam.current=true
	var l=DirectionalLight3D.new(); l.rotation_degrees=Vector3(-48,-28,0); l.shadow_enabled=true; l.light_energy=0.85; get_root().add_child(l)
	var we=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color("#9fb4c4")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color(0.75,0.82,0.9); e.ambient_light_energy=0.5; we.environment=e; get_root().add_child(we)
	var g=MeshInstance3D.new(); var pm=PlaneMesh.new(); pm.size=Vector2(80,80); g.mesh=pm; var m=StandardMaterial3D.new(); m.albedo_color=Color(0.50,0.57,0.63); m.roughness=0.9; g.material_override=m; get_root().add_child(g)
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
	fig.position=Vector3(c.x+aabb.size.x/2+0.9,0.95,c.z); get_root().add_child(fig)
	var t=Vector3(c.x+0.4,0.6,c.z); cam.look_at_from_position(t+Vector3(7,11,11),t)
func _process(d) -> bool:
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
