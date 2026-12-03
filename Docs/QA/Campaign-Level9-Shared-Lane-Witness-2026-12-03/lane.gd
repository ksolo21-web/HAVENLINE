extends RefCounted
const SPEED := 1.0
const LANES := ["wood", "stone"]
const COOKER_HEADWAY := 0.3
class Progress:
	const SUPPLY_LINE := "supply"
	const FOOD_LINE := "food"
class Rules:
	const HOPPER_CAPACITY := 10
	static func waiting_meals(_j): return 0
class Logistics:
	const RAW := ["wood", "stone"]
	const INPUT_FOR := {}
	const SPACE := {}
	static func rack(_j,_k): return 0
	static func receiving_space(_j,_k): return false
class Market:
	static func add_to_counter(_j,_k,_n): pass
class Book:
	var settlement := {"line_load":{"wood":1,"stone":0},"line_progress":{"wood":0.42,"stone":0.0},"hoppers":{"wood":0,"stone":0},"dispatch_cursor":0}
	var stored := {"wood":0,"stone":2}
	func complete(k:String)->bool: return k=="supply"
class Carry:
	func available_on_shelf(_k:String)->int: return 2
class Encounter:
	func is_machine_down(_k:String)->bool: return false
class World:
	var inventory := Book.new()
	var carry := Carry.new()
	var encounters := Encounter.new()
	var persist_blocked := false
class Net:
	var receiver
var world := World.new()
var network := Net.new()
var loop = self
var lengths := {"wood":0.0,"stone":1.0}
var paths := {"wood":[Vector3.ZERO,Vector3.RIGHT],"stone":[Vector3.ZERO,Vector3.FORWARD]}
var dispatches := 0
var arrivals := 0
func line_live(_lane:String)->bool: return true
func refresh_paths()->void: pass
func present()->void: pass
func _buffer_needs_meal(_j:Dictionary)->bool: return false
func buffer_capacity()->int: return 8
func available_to_feeder(_k:String)->bool: return true
func commit_receipt(c:String,_at:Vector3,_s:String)->bool:
	if c=="conveyor_dispatch": dispatches+=1
	if c=="conveyor_delivery": arrivals+=1
	return true
func _launch(lane:String)->bool:
	var book=world.inventory
	var j:Dictionary=book.settlement
	if not line_live(lane) or lengths.get(lane,0.)<=0. or j.line_load[lane]!=0:return false
	if lane=="meal" or lane=="meal_to_store":
		# The two destinations share the cooker's physical discharge throat.
		var other:="meal_to_store" if lane=="meal" else "meal"
		if j.line_load[other]>0 and float(j.line_progress[other])*float(lengths.get(other,0.))<COOKER_HEADWAY:return false
	if lane in Logistics.RAW:
		if lane=="wood" and j.line_load.stone>0 or lane=="stone" and j.line_load.wood>0:return false
		if world.carry.available_on_shelf(lane)<1 or not loop.available_to_feeder(lane):return false
		book.stored[lane]-=1
	elif lane in Logistics.INPUT_FOR:
		if lane=="planks" and j.line_load.blocks>0 or lane=="blocks" and j.line_load.planks>0:return false
		if Logistics.rack(j,Logistics.INPUT_FOR[lane])<1 or not Logistics.receiving_space(j,lane):return false
	elif lane=="meal_to_store":
		if Rules.waiting_meals(j)<1 or not Logistics.receiving_space(j,"meal"):return false
		# A full buffer, an occupied merge or a disconnected express path
		# diverts the next roast to storage. Orders decide the sale only.
		if lengths.get("meal",0.)>0. and _buffer_needs_meal(j):return false
	else:
		if not _buffer_needs_meal(j):return false
		if lane=="stored_meal":
			if loop.exchange._shelf_amount("meal")<1:return false
			j.product_store.meal-=1
		elif Rules.waiting_meals(j)<1:return false
	j.line_load[lane]=1
	j.line_progress[lane]=0.
	j.dispatch_cursor=(LANES.find(lane)+1)%LANES.size()
	return loop.commit_receipt("conveyor_dispatch",paths[lane][0],"carry")

func _arrive(lane:String)->bool:
	var j:Dictionary=world.inventory.settlement
	if j.line_load[lane]!=1 or j.line_progress[lane]<1.:return false
	var destination:Vector3=paths[lane][-1]
	if lane in Logistics.RAW:
		if world.encounters.is_machine_down(lane) or j.hoppers[lane]>=Rules.HOPPER_CAPACITY:return false
		j.hoppers[lane]+=1
	elif lane=="meal" or lane=="stored_meal":
		if j.counter_stock>=buffer_capacity():return false
		if network.receiver:destination=network.counter_buffer_position(network.receiver.position_in_queue(j.counter_stock,j.market.sold.meal))
		Market.add_to_counter(j,"meal",1)
	else:
		var product: String="meal" if lane=="meal_to_store" else lane
		if j.product_store[product]>=Logistics.SPACE[product]:return false
		j.product_store[product]+=1
	j.line_load[lane]=0
	j.line_progress[lane]=0.
	var kind:String=Logistics.INPUT_FOR.get(lane,lane if lane in Logistics.RAW else "meat")
	return loop.commit_receipt("conveyor_delivery",destination,"deposit_"+kind)

func advance(dt:float)->void:
	if not world.inventory.complete(Progress.SUPPLY_LINE) and not world.inventory.complete(Progress.FOOD_LINE):
		present() # Show hand-delivered dishes and warehouse products before automation.
		return
	refresh_paths()
	var cursor:int=world.inventory.settlement.dispatch_cursor
	for i in LANES.size():
		var lane:String=LANES[(cursor+i)%LANES.size()]
		if world.persist_blocked:break
		if not line_live(lane) or lengths.get(lane,0.)<=0.:continue
		var j:Dictionary=world.inventory.settlement
		if j.line_load[lane]==0:_launch(lane)
		elif dt>0:
			j.line_progress[lane]=minf(1.,float(j.line_progress[lane])+SPEED*dt/float(lengths[lane]))
			if j.line_progress[lane]>=1.:_arrive(lane)
	present()

