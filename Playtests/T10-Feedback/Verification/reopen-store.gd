extends SceneTree
var world
func _initialize():call_deferred("run")
func run():
	world=load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	for i in 5:await physics_frame
	for id in ["center_hearth","expansion_1"]:
		for raw in world.inventory.remaining(id):
			var count:int=world.inventory.remaining(id)[raw]
			for i in count:world.inventory.collect("save-edge-%s-%s-%d"%[id,raw,i],raw)
			world.inventory.payment(id,raw,false,count)
		world._finish_purchase(id)
	var depot=world.depot
	var mark:Node3D=depot.apron
	var mesh:MeshInstance3D=mark.get_node("Brackets")
	var bound:AABB=mesh.global_transform*mesh.get_aabb()
	var position:=bound.get_center()
	position.x+=bound.size.x*.5+.91
	position.y=0.
	world.actor.global_position=position
	world.inventory.collect("store-partial","wood")
	world.inventory.payment("storage_wood","wood",false)
	world.inventory.collect("unspent-store-wood","wood")
	world.carry.sync(true)
	world._persist_world()
	var saved:bool=not world.persist_blocked
	var distance:float=world.Reach.plot_distance(mark,position)
	world.set_physics_process(false)
	world.sound.stop_playback()
	world.queue_free()
	await process_frame
	world=load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	var guard:String=world.depot.visit
	var before:int=world.inventory.paid.storage_wood.wood
	var start:Vector3=world.actor.global_position
	for i in 105:await physics_frame
	var after:int=world.inventory.paid.storage_wood.wood
	var first_guard:String=world.depot.visit
	var kept:int=world.inventory.carried.wood
	world.actor.global_position=Vector3(2.0,0.,2.5)
	for i in 18:await physics_frame
	world.actor.global_position=position
	for i in 100:await physics_frame
	var returned:int=world.inventory.paid.storage_wood.wood
	print("STORE_RESUME ",JSON.stringify({"saved":saved,"bought":world.inventory.complete("expansion_1"),"point":str(start),"expected":str(position),"edge_m":distance,"initial_guard":guard,"before":before,"after":after,"left_on_resume":kept,"last_guard_before_departure":first_guard,"paid_after_fresh_visit":returned,"left_after_fresh_visit":world.inventory.carried.wood,"error":world.persist_error}))
	world.sound.stop_playback()
	for i in 12:
		OS.delay_msec(20)
		await process_frame
	world.queue_free()
	await process_frame
	quit(0 if saved and before==1 and after==before and guard=="done" and kept==1 and returned==before+1 else 1)
