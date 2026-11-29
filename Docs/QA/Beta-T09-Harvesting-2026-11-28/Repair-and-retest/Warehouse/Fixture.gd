extends "res://tests/qa_storage_stream.gd"

var socket := StreamPeerTCP.new()
var frames := 0
var telemetry := []
var both_in_flight := 0
var first_player := -1
var first_worker := -1
var last_tick := -1
var max_excess_height := 0.0
var min_actors_apart := INF

func route() -> void:
	var port := OS.get_environment("CROWD_PORT").to_int()
	if port:
		socket.connect_to_host("127.0.0.1",port)
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			socket.poll()
			await process_frame
		assert(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat"]: open_site(id)
	field.encounters.remaining=600.
	var book=field.inventory
	var worker=field.survivor
	var player_load={"wood":120,"stone":70,"meat":45}
	var helper_load={"wood":55,"stone":105,"meat":30}
	var apron:Vector3=field.depot.APRON
	var approach_side:float=-1. if OS.get_environment("T09_SIDE")=="right" else 1.
	# Restore the two actors near one approach with a legitimate carried balance each.
	for kind in player_load: supply(kind,player_load[kind])
	supply("wood",book.survivor_cost)
	book.carried.wood-=book.survivor_cost
	book.settlement.survivor_wood=book.survivor_cost
	book.settlement.survivor_paid=true
	book.settlement.rescued=true
	for kind in helper_load:
		supply(kind,helper_load[kind])
		book.carried[kind]-=helper_load[kind]
		book.settlement.worker_load[kind]=helper_load[kind]
	worker.actor.position=apron+Vector3(.7*approach_side,0,1.1)
	field.actor.position=apron+Vector3(-.65*approach_side,0,1.9)
	field.camera.global_position=field.actor.global_position+field.camera_follow_offset
	field.carry.sync()
	worker._sync_pack()
	worker._begin_bin_delivery()
	field._persist_world()
	var initial:Dictionary=book.stored.duplicate()
	var expected:Dictionary=initial.duplicate()
	for kind in player_load: expected[kind]+=player_load[kind]+helper_load[kind]
	var initial_paid:Dictionary=book.paid.duplicate(true)
	var viewport:Vector2=root.get_visible_rect().size
	origin=Vector2(viewport.x*.18,viewport.y*.65)
	for i in 175:
		if last_tick<0 and field.actor.position.distance_to(apron+Vector3(-.32*approach_side,0,.05))>.16:
			move_to([apron.x-.32*approach_side,apron.z+.05],.16)
		else: steer(Vector2.ZERO)
		await physics_frame
		await process_frame
		if not field.carry.flights.is_empty() and first_player<0:first_player=i
		if not worker.delivery_stream.is_empty() and first_worker<0:first_worker=i
		if not field.carry.flights.is_empty() and not worker.delivery_stream.is_empty():
			both_in_flight+=1
			min_actors_apart=minf(min_actors_apart,field.actor.position.distance_to(worker.actor.position))
		for packet in worker.delivery_stream:
			var shelf:Vector3=field.carry._floor_position(packet.kind,int(book.stored[packet.kind]))
			max_excess_height=maxf(max_excess_height,packet.mesh.global_position.y-maxf(packet.from.y,shelf.y))
		if last_tick<0 and worker.phase!="bin_delivery" and worker.delivery_stream.is_empty() and field.carry.flights.is_empty() and field.inventory.carried.values().all(func(n):return n==0):last_tick=i
		if i%4==0:
			telemetry.append({"tick":i,"player":str(field.actor.position),"worker":str(worker.actor.position),"state":worker.phase,"player_meshes":field.carry.flights.size(),"worker_meshes":worker.delivery_stream.size(),"stored":book.stored.duplicate(),"player_load":book.carried.duplicate(),"worker_load":book.settlement.worker_load.duplicate()})
			if port:
				RenderingServer.force_draw(false,1./60.)
				var img:=root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				assert(socket.put_data(img.get_data())==OK)
				frames+=1
		if last_tick>=0 and i>=last_tick+8: break
	steer(Vector2.ZERO)
	verify("Both independently controlled streams overlap",both_in_flight>0)
	verify("Worker transfers stay within the authored arc over the actual pack and visible shelf",max_excess_height<=.301)
	verify("Workers share a doorway without stacking the two actors",min_actors_apart>.8)
	verify("All delivered units are in the right bins or checked out for the next job",last_tick>=0 and player_load.keys().all(func(k):return book.stored[k]+book.settlement.worker_load[k]==expected[k]))
	verify("Finished both deliveries before the worker starts a new assignment",worker.phase=="assist_plot" and not worker.assisted_plot.is_empty() and last_tick>=0 and worker.next_packet==worker.unload_packets.size())
	verify("No accidental plot payment",initial_paid==book.paid)
	if port: socket.disconnect_from_host()
	print("CROWD ",JSON.stringify({"frames":frames,"viewport":str(viewport),"events":[],"checks":checks,"expected":expected,"initial_stored":initial,"seed_player":player_load,"seed_worker":helper_load,"max_excess_height":max_excess_height,"min_actor_separation":min_actors_apart,"both_in_flight_ticks":both_in_flight,"first_player":first_player,"first_worker":first_worker,"settled":last_tick,"trajectory":telemetry}))
