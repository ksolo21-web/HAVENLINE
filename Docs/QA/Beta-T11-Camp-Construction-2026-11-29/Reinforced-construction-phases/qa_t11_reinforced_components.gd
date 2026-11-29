extends "res://tests/qa_t11_reinforced_door_view.gd"
const Cue := preload("res://tests/t11_reinforcement_reveal.gd")
const STAGES_SHA := "0e899988cbbd58f733f036b40c88a54590eb9f0cc4ac67633a3df198e9b1bb1f"
const HOLD_SEC := 1.45
enum Step { PRE, MASONRY, TIMBER, FINISHED }
var visual := Step.PRE
var component_layer: Node3D
var stone_layer: MeshInstance3D
var frame_layer: MeshInstance3D
var issued := false
var finish_count := 0
var elapsed := 0.
var run_once := false

func accept_test(receipt:Dictionary) -> bool:
	var recognized:bool=typeof(receipt.get("revision",null))==TYPE_INT and receipt.get("revision")==1 and receipt.get("asset_sha")==REINFORCED_SHA and receipt.get("target")==Cue.TARGET and receipt.get("accepted_by_test_authority")==true
	if issued or not recognized:return false
	issued=true
	_show(Step.MASONRY)
	return true

func advance_component(dt:float)->void:
	if not issued or visual==Step.FINISHED or not is_finite(dt) or dt<=0.:return
	elapsed=minf(elapsed+dt,HOLD_SEC)
	if elapsed>=HOLD_SEC-.000001:
		elapsed=HOLD_SEC
		_show(Step.FINISHED)
	elif elapsed>=.55 and visual==Step.MASONRY:
		_show(Step.TIMBER)

func _show(at:Step)->void:
	visual=at
	component_layer.visible=at==Step.MASONRY or at==Step.TIMBER
	stone_layer.visible=at==Step.MASONRY or at==Step.TIMBER
	frame_layer.visible=at==Step.TIMBER
	shelter.visible=at==Step.FINISHED
	if at==Step.FINISHED:finish_count+=1
	cue_text.text=({Step.PRE:"Awaiting\nconfirm.",Step.MASONRY:"Setting\nstone",Step.TIMBER:"Raising\nframe",Step.FINISHED:"Shelter\nready"})[at]
	cue.accessibility_name="Reinforced shelter: " + ({Step.PRE:"awaiting confirmation.",Step.MASONRY:"setting foundation stone.",Step.TIMBER:"assembly at timber frame.",Step.FINISHED:"construction complete."})[at]
	cue.accessibility_live=1

func exact_material_ids()->PackedInt64Array:
	var out:=PackedInt64Array()
	for mesh:MeshInstance3D in parts:
		for slot:int in mesh.mesh.get_surface_count():
			var active:Material=mesh.get_active_material(slot)
			var override:Material=mesh.get_surface_override_material(slot)
			out.append(active.get_instance_id() if active else 0)
			out.append(override.get_instance_id() if override else 0)
	return out

