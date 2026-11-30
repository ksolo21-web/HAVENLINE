extends SceneTree
# hero-only copy of Warden shot_template (same camera/light/env)
var f=0; var cur=null
var OUT=OS.get_environment("W_OUT"); var TAG=OS.get_environment("W_TAG")
func _init():
	get_root().size=Vector2i(3840,2160)
	var cam=Camera3D.new(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=6.5; get_root().add_child(cam); cam.look_at_from_position(Vector3(7,11,11),Vector3(0,0.95,0)); cam.current=true
	var l=DirectionalLight3D.new(); get_root().add_child(l); l.look_at_from_position(Vector3(3,6,4),Vector3.ZERO)
	var we=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(0.55,0.6,0.66); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color(0.6,0.6,0.6); we.environment=e; get_root().add_child(we)
func _process(d) -> bool:
	f+=1
	if f==3:
		cur=load("res://hero.glb").instantiate(); get_root().add_child(cur)
	if f==20:
		get_root().get_texture().get_image().save_png("%s/hero_%s.png"%[OUT,TAG]); quit()
	return false
