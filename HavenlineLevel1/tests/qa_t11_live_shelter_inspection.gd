extends "res://tests/qa_t11_shelter_placement.gd"
const Inspection=preload("res://tests/t11_shelter_inspection_camera.gd")
var inspection
var results := {}
var capture_directory := ""
var captured: Array[String] = []

func photograph_actual(file_name:String) -> void:
	if capture_directory.is_empty(): return
	var folder:=DirAccess.open(capture_directory)
	await process_frame
	RenderingServer.force_draw()
	var pixels:=root.get_texture().get_image()
	var safe:=folder!=null and not folder.is_link(file_name) and not folder.file_exists(file_name)
	var ok:=safe and pixels!=null and not pixels.is_empty() and pixels.save_png(capture_directory.path_join(file_name))==OK
	verify("saved screenshot "+file_name,ok)
	if ok: captured.append(file_name)


func inspection_instance():
	return Inspection.new()

func key_down(physical:Key, down:bool) -> void:
	var e := InputEventKey.new()
	e.keycode = physical
	e.physical_keycode = physical
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func take_step(key:Key, stick:Vector2) -> void:
	if key!=KEY_NONE: key_down(key,true)
	else: steer(stick)

func release_step(key:Key) -> void:
	if key!=KEY_NONE: key_down(key,false)
	else: steer(Vector2.ZERO)

func field_position() -> Vector2:
	return Vector2(field.actor.global_position.x,field.actor.global_position.z)

func inspect_projection(asset:MeshInstance3D) -> Dictionary:
	var cam:Camera3D=field.camera
	var canvas:=root.get_visible_rect()
	var hud=field.opening_hud
	var view:Rect2=hud._safe_rect().intersection(canvas).grow(-minf(canvas.size.x,canvas.size.y)*.027)
	# Measure the applied camera, not a Transform that the probe temporarily installs.
	var box:=mesh_screen(asset)
	var feet:Vector3=field.actor.global_position
	var scale:=canvas.size/CampCamera.view_span(cam.size,canvas.size)
	var foot:=cam.unproject_position(feet)
	var head:=float(field.layout.actor_height)*cam.global_basis.y.y
	var player:=Rect2(foot+Vector2(-.51,-head-.105)*scale,Vector2(1.02,head+.205)*scale)
	var actual_panels:=CampCamera._panel_rects(hud,canvas,CampCamera.view_span(cam.size,canvas.size))
	var origin_here:=canvas.position+canvas.size*.5
	var covers:bool=actual_panels.any(func(p:Rect2): return Rect2(origin_here+p.position*scale,p.size*scale).intersects(box) or Rect2(origin_here+p.position*scale,p.size*scale).intersects(player))
	return {"view":str(view),"shelter":str(box),"player":str(player),"inside":view.encloses(box) and view.encloses(player),"hud_overlap":covers,"ratio":field.get_zoom_ratio(),"camera_position":str(cam.global_position)}

func walk_phase(key:Key, heading:Vector2, enter:bool, target:Vector2) -> bool:
	take_step(key,heading)
	for frame in 100:
		await physics_frame
		if enter and inspection.active:
			# Stay on the physical approach as the regular gait brakes. The game
			# can redirect around a camp obstruction; stop at the line, not an
			# unrealistically exact point in the continued direction of motion.
			var right:=Vector2(camera.global_basis.x.x,camera.global_basis.x.z)
			if absf((field_position()-target).dot(right))<.21: break
		if not enter and not inspection.active and field_position().distance_to(target)>Inspection.EXIT_RANGE:
			break
	release_step(key)
	for frame in 10: await physics_frame
	return inspection.active==enter

