extends SceneTree
const QA=preload("res://tests/lifecycle_test_profile.gd")
const SHELL:=Rect2(-4.89,1.055,2.78,2.54)
var groups:={}
var fitted_vertices:=0
var unclassified:=[]

func _initialize() -> void:call_deferred("run")

func record(group:String,label:String,r:Rect2) -> void:
	var dx:=maxf(0.,maxf(r.position.x-SHELL.end.x,SHELL.position.x-r.end.x))
	var dy:=maxf(0.,maxf(r.position.y-SHELL.end.y,SHELL.position.y-r.end.y))
	var d:=Vector2(dx,dy).length()
	if not groups.has(group):groups[group]={"n":0,"min_m":INF,"nearest":"","bounds":""}
	var item:Dictionary=groups[group]
	item.n+=1
	if d<item.min_m:
		item.min_m=d
		item.nearest=label
		item.bounds=str(r)

func flat(v:Vector3) -> Vector2:return Vector2(v.x,v.z)
func rect(box:AABB) -> Rect2:return Rect2(flat(box.position),flat(box.size))

func material_params(m:ShaderMaterial) -> Dictionary:
	var out:={}
	for k in ["foot_piece","end_supports","support_center","source_width","source_run","receiving_machine","curved","left_handed","source_radius","socket_width","width_step"]:
		out[k]=m.get_shader_parameter(k)
	return out

# Mirrors only the shader's horizontal projection. Projection of every
# rendered triangle is bounded by the projected vertices' AABB.
func fitted_xz(p:Vector3,data:Color,s:Dictionary) -> Vector2:
	var run:=maxf(.01,data.b*4.)
	var flags:=roundi(data.a*255.)
	var steps:=flags%128
	var unit:float=.265 if s.receiving_machine else s.width_step
	var origin_width:float=.44 if s.receiving_machine else s.socket_width
	var from:=origin_width+floorf(steps/8.)*unit
	var to:=origin_width+(steps%8)*unit
	var pt:=flat(p)
	if s.foot_piece and s.curved:
		var center:Vector2=s.support_center
		pt=center+(pt-center)*1.25
	elif s.foot_piece and s.end_supports:
		var c:=Vector2(signf(pt.x)*s.source_width*.36,s.source_run*(.145 if pt.y<s.source_run*.5 else .855))
		pt=c+(pt-c)*Vector2(1.20,1.38)
	var r:=Vector2.ZERO
	if s.curved:
		var radial:=Vector2(s.source_radius-pt.x,pt.y)
		var angle:=radial.angle()
		var width:=lerpf(from,to,clampf(angle/1.5707963,0.,1.))/float(s.source_width)
		var offset:float=(radial.length()-s.source_radius)*width
		r=Vector2(run,0.)+Vector2(-cos(angle),sin(angle))*(run+offset)
	else:
		var width:=lerpf(from,to,clampf(pt.y/float(s.source_run),0.,1.))/float(s.source_width)
		r=Vector2(pt.x*width,pt.y*run/float(s.source_run))
	if s.left_handed:r.x=-r.x
	return r

func fitted_batch(fitted, family:String) -> void:
	var mesh:Mesh=fitted.meshes[family]
	var transforms:Array=fitted.transforms[family]
	var values:Array=fitted.values[family]
	for surface in mesh.get_surface_count():
		var m:=mesh.surface_get_material(surface) as ShaderMaterial
		if not m or m.shader.resource_path!="res://assets/conveyors/fitted_transport.gdshader":
			unclassified.append(family+":"+str(surface))
			continue
		var s:=material_params(m)
		var vertices:PackedVector3Array=mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for i in transforms.size():
			var data:Color=values[i]
			if s.foot_piece and data.a>=.5:continue
			if vertices.is_empty():continue
			var pose:Transform3D=fitted.global_transform*transforms[i]
			if not is_zero_approx(pose.basis.y.x) or not is_zero_approx(pose.basis.y.z):
				unclassified.append("tilted fitted-up "+family)
				continue
			var lo:=Vector2(INF,INF)
			var hi:=-lo
			for v in vertices:
				var local:=fitted_xz(v,data,s)
				var p:=flat(pose*Vector3(local.x,0.,local.y))
				lo=lo.min(p)
				hi=hi.max(p)
			fitted_vertices+=vertices.size()
			record("fitted_supports" if s.foot_piece else "fitted_decks",family+"/"+str(i)+"/"+str(surface),Rect2(lo,hi-lo))

func ordinary_mesh(n:MeshInstance3D) -> void:
	if str(n.name) not in ["AmberSideguards","RollerCradles"]:
		record("standalone_fittings",str(n.name),rect(n.global_transform*n.mesh.get_aabb()))
		return
	# A single generated rail mesh covers all lanes; a global AABB is
	# uninformative. Bound each triangle instead.
	var faces:=n.mesh.get_faces()
	for tri in int(faces.size()/3.):
		var i:=tri*3
		var a:=flat(n.global_transform * faces[i])
		var b:=flat(n.global_transform * faces[i+1])
		var c:=flat(n.global_transform * faces[i+2])
		var lo:=a.min(b).min(c)
		var hi:=a.max(b).max(c)
		record("generated_rail",str(n.name)+"/"+str(tri),Rect2(lo,hi-lo))

func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	var f=current_scene
	var net=f.settlement_loop.conveyors.network
	var disk:String=q._dir.path_join(f.FieldSave.PRIMARY)
	var sha:=FileAccess.get_sha256(disk)
	# Headless RenderingServer does not read back MultiMesh instance
	# transforms/custom values. Use the authored placements passed to it.
	var art=net.art
	for family:String in art.fitted.transforms:
		if not art.fitted.transforms[family].is_empty():fitted_batch(art.fitted,family)
	for family:String in art.instances:
		var transforms:Array=art.instances[family]
		var local_box:AABB=art.kit[family].get_aabb()
		for i in transforms.size():
			var pose:Transform3D=art.global_transform*transforms[i]
			record("static_fittings",family+"/"+str(i),rect(pose*local_box))
	for n:MeshInstance3D in net.art.find_children("*","MeshInstance3D",true,false):
		if n.mesh:ordinary_mesh(n)
	var ok:bool=not f.persist_blocked and net.routes.size()==8 and sha==FileAccess.get_sha256(disk) and unclassified.is_empty() and groups.size()==5
	print("T11_HARDWARE ",JSON.stringify({"valid":ok,"groups":groups,"unclassified":unclassified,"vertex_projections":fitted_vertices,"save_sha":sha}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(0 if ok else 1)
