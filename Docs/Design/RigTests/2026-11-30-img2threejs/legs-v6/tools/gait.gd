extends SceneTree
# Loom gait capture. env: G_FILE (res:// glb) G_V (native stride speed m/s) G_OUT (dir) G_VIEW side|game G_FRAMES G_FPS G_GROUND (y) G_TAG
var f := 0
var inst: Node3D
var ap: AnimationPlayer
var cam: Camera3D
var anim := ""
var dur := 1.0
var V := 0.0
var N := 60
var FPS := 60.0
var VIEW := "side"
var OUT := ""
var TAG := ""
var k := 0
func find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r = find_ap(c)
		if r: return r
	return null
func _init():
	get_root().size = Vector2i(1280, 720)
	V = float(OS.get_environment("G_V")); N = int(OS.get_environment("G_FRAMES")); FPS = float(OS.get_environment("G_FPS"))
	VIEW = OS.get_environment("G_VIEW"); OUT = OS.get_environment("G_OUT"); TAG = OS.get_environment("G_TAG")
	var gy := float(OS.get_environment("G_GROUND"))
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.6, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.6, 0.6); we.environment = e; get_root().add_child(we)
	var l := DirectionalLight3D.new(); get_root().add_child(l); l.look_at_from_position(Vector3(3, 6, 4), Vector3.ZERO)
	var pl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(1.2 if OS.get_environment("G_VIEW") == "side" else 400.0, 400); pl.mesh = pm; pl.position = Vector3(0, gy, 150)
	var sh := Shader.new()
	sh.code = "shader_type spatial; varying vec3 wp; void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; } void fragment(){ vec2 g=floor(wp.xz/0.1); float c=mod(g.x+g.y,2.0); vec2 q=abs(fract(wp.xz/0.5+0.5)-0.5)*0.5; float ln=step(min(q.x,q.y),0.004); ALBEDO=mix(mix(vec3(0.78),vec3(0.62),c),vec3(0.15,0.2,0.5),ln); ROUGHNESS=1.0; }"
	var sm := ShaderMaterial.new(); sm.shader = sh; pl.material_override = sm; get_root().add_child(pl)
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; get_root().add_child(cam); cam.current = true
	cam.size = 2.4 if VIEW == "side" else 6.5
	inst = load(OS.get_environment("G_FILE")).instantiate(); get_root().add_child(inst)
	ap = find_ap(inst); anim = ap.get_animation_list()[0]; dur = ap.get_animation(anim).length
	ap.play(anim); ap.pause()
func _process(_d) -> bool:
	f += 1
	if f < 4: return false
	var t := float(k) / FPS
	var z := V * t
	inst.position = Vector3(0, 0, z)
	ap.seek(fmod(t, dur), true)
	if VIEW == "side":
		cam.look_at_from_position(Vector3(8, 1.75, z), Vector3(0, 0.9, z))
	else:
		cam.look_at_from_position(Vector3(7, 11, 11 + z), Vector3(0, 0.95, z))
	if f >= 6:
		get_root().get_texture().get_image().save_png("%s/%s_%04d.png" % [OUT, TAG, k - 1])
	if f >= 5: k += 1
	if k > N + 1: quit()
	return false
