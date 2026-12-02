extends SceneTree
const Inventory=preload("res://field_inventory.gd")
const Progress=preload("res://field_progression.gd")
const Clock=preload("res://field_raid_director.gd")
var checks:={}
var original:={}
func check(id:String,ok:bool)->void: checks[id]=ok
func stock(book,id:String,kind:String,n:int)->bool:
	for i in n:
		if not book.collect("raid-%s-%s-%d"%[id,kind,i],kind):return false
	return true
func pay(book,id:String)->bool:
	for k:String in book.remaining(id):
		var n:int=book.remaining(id)[k]
		if n>0 and (not stock(book,id,k,n) or not book.payment(id,k,false,n)):return false
	return book.complete(id)
func pick()->String:return "gate-east"
func old_gate(stage:int,world:Dictionary)->bool:
	var has_defenses: bool = stage >= 3 and (world.inventory.offer_open("watchtower") or world.inventory.complete("watchtower"))
	return has_defenses
func paid_gate(stage:int,world:Dictionary)->bool:
	return stage >= 3 and world.inventory.complete("watchtower")
func _initialize()->void:
	var b:=Inventory.new()
	check("real inventory staged",b.configure(Progress.offers()) and b.staged)
	for id:String in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:
		check("normal ledger payment "+id,pay(b,id))
	var stage:=Progress.stage(b)
	var world:={"inventory":b}
	var clock:=Clock.new()
	var legacy_clock:=Clock.new()
	check("L1 offer gate prevents even original timer",legacy_clock.advance(1300.,old_gate(stage,world),true,pick)=="")
	check("new L1 timer stays at first warning value",clock.advance(1300.,paid_gate(stage,world),true,pick)=="" and clock.seconds_left==1200.)
	b.settlement.level=2
	check("L2 exposes unpaid tower",b.offer_open("watchtower") and not b.complete("watchtower"))
	var signal_name:=legacy_clock.advance(1200.,old_gate(stage,world),true,pick)
	original={"notification":signal_name,"phase":legacy_clock.phase,"seconds_left":legacy_clock.seconds_left}
	check("tender gate alone still warns in L2 before tower purchase",signal_name=="warning" and legacy_clock.phase=="warning")
	check("paid-only rule does not start countdown merely for an open tower",clock.advance(1200.,paid_gate(stage,world),true,pick)=="" and clock.seconds_left==1200.)
	check("one wood can fund the tower partially",stock(b,"partial","wood",1) and b.payment("watchtower","wood",false))
	check("partial tower payment does not start countdown",clock.advance(1200.,paid_gate(stage,world),true,pick)=="" and clock.seconds_left==1200.)
	check("tower completes by legitimate ledger payment",pay(b,"watchtower") and b.complete("watchtower"))
	check("completed tower still requires stage three",not paid_gate(2,world) and paid_gate(3,world))
	check("clock counts from completed purchase, not open offer",clock.advance(1.,paid_gate(stage,world),true,pick)=="" and clock.seconds_left==1199.)
	var cold:=Clock.new()
	check("clock snapshot restores same remaining value",cold.restore(clock.snapshot()) and cold.seconds_left==1199.)
	check("latest pre-warning boundary stays quiet",cold.advance(1198.75,paid_gate(stage,world),true,pick)=="" and is_equal_approx(cold.seconds_left,.25))
	check("first warning starts after full 1200 seconds",cold.advance(.25,paid_gate(stage,world),true,pick)=="warning" and cold.entrance=="gate-east" and cold.seconds_left==300.)
	var warning_restore:=Clock.new()
	check("in-progress warning retains finite timer on restore",warning_restore.restore(cold.snapshot()) and warning_restore.advance(299.,false,false,pick)=="" and warning_restore.phase=="warning" and warning_restore.seconds_left==1.)
	print("F23_RAID_GATE ",JSON.stringify({"checks":checks,"old_after_l2_wait":original}))
	quit(1 if checks.values().has(false) else 0)
