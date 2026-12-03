extends SceneTree
var game
var worker
var checks:=[]
var errors:=[]
func check(ok: bool,label: String): 
	checks.append(label)
	if not ok: errors.append(label)
func _initialize(): call_deferred("run")


func run():
	var args:=OS.get_cmdline_user_args()
	var override:=OS.get_environment("WORKER_OVERRIDE")
	if not override.is_empty() and not ProjectSettings.load_resource_pack(override,true): quit(2); return
	var profile=load("res://opening_save.gd").new()
	if not profile.configure(args): quit(2); return
	var mode:=String(args[-1])
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.carry.set_physics_process(false)
	var book=game.inventory
	worker=game.survivor
	if mode=="before-close":
		for i in book.remaining(game.Progress.HEARTH).wood:
			book.collect("camp-%d"%i,"wood")
			book.payment(game.Progress.HEARTH,"wood",false)
		game._apply_hearth(true,false)
		for i in book.survivor_cost:book.collect("fee-%d"%i,"wood")
		game.carry.sync(true)
		game.actor.position=game.settlement_loop.works.PLOT_AT+Vector3(0,0,1.12)
		for tick in 90:
			game.settlement_loop.advance(1./60.)
			game.carry.advance(1./60.)
			if book.settlement.survivor_paid: break
		check(book.settlement.survivor_paid and not book.settlement.rescued,"original build wrote a funded but unstarted hire")
	else:
		check(book.settlement.survivor_paid and not book.settlement.rescued and game.actor.position.distance_to(worker.actor.position)>1.46,"fresh launch restores full paid fee away from NPC")
		game.settlement_loop.advance(1./60.)
		check(book.settlement.rescued and worker.phase=="to_tree" and not worker.route.is_empty(),"first normal simulation step dispatches the restored hire")
		check(not game.settlement_loop.recruit_paid_survivor() and book.carried.wood==0,"confirmed hire cannot debit or claim the fee a second time")
	print(mode," ",checks," failures ",errors)
	quit(1 if not errors.is_empty() else 0)
