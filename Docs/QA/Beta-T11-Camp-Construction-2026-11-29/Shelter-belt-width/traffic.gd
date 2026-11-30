extends SceneTree
const QA=preload("res://tests/lifecycle_test_profile.gd")
const SHELL:=Rect2(-4.89,1.055,2.78,2.54)
const STEP:=.01

func _initialize() -> void:call_deferred("run")

func distance(p:Vector2, r:Rect2) -> float:
	return p.distance_to(p.clamp(r.position,r.end))

func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	var f=current_scene
	var net=f.settlement_loop.conveyors.network
	var disk:String=q._dir.path_join(f.FieldSave.PRIMARY)
	var pre:=FileAccess.get_sha256(disk)
	var by_lane:Dictionary={}
	var samples:=0
	for lane:String in net.routes:
		var path:PackedVector3Array=net.routes[lane]
		var raw:=INF
		var gauge:=INF
		var conservative:=INF
		var worst_pos:=Vector2.ZERO
		var closest_width:=0.
		for i in range(1,path.size()):
			var count:=maxi(1,ceili(path[i-1].distance_to(path[i])/STEP))
			for j in range(count+1):
				var p:=path[i-1].lerp(path[i],float(j)/count)
				var point:=Vector2(p.x,p.z)
				var gap:=distance(point,SHELL)
				var width:float=net.gauge.fitted_width(p)
				raw=minf(raw,gap)
				if gap-width*.5<gauge:
					gauge=gap-width*.5
					worst_pos=point
					closest_width=width
				conservative=minf(conservative,gap-.592)
				samples+=1
		by_lane[lane]={"centerline_m":raw,"sampled_nominal_m":gauge,"max_D01_half_width_margin_m":conservative-.005,"nearest_sample":str(worst_pos),"fitted_width_at_nearest_sample_m":closest_width}
	var receiver_gap:=INF
	if net.receiver:
		var r:Rect2=net.receiver.shell
		var x:=maxf(0.,maxf(r.position.x-SHELL.end.x,SHELL.position.x-r.end.x))
		var z:=maxf(0.,maxf(r.position.y-SHELL.end.y,SHELL.position.y-r.end.y))
		receiver_gap=Vector2(x,z).length()
	var ok:bool=not f.persist_blocked and by_lane.size()==8 and pre==FileAccess.get_sha256(disk)
	print("T11_GAUGE ",JSON.stringify({"valid":ok,"sample_count":samples,"lanes":by_lane,"receiver_shell":str(net.receiver.shell) if net.receiver else null,"receiver_design_aabb_gap_m":receiver_gap if net.receiver else null,"save_sha":pre}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(0 if ok else 1)
