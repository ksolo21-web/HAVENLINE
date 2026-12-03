extends SceneTree
const RACK="L10_project_1"
const CRATES="L10_project_2"
var failures:=0

class Marker extends Node3D:
	var price:=Node3D.new()
	var fill:=0.0
	func _ready() -> void:
		add_child(price)
		var mesh:=MeshInstance3D.new()
		mesh.mesh=BoxMesh.new()
		add_child(mesh)
	func set_fill(value:float) -> void:
		fill=value

func _initialize() -> void:
	call_deferred("run")

func check(label:String, ok:bool) -> void:
	print("RACK_CHECK "+JSON.stringify({"label":label,"passed":ok}))
	if not ok:failures+=1

func accepted_old(piece) -> bool:
	return is_instance_valid(piece) and piece.is_visible_in_tree()

func finished_asset(piece, marker, expected_name:String, expected_scene:String) -> bool:
	if not accepted_old(piece) or piece==marker or piece.name!=expected_name:
		return false
	for model:Node3D in piece.get_children():
		if model.scene_file_path!=expected_scene:continue
		var meshes:Array[Node]=model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D:meshes.append(model)
		if meshes.any(func(m):return m.is_visible_in_tree() and m.mesh!=null and m.mesh.get_surface_count()>0):
			return true
	return false

func run() -> void:
	var here:String=get_script().resource_path.get_base_dir()
	var host=load(here.path_join("exact_presenter.gd")).new()
	root.add_child(host)
	for id in [RACK,CRATES]:
		var marker:=Marker.new()
		host.offer_floors[id]=marker
		host.add_child(marker)
	var station_data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/station_kit/catalog.json"))
	for e in station_data.items:host.campaign_art[e.id]=e.asset
	var canister:String=host.campaign_art.fuel_canister
	var cargo:String=host.campaign_art.cargo_crate
	check("local source checkout has both authored imported scenes",ResourceLoader.exists(canister) and ResourceLoader.exists(cargo))
	host.campaign_art.fuel_canister="res://qa_only_missing_canister.glb"
	host._present_paid_project(RACK)
	var marker=host.offer_floors[RACK]
	var fallback=host.campaign_pieces[RACK]
	check("actual presenter stores visible payment marker while the rack is missing",
		fallback==marker and fallback.fill==1.0 and host.campaign_art_waiting.has(RACK))
	check("old assertion falsely passes despite missing rack",accepted_old(fallback))
	check("stricter assertion rejects the visible marker with its own mesh",not finished_asset(fallback,marker,"fuel_canister_rack",canister))
	host._present_paid_project(CRATES)
	check("authored crates pass the strict scene/mesh check",
		finished_asset(host.campaign_pieces[CRATES],host.offer_floors[CRATES],"truck_apron_crates",cargo))
	# Simulate only the optional scene becoming available and the retry after it
	# mounts, not Play delivery or the APK itself.
	host.campaign_art.fuel_canister=canister
	host.campaign_art_waiting.erase(RACK)
	host.campaign_pieces.erase(RACK)
	host._present_paid_project(RACK)
	var rack=host.campaign_pieces[RACK]
	check("authored canister rack passes after resource becomes available",
		finished_asset(rack,marker,"fuel_canister_rack",canister))
	check("wrong assembly is rejected",not finished_asset(rack,marker,"truck_apron_crates",cargo))
	rack.hide()
	check("hidden imported geometry is rejected",not finished_asset(rack,marker,"fuel_canister_rack",canister))
	print("RACK_RESULT "+JSON.stringify({"failures":failures}))
	host.queue_free()
	await process_frame
	quit(1 if failures else 0)
