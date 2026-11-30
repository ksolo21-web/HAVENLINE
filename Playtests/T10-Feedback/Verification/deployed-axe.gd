extends SceneTree

const P = preload("res://field_progression.gd")
const Book = preload("res://field_inventory.gd")
const Save = preload("res://field_save.gd")
var checks := {}
var serial := 0

func _initialize() -> void:
	call_deferred("run")

func check(title: String, value: bool) -> void:
	checks[title]=value
	if not value:push_error(title)

func ledger() -> Book:
	var book:=Book.new()
	book.configure(P.offers())
	return book

func earn(book: Book, kind: String, amount: int) -> void:
	for i in amount:
		serial+=1
		book.collect("earned-"+str(serial),kind)

func buy(book: Book,id: String) -> void:
	for kind: String in book.remaining(id):
		var amount: int=book.remaining(id)[kind]
		earn(book,kind,amount)
		check("real receipt "+id+" "+kind,book.payment(id,kind,false,amount))

func old_v14(book: Book) -> Dictionary:
	var snapshot:=book.snapshot()
	snapshot.version=14
	snapshot.erase("legacy_full_orbit")
	for id: String in P.ADDITIONAL_AXES:snapshot.paid.erase(id)
	return snapshot

func run() -> void:
	var book:=ledger()
	check("fresh run starts with one axe",book.equipped_axes()==1)
	for id: String in [P.HEARTH,P.FIRST]+P.STORAGE+[P.SECOND]:buy(book,id)
	var ready:=book.snapshot()
	var before:=old_v14(book)
	var resumed:=ledger()
	check("v14 unpaid player starts with one axe",resumed.restore(before) and resumed.equipped_axes()==1)
	# A real legacy cap entitlement must survive a restart. Independently exercise
	# the partial legacy bill to ensure the migration grants no free upgrade.
	earn(book,"stone",1)
	book.payment(P.AXES,"stone",false,1)
	var partial:=ledger()
	check("legacy part payment keeps one and its remaining bill",partial.restore(old_v14(book)) and partial.equipped_axes()==1 and partial.remaining(P.AXES).stone==5)
	buy(book,P.AXES)
	var veteran:=ledger()
	check("v14 purchase preserves earned ten and seals later charges",veteran.restore(old_v14(book)) and veteran.equipped_axes()==10 and not veteran.offer_open(P.ADDITIONAL_AXES[0]))
	var veteran_again:=ledger()
	check("grandfathered entitlement survives next launch",veteran_again.restore(veteran.snapshot()) and veteran_again.equipped_axes()==10)
	check("current first receipt earns three",book.equipped_axes()==3)
	var save:=Save.new()
	check("disposable save opened",save.configure(OS.get_cmdline_user_args()) and save.load_into(resumed)==ERR_FILE_NOT_FOUND)
	# Enter through the field's regular load. Position the saved actor at the
	# first purchased pad with enough real material to afford every follow-up.
	book=ledger()
	check("camp save still has unpaid first upgrade",book.restore(ready) and book.equipped_axes()==1)
	for kind: String in ["stone","meat"]: earn(book,kind,40)
	check("prior paid camp committed",save.commit(book)==OK)
	var field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene=field
	for i in 6:await physics_frame
	check("a helper cannot launch an unchosen player upgrade",not field.survivor._plot_authorized(P.AXES))
	var site: Node3D=field.offer_floors[P.AXES]
	field.actor.position=Vector3(site.position.x-.15,0.,site.position.z)
	var expected:=1
	var results:Array=[]
	for id: String in [P.AXES]+P.ADDITIONAL_AXES:
		if id in P.ADDITIONAL_AXES:
			for i in 90:await physics_frame
			check("standing at last pad cannot buy "+id,not field.offer_floors[id].visible and field.inventory.equipped_axes()==expected and field.inventory.paid[id]=={"stone":0,"meat":0})
			field.opening_hud.camp_dock.toggle("Build")
			field.opening_hud.camp_dock.choose(id)
		check("selected invoice appears "+id,field.offer_floors[id].visible)
		for i in 150:
			await physics_frame
			if field.inventory.complete(id):break
		expected=mini(expected+2,10)
		results.append([id,field.inventory.equipped_axes(),field.character_kit.count])
		check("one paid receipt grants only its axes "+id,field.inventory.complete(id) and field.inventory.equipped_axes()==expected and field.character_kit.count==expected and field.inventory.build_order.count(id)==1)
		var cold:=ledger()
		check("cold resume "+id,cold.restore(JSON.parse_string(JSON.stringify(field.inventory.snapshot()))) and cold.equipped_axes()==expected)
	var at_cap: Dictionary=field.inventory.carried.duplicate()
	for i in 120:await physics_frame
	check("no purchase beyond ten",field.character_kit.count==10 and field.inventory.carried==at_cap and not field.inventory.payment(P.ADDITIONAL_AXES[-1],"stone",false))
	print("ORBIT_UPGRADES ",JSON.stringify({"checks":checks,"equipped":results,"initial_position":str(site.position),"final_position":str(field.actor.position),"save_schema":Book.SAVE_VERSION}))
	field.sound.stop_playback()
	for i in 12:
		OS.delay_msec(20)
		await process_frame
	field.queue_free()
	await process_frame
	quit(1 if false in checks.values() else 0)