func extra_projection_trials(mesh:MeshInstance3D) -> void:
	if "--t11-capture-live-inspection" in OS.get_cmdline_user_args():
		var profile:=Profile.new()
		if DisplayServer.get_name()=="headless" or not profile.configure(OS.get_cmdline_user_args()):
			verify("requested screenshots require real renderer and marked disposable sandbox",false)
			return
		capture_directory=profile._dir
	var build_info:Vector3=mesh.global_transform.origin
	var anchor:=field_position()
	var hud=field.opening_hud
	camera=field.camera
	var ordinary=field.field_camera
	var right:=Vector2(camera.global_basis.x.x,camera.global_basis.x.z)
	var fixture:=anchor+right*1.60
	var delta:=anchor-fixture
	verify("isolated start and approach are playable field positions",field.field_env.is_inside_camp(Vector3(fixture.x,0,fixture.y)) and field.field_env.travel_clear(Vector3(fixture.x,0,fixture.y),Vector3(anchor.x,0,anchor.y)))
	var before:=construction_ledger()
	for raster:Vector2i in [Vector2i(1080,2520),Vector2i(2184,1968)]:
		for large:bool in [false,true]:
			var tag:="%s/%s"%[raster,"Large UI" if large else "standard"]
			root.size=raster
			field.access.values.large_ui=large
			field._apply_hud_scale()
			field.set_zoom_ratio(2.)
			field.actor.global_position=Vector3(fixture.x,0,fixture.y)
			for i in 18: await physics_frame
			inspection=inspection_instance()
			inspection.attach(field,mesh,anchor)
			field.field_camera=inspection
			origin=root.get_visible_rect().get_center()
			verify(tag+" first setup has ordinary camera and Compact is dormant",not inspection.active and not hud.objective_inspection)
			var keyboard:Key=KEY_A if large else KEY_NONE
			var enter:=await walk_phase(keyboard,Vector2.LEFT,true,anchor)
			verify(tag+" ordinary movement approaches and enters inspection",enter and hud.objective_inspection and hud.objective_compact and inspection.starts==1)
			var live:=inspect_projection(mesh)
			var shot_tag:="inner-"+("large" if large else "standard")
			if raster.x==2184 and not capture_directory.is_empty():
				await photograph_actual(shot_tag+"-compact-2x.png")
				field.set_zoom_ratio(1.)
				for i in 8:await physics_frame
				await photograph_actual(shot_tag+"-compact-1x.png")
				field.set_zoom_ratio(2.)
				for i in 8:await physics_frame
			verify(tag+" applied 2x camera fits shelter and player outside real HUD",inspection.framed and live.inside and not live.hud_overlap and is_equal_approx(live.ratio,2.))
			verify(tag+" fixed model and camera basis build exact projection once",inspection.projection_builds==1 and mesh.global_transform.origin==build_info)
			await tap(hud.objective_toggle.get_global_rect().get_center())
			var expanded:=inspect_projection(mesh)
			if raster.x==2184: await photograph_actual(shot_tag+"-expanded-2x.png")
			verify(tag+" objective ticket is reachable and expanded",not hud.objective_compact)
			if raster.x==2184:
				verify(tag+" expanded inner does not mislabel ordinary fallback as framed",not inspection.framed and field.camera.global_position.is_equal_approx(inspection.normal_position))
			await tap(hud.objective_toggle.get_global_rect().get_center())
			verify(tag+" collapse restores fit",hud.objective_compact and inspection.framed)
			var left:=await walk_phase(KEY_D if large else KEY_NONE,Vector2.RIGHT,false,anchor)
			verify(tag+" movement exit restores ordinary HUD and camera at unchanged zoom",left and inspection.exits==1 and not hud.objective_inspection and not hud.objective_toggle.visible and field.camera.global_position.is_equal_approx(inspection.normal_position) and is_equal_approx(field.get_zoom_ratio(),2.))
			if raster.x==2184: await photograph_actual(shot_tag+"-ordinary-after-exit-2x.png")
			var revisit:=await walk_phase(keyboard,Vector2.LEFT,true,anchor)
			verify(tag+" back-to-back approach reenters through normal movement",revisit and inspection.starts==2 and inspection.framed)
			var p:Vector2=hud.objective_toggle.get_global_rect().get_center()
			touch(7,p,true)
			if large: field.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			else: root.size=raster+Vector2i(0,18)
			for i in 4: await physics_frame
			touch(7,p,false)
			verify(tag+" OS-style interruption closes inspection, prevents reopen, clears captured touch",not inspection.active and not hud.objective_inspection and field.camera.global_position.is_equal_approx(inspection.normal_position) and hud.objective_pointers.is_empty() and field.touch_id==-1)
			var separated:=await walk_phase(KEY_D if large else KEY_NONE,Vector2.RIGHT,false,anchor)
			var return_after_interruption:=await walk_phase(keyboard,Vector2.LEFT,true,anchor)
			verify(tag+" departing after interruption permits fresh inspection",separated and return_after_interruption and inspection.starts==3)
			results[tag]={"controls":"keyboard" if large else "touch drag","approach":str(anchor),"fixture":str(fixture),"start_delta":str(delta),"applied":live,"expanded":expanded,"starts":inspection.starts,"exits_before_detach":inspection.exits,"projection_builds":inspection.projection_builds}
			ordinary.previous_feet=inspection.previous_feet
			ordinary.travel=inspection.travel
			inspection.detach()
			field.field_camera=ordinary
	verify("inspection neither funds nor debits an offer",construction_ledger()==before)
	scenes["live_inspection"]=results
	scenes["actual_cached_screenshots"]=captured
