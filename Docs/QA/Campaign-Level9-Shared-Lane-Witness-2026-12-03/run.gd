extends SceneTree
const Lane = preload("res://lane.gd")
var checks := 0
var failures := 0
func check(ok:bool,label:String):
	checks+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func _initialize():
	var x := Lane.new()
	var j := x.world.inventory.settlement
	for tick in 120: x.advance(1.0/60.0)
	check(j.line_load.wood==1 and is_equal_approx(j.line_progress.wood,0.42),"disconnected wood stayed in flight")
	check(j.line_load.stone==0 and x.world.inventory.stored.stone==2,"connected stone did not launch or debit while wood occupied shared lane")
	check(x.dispatches==0 and x.arrivals==0,"no receipts while blocked")
	x.lengths.wood=1.0
	x.advance(0.7)
	check(j.line_load.wood==0 and j.hoppers.wood==1 and x.arrivals==1,"reconnected wood arrived exactly once")
	check(j.line_load.stone==1 and x.world.inventory.stored.stone==1 and x.dispatches==1,"stone launched after wood freed shared lane")
	x.advance(1.0)
	check(j.line_load.stone==0 and j.hoppers.stone==1 and x.arrivals==2,"stone reached hopper once")
	var control := Lane.new()
	control.world.inventory.settlement.line_load.wood=0
	control.advance(0.0)
	check(control.dispatches==1 and control.world.inventory.stored.stone==1,"stone dispatches with same route when no wood is in flight")
	print("RESULT ",checks-failures,"/",checks)
	x.loop=null
	control.loop=null
	quit(int(failures>0))
