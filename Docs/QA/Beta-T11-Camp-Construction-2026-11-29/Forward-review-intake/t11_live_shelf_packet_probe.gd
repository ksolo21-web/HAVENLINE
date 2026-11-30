extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
const Save = preload("res://field_save.gd")
var game
var checks := {}
var sample := {}

func _initialize() -> void: call_deferred("run")

func trace(label: String) -> void:
	var carry = game.carry
	var book = game.inventory
	sample[label] = {"stored":book.stored.wood,"carried":book.carried.wood,"available":carry.available_on_shelf("wood"),"incoming":carry._outstanding("wood",carry.STOCK,false),"outgoing":carry._outstanding("wood",carry.STOCK,true),"paid_other_plot":book.paid.storage_stone.wood,"persist_blocked":game.persist_blocked}

func run() -> void:
	var guard := QA.Profile.new()
	if not guard.configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	if change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game=current_scene
	game.set_physics_process(false)
	game.carry.set_physics_process(false)
	await physics_frame
	var book = game.inventory
	var carry = game.carry
	if "--native-shelf-reopen" in OS.get_cmdline_user_args():
		trace("cold")
		checks["cold process retained actual stored route debit once"] = book.build_order==["center_hearth","expansion_1","storage_wood"] and book.paid.storage_stone.wood==1 and carry.available_on_shelf("wood")==0 and book.carried.wood==0 and book.stored.wood==0 and not game.persist_blocked
		checks["cold process has no abandoned flight reservations"] = sample.cold.incoming==0 and sample.cold.outgoing==0
		await finish(guard._dir)
		return
	for id: String in ["center_hearth","expansion_1","storage_wood"]:
		for kind: String in book.remaining(id):
			var count: int = book.remaining(id)[kind]
			for index in count:
				assert(book.collect("qa-shelf-"+id+"-"+kind+"-"+str(index),kind))
			assert(book.payment(id,kind,false,count))
	game._apply_hearth(true,false)
	game._finish_purchase("storage_wood")
	game._persist_world()
	var apron: Vector3 = game.depot.apron.global_position
	game.actor.global_position = apron + Vector3(.48,0,.12)
	game.actor.velocity=Vector3.ZERO
	game.camera.global_position=game.actor.global_position+Vector3(7,11,11)
	assert(book.collect("qa-shelf-fresh-wood","wood"))
	carry.sync(true)
	trace("before")
	checks["staged fixture with empty shelf and one test carry unit"] = book.stored.wood==0 and book.carried.wood==1 and not game.persist_blocked
	checks["native inbound packet launches"] = carry.deposit_storage("wood")
	trace("incoming")
	checks["outstanding warehouse arrival is not yet spendable"] = sample.incoming.incoming==1 and sample.incoming.available==0 and sample.incoming.stored==0
	for i in 90: carry.advance(1./60.)
	trace("landed")
	checks["native landing commits warehouse entitlement once"] = sample.landed.stored==1 and sample.landed.available==1 and sample.landed.carried==0 and not game.persist_blocked
	game.actor.global_position = game.depot.upgrade_mark.global_position
	checks["ordinary reinforced-storehouse debit packet launches from shelf"] = carry.contribute("storage_stone")
	trace("reserved")
	checks["in-flight other plot packet reserves the last wood"] = sample.reserved.outgoing==1 and sample.reserved.stored==1 and sample.reserved.available==0 and sample.reserved.paid_other_plot==0
	carry.cancel_transfers()
	trace("cancelled")
	checks["cancelled native flight returns availability not duplicate stock"] = sample.cancelled.available==1 and sample.cancelled.stored==1 and sample.cancelled.paid_other_plot==0
	checks["native outgoing packet can launch again"] = carry.contribute("storage_stone")
	for i in 90: carry.advance(1./60.)
	trace("debited")
	checks["ordinary plot paid once only after actual shelf flight lands"] = sample.debited.available==0 and sample.debited.stored==0 and sample.debited.paid_other_plot==1 and not game.persist_blocked
	checks["no second ordinary contribution after last stock spent"] = not carry.contribute("storage_stone")
	await finish(guard._dir)

func finish(folder: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(folder.path_join(Save.PRIMARY))
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(bytes)
	print("T11_NATIVE_SHELF ",JSON.stringify({"checks":checks,"stages":sample,"primary_sha256":hashing.finish().hex_encode(),"process_id":OS.get_process_id()}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