func read_frame(zoom:float,_save:bool)->void:
	await super(zoom,false)
	if run_once or zoom!=1. or selected_kind!="candidate":return
	run_once=true
	var stage_path:=""
	var wanted := false
	for a:String in OS.get_cmdline_user_args():
		if a.begins_with("--t11-stage-asset="):stage_path=a.trim_prefix("--t11-stage-asset=")
		if a=="--t11-stage-timber-capture":wanted=true
	var snapshot:Dictionary=field.inventory.snapshot()
	var gap:=doorway_actor_screen_probe()
	verify("uses exact lateral stand with closed exterior clearance",selected_stand.is_equal_approx(LOCKED_STAND) and gap.projected_surfaces_disjoint and float(gap.screen_separation_logical_px)>5.)
	var imported:=imported_scene(stage_path,STAGES_SHA)
	verify("exact third-party-free authored two-phase GLB loaded",imported!=null)
	if imported==null:return
	component_layer=imported
	field.add_child(component_layer)
	component_layer.global_transform=(shelter.get_child(0) as Node3D).global_transform
	for item:Node in component_layer.find_children("*","MeshInstance3D",true,false):
		if "01" in item.name:stone_layer=item as MeshInstance3D
		if "02" in item.name:frame_layer=item as MeshInstance3D
	verify("whole stage primitives are separate exact GLB nodes",stone_layer!=null and frame_layer!=null and stone_layer.mesh.get_surface_count()==4)
	if stone_layer==null or frame_layer==null:return
	var root_tx:=component_layer.global_transform
	var exact_tx:Transform3D=shelter.global_transform
	# Native quality registers newly attached mesh materials with its own
	# deferred, immutable filter-only copy. Let that normal setup finish
	# before pinning all active material and override resource identities.
	await process_frame
	await process_frame
	var camera_tx:Transform3D=field.camera.global_transform
	var mats:=exact_material_ids()
	_show(Step.PRE)
	verify("no fixture asset visible before exact debit witness",not component_layer.visible and not shelter.visible and not accept_test({}))
	var receipt:={"revision":1,"asset_sha":REINFORCED_SHA,"target":Cue.TARGET,"accepted_by_test_authority":true}
	verify("accepted fixture starts complete anchored masonry and no split mesh",accept_test(receipt) and not accept_test(receipt) and visual==Step.MASONRY and stone_layer.is_visible_in_tree() and not frame_layer.is_visible_in_tree() and not shelter.visible)
	var stable_anchor := true
	var stable_camera := true
	for i:int in 87:
		advance_component(1./60.)
		stable_anchor=stable_anchor and component_layer.global_transform.is_equal_approx(root_tx) and shelter.global_transform.is_equal_approx(exact_tx) 
		stable_camera=stable_camera and field.camera.global_transform.is_equal_approx(camera_tx)
		if i==42:
			var kind:bool=visual==Step.TIMBER and stone_layer.is_visible_in_tree() and frame_layer.is_visible_in_tree() and not shelter.visible and cue_text.text=="Raising\nframe"
			verify("authored bare timber phase uses complete trusses with no final roof/snow or shader cuts",kind)
			var native_box:Rect2=cue.get_global_rect()
			verify("caption remains legible with native panel reserve",native_box.encloses(cue_title.get_global_rect()) and native_box.encloses(cue_text.get_global_rect()) and not cue_title.get_global_rect().intersects(cue_text.get_global_rect()))
			if wanted:await timber_output()
		await process_frame
	print("T11_COMPONENT_FINAL "+JSON.stringify({"stage":visual,"final_count":finish_count,"stable_anchor":stable_anchor,"stable_camera":stable_camera,"final_visible":shelter.visible,"component_visible":component_layer.visible,"materials_restored":exact_material_ids()==mats,"elapsed":elapsed}))
	verify("exact original reinforced final GLB materials return once at same location",visual==Step.FINISHED and finish_count==1 and shelter.visible and not component_layer.visible and stable_anchor and stable_camera and exact_material_ids()==mats and is_equal_approx(elapsed,HOLD_SEC))
	verify("no native save or inventory mutation and no replay",not accept_test(receipt) and field.inventory.snapshot()==snapshot and FileAccess.get_sha256(stage_profile.path_join(FIELD_SAVE.PRIMARY))==FIXTURE_SHA)
	field.remove_child(component_layer)
	component_layer.free()
	print("T11_AUTHORED_COMPONENTS "+JSON.stringify({"model_sha":STAGES_SHA,"complete_sha":REINFORCED_SHA,"door_gap_logical_px":gap.screen_separation_logical_px,"intervals":[0.,.55,HOLD_SEC],"selected_stand":str(selected_stand),"real_time_capture":false,"scope":"Independent, stationary, QA-only assembly keyframe; no motion, pay, price, physical ingress, device, or art approval."}))

func timber_output()->void:
	await process_frame
	await process_frame
	root.scaling_3d_scale=1./3.
	RenderingServer.force_draw()
	var im:=root.get_texture().get_image()
	var p:=stage_profile.path_join("T11-reinforced-authored-timber-middle.jpg")
	var good:=im!=null and not im.is_empty() and im.get_size()==Vector2i(1092,984) and not FileAccess.file_exists(p) and im.save_jpg(p,.91)==OK
	verify("actual software one-shot timber JPEG encodes",good)
