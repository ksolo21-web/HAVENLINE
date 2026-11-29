extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const TEST := "res://tests/qa_t09_second_pointer.gd"
var game
var dock
var checks := {}
var samples := {}

func _initialize() -> void:
	if not Session.isolated(self,TEST):
		run.call_deferred()

func t(index: int, p: Vector2, pressed: bool, canceled := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index=index
	e.position=root.get_final_transform()*p
	e.pressed=pressed
	e.canceled=canceled
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func drag(index: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index=index
	e.position=root.get_final_transform()*p
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func ordinary() -> bool:
	return game.touch_id == -1 and not game.trial_camera.pinching and game.trial_camera.fingers.is_empty()

func snapshot() -> Dictionary:
	return {"movement":game.touch_id,"pinch":game.trial_camera.pinching,"camera_touch_count":game.trial_camera.fingers.size(),"dock":dock.finger,"tab":dock.tab}

func run() -> void:
	var cover := OS.get_environment("T09_QA_COVER")=="1"
	root.content_scale_size=Vector2i(720,720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	root.size=Vector2i(720,1596) if cover else Vector2i(1092,984)
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	for i in 10: await physics_frame
	dock=game.opening_hud.camp_dock
	var nav:Vector2=dock.pack_button.get_global_rect().get_center()
	var build:Vector2=dock.build.get_global_rect().get_center()
	var safe:Rect2=game.opening_hud._safe_rect()
	var field_a:Vector2=safe.position+safe.size*Vector2(.24,.34)
	var field_b:Vector2=safe.position+safe.size*Vector2(.75,.34)
	var ledger_before:=JSON.stringify(game.inventory.settlement)
	t(12,nav,true)
	checks["first controlled Pack"] = dock.tab=="Pack" and dock.finger==12 and ordinary()
	t(13,build,true)
	samples["second_down"]=snapshot()
	checks["second dock touch never hands off to field"] = ordinary() and dock.finger==12 and dock.tab=="Pack"
	t(12,nav,false)
	drag(13,field_b)
	samples["first_released_second_dragged"]=snapshot()
	checks["second drag after first up never moves or pinches"] = ordinary() and dock.tab=="Pack"
	t(13,field_b,false)
	checks["no transaction or second command"] = JSON.stringify(game.inventory.settlement)==ledger_before and dock.tab=="Pack" and ordinary()
	t(13,build,true)
	checks["released ID can use Build normally"] = dock.finger==13 and dock.tab=="Build"
	t(13,build,false)
	t(12,nav,true)
	t(13,build,true)
	t(13,build,false,true)
	t(12,nav,false)
	t(13,field_a,true)
	checks["canceled second ID can steer again"] = game.touch_id==13 and not game.trial_camera.pinching
	t(13,field_a,false)

	t(12,nav,true)
	t(13,field_a,true)
	checks["independent field finger can steer during dock hold"] = game.touch_id==13 and not game.trial_camera.pinching
	t(13,field_a,false)
	t(12,nav,false)
	t(12,nav,true)
	t(13,build,true)
	root.size_changed.emit()
	checks["fold clears first and second ownership"] = dock.finger==-2 and ordinary()
	t(13,field_a,true)
	checks["folded same ID can start a new field gesture"] = game.touch_id==13
	t(14,field_b,true)
	checks["two genuine field fingers still pinch"] = game.trial_camera.pinching
	t(14,field_b,false)
	t(13,field_a,false)
	# Use the actual dock accessibility action and verify the idle hint follows
	# handedness without restricting a real drag that begins on the other side.
	dock.dismiss()
	for frame in 3: await process_frame
	var stick: Control=game.opening_hud.get_node("MovementThumbstick")
	for right: bool in [false,true]:
		if game.access.values.right_stick != right:
			dock.choose("access:right_stick")
		for frame in 3: await process_frame
		var key: String="right" if right else "left"
		var idle:Vector2=stick.position
		var radius:float=stick.EDGE_MARGIN*stick.scale.x
		checks[key+" accessibility preference places idle joystick on that safe side"]=game.access.values.right_stick==right and stick.visible and stick.resting and ((idle.x>safe.get_center().x)==right) and safe.encloses(Rect2(idle-Vector2.ONE*radius,Vector2.ONE*radius*2.))
		var other:=field_a if right else field_b
		var delta:=Vector2(22.,10.)
		t(20,other,true)
		drag(20,other+delta)
		checks[key+" joystick setting preserves movement from opposite field side"]=game.touch_id==20 and game.touch_origin.is_equal_approx(other) and game.touch_now.is_equal_approx(other+delta)
		t(20,other,false)
		samples[key+"_stick_rest"]=str(idle)
	if game.access.values.right_stick:
		dock.choose("access:right_stick")
	print("T09_SECOND_POINTER "+JSON.stringify({"checks":checks,"samples":samples,"viewport":str(root.size),"safe":str(safe),"cover":cover}))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	await process_frame
	quit(1 if checks.values().has(false) else 0)
