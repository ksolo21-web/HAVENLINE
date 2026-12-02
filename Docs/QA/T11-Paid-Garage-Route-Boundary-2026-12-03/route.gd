extends SceneTree
class Rules:
	const GARAGE := "snow_garage"
	const TRUCK := "snow_truck"
class Inventory:
	var garage_paid := false
	func complete(id: String) -> bool: return id == Rules.GARAGE and garage_paid
	func offer_open(_id: String) -> bool: return false
class Truck:
	var area := Rect2(3.5,0,1.2,8)
	func garage_footprint(_y: float) -> Rect2: return area
class Layout:
	var actor_radius := .31
class FieldEnv:
	var COURTS := [Vector4.ZERO,Vector4.ZERO,Vector4.ZERO]
class World:
	var inventory := Inventory.new()
	var snow_truck := Truck.new()
	var layout := Layout.new()
	var field_env := FieldEnv.new()
	var offer_floors := {}
const NAMES := ["camp_cooker"]
var world := World.new()
var total := 0
var failures := 0
func bounds() -> Rect2: return Rect2(0,0,8,8)
func owned(_id: String) -> bool: return true
func center(_id: String) -> Vector2: return Vector2(5.5,3)
func footprint(_id: String, pos: Vector2) -> Rect2: return Rect2(pos - Vector2(.3,.3),Vector2(.6,.6))
func service_areas(_id: String, pos: Vector2) -> Array[Rect2]: return [Rect2(pos+Vector2(-.1,1),Vector2(.2,.3))]
func xz(p: Vector3) -> Vector2: return Vector2(p.x,p.z)
func _can_reach_working_sides(moving:String, at:Vector2, proposed:Dictionary) -> bool:
	var floor:=bounds().grow(-float(world.layout.actor_radius)-.19)
	const CELL:=.25
	var grid:=AStarGrid2D.new()
	var count:=Vector2i((floor.size/CELL).floor())+Vector2i.ONE
	grid.region=Rect2i(Vector2i.ZERO,count)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var goals:Array[Vector2]=[Vector2(0.,floor.end.y-.55),Vector2(floor.end.x-.55,0.)]
	for offer:String in world.offer_floors:
		if offer in [Rules.GARAGE,Rules.TRUCK]: continue
		var pad:Vector2=xz(world.offer_floors[offer].global_position)
		if world.inventory.offer_open(offer) and floor.has_point(pad): goals.append(pad)
	for other:String in NAMES:
		if not owned(other): continue
		var pos:Vector2=at if other==moving else proposed.get(other,center(other))
		var body:=footprint(other,pos).grow(float(world.layout.actor_radius)+.04)
		var begin:=Vector2i(((body.position-floor.position)/CELL).ceil()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		var end:=Vector2i(((body.end-floor.position)/CELL).floor()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		if begin.x<=end.x and begin.y<=end.y: grid.fill_solid_region(Rect2i(begin,end-begin+Vector2i.ONE))
		for use:Rect2 in service_areas(other,pos): goals.append(use.get_center())
	var start:=Vector2i(((Vector2(1.72,1.8)-floor.position)/CELL).round()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
	if grid.is_point_solid(start): return false
	for goal:Vector2 in goals:
		var end:=Vector2i(((goal-floor.position)/CELL).round()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		if grid.is_point_solid(end) or grid.get_id_path(start,end).is_empty(): return false
	return true

func _candidate(moving:String, at:Vector2, proposed:Dictionary) -> bool:
	var floor:=bounds().grow(-float(world.layout.actor_radius)-.19)
	const CELL:=.25
	var grid:=AStarGrid2D.new()
	var count:=Vector2i((floor.size/CELL).floor())+Vector2i.ONE
	grid.region=Rect2i(Vector2i.ZERO,count)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var goals:Array[Vector2]=[Vector2(0.,floor.end.y-.55),Vector2(floor.end.x-.55,0.)]
	for offer:String in world.offer_floors:
		if offer in [Rules.GARAGE,Rules.TRUCK]: continue
		var pad:Vector2=xz(world.offer_floors[offer].global_position)
		if world.inventory.offer_open(offer) and floor.has_point(pad): goals.append(pad)
	for other:String in NAMES:
		if not owned(other): continue
		var pos:Vector2=at if other==moving else proposed.get(other,center(other))
		var body:=footprint(other,pos).grow(float(world.layout.actor_radius)+.04)
		var begin:=Vector2i(((body.position-floor.position)/CELL).ceil()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		var end:=Vector2i(((body.end-floor.position)/CELL).floor()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		if begin.x<=end.x and begin.y<=end.y: grid.fill_solid_region(Rect2i(begin,end-begin+Vector2i.ONE))
		for use:Rect2 in service_areas(other,pos): goals.append(use.get_center())
	if world.inventory.complete(Rules.GARAGE):
		var garage: Rect2 = world.snow_truck.garage_footprint(world.field_env.COURTS[2].w).grow(float(world.layout.actor_radius)+.04)
		for row in count.y:
			for column in count.x:
				var cell := Vector2i(column,row)
				if garage.has_point(floor.position + Vector2(cell)*CELL): grid.set_point_solid(cell)
	var start:=Vector2i(((Vector2(1.72,1.8)-floor.position)/CELL).round()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
	if grid.is_point_solid(start): return false
	for goal:Vector2 in goals:
		var end:=Vector2i(((goal-floor.position)/CELL).round()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		if grid.is_point_solid(end) or grid.get_id_path(start,end).is_empty(): return false
	return true

func expect(label: String, result: bool) -> void:
	total += 1
	if not result:
		failures +=1
	print("PASS " if result else "FAIL ",label)
func _initialize() -> void:
	var target := Vector2(5.5,3)
	expect("unpaid negative control original allows",_can_reach_working_sides("camp_cooker",target,{}))
	expect("unpaid negative control candidate allows",_candidate("camp_cooker",target,{}))
	world.inventory.garage_paid = true
	expect("body does not overlap garage",not footprint("camp_cooker",target).intersects(world.snow_truck.area))
	expect("service does not overlap garage",not service_areas("camp_cooker",target)[0].intersects(world.snow_truck.area))
	expect("original falsely certifies the paid split",_can_reach_working_sides("camp_cooker",target,{}))
	expect("candidate rejects the paid split",not _candidate("camp_cooker",target,{}))
	world.snow_truck.area.size.y = 4.5
	expect("passable paid path original allows",_can_reach_working_sides("camp_cooker",target,{}))
	expect("passable paid path candidate allows",_candidate("camp_cooker",target,{}))
	world.snow_truck.area = Rect2(3.5,0,1.2,7.2)
	expect("too narrow for actor candidate rejects",not _candidate("camp_cooker",target,{}))
	print("%d/%d" % [total-failures,total])
	quit(failures)
