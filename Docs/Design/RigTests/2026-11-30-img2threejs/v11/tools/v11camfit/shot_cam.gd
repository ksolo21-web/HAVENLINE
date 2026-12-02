extends SceneTree
# Warden 4K game-camera shot: ortho 6.5 at (7,11,11) looking at (0,0.95,0), 3840x2160. Saves %OUT%/<name>_<tag>.png
var f=0; var cur=null; var names=["hero","crowd"]; var idx=0
var OUT=OS.get_environment("W_OUT"); var TAG=OS.get_environment("W_TAG")
func _init():
	get_root().size=Vector2i(3840,2160)
	var cam=Camera3D.new(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=float(OS.get_environment("W_ORTHO") if OS.get_environment("W_ORTHO")!="" else "6.5"); get_root().add_child(cam); cam.look_at_from_position(Vector3(7,11,11),Vector3(0,0.95,0)); cam.current=true
	var l=DirectionalLight3D.new(); get_root().add_child(l); l.look_at_from_position(Vector3(3,6,4),Vector3.ZERO)
	var we=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(0.55,0.6,0.66); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color(0.6,0.6,0.6); we.environment=e; get_root().add_child(we)
func _process(d) -> bool:
	f+=1
	if f==3 or f==23:
		if cur: cur.queue_free()
		cur=load("res://%s.glb"%names[idx]).instantiate(); get_root().add_child(cur); _fmt(cur,names[idx])
	if f==20 or f==40:
		get_root().get_texture().get_image().save_png("%s/%s_%s.png"%[OUT,names[idx],TAG]); idx+=1
		if idx==2: quit()
	return false

func _fmt(n,tag):
	if n is MeshInstance3D and n.mesh:
		for i in range(n.mesh.get_surface_count()):
			var mat=n.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				for p in ["albedo_texture","normal_texture","roughness_texture"]:
					var t=mat.get(p)
					if t: print("FMT ",tag," ",p," ",t.get_width(),"x",t.get_height()," format=",t.get_format()," path=",t.resource_path.get_file())
	for c in n.get_children(): _fmt(c,tag)
