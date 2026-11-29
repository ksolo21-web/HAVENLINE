extends RefCounted
## A storehouse queue and an appliance use the same reachable serving floor
## as the player. This local grid exists only after a paid conveyor arrives.
const STEP:=.14
const Gauge=preload("res://field_conveyor_gauge.gd")
const SOLE:=.31
const Walk=preload("res://field_conveyor_crossings.gd")
var world
var grid:=AStarGrid2D.new()
var boundary:=Rect2()
var rail_cells:Dictionary={}
var buildings:Array[Rect2]=[]
var hearth:=Rect2()
var stock_machine:=Rect2()
var services:Dictionary={}
var paths:Dictionary={}
var public_cells:Dictionary={}
var ready:=false

static func _bucket(p:Vector2) -> Vector2i:return Vector2i(floori(p.x/.90),floori(p.y/.90))
func _key(p:Vector2) -> Vector2i:return Vector2i(((p-grid.offset)/STEP).round())
func _at(cell:Vector2i) -> Vector2:return grid.offset+Vector2(cell)*STEP
static func _closest(p:Vector2,a:Vector2,b:Vector2) -> Vector2:
	if a.distance_squared_to(b)<.000001:return a
	return Geometry2D.get_closest_point_to_segment(p,a,b)

func install(host,routes:Dictionary,gauge) -> void:
	world=host
	boundary=world.camp_layout.bounds()
	buildings=world.camp_layout.obstacles()
	hearth=world.camp_layout.footprint("center_hearth",world.camp_layout.center("center_hearth"))
	buildings.erase(hearth)
	if gauge.receiver:
		stock_machine=gauge.receiver.shell
		buildings.append(stock_machine)
	var grid_segments:Array[Array]=[]
	for path:PackedVector3Array in routes.values():
		path=Walk.resample(path)
		for i in range(1,path.size()):
			var a:=path[i-1]
			var b:=path[i]
			if maxf(a.y,b.y)<-.12 or minf(a.y,b.y)>1.96:continue
			var first:=Walk.flat(a)
			var second:=Walk.flat(b)
			var half_width:=maxf(gauge.at(a),gauge.at(b))*.5+.002
			var reach:=Vector2.ONE*(half_width+.66)
			var low:=_bucket(first.min(second)-reach)
			var high:=_bucket(first.max(second)+reach)
			var record:=[first,second,half_width]
			grid_segments.append(record)
			for x in range(low.x,high.x+1):
				for z in range(low.y,high.y+1):
					var key:=Vector2i(x,z)
					if not rail_cells.has(key):rail_cells[key]=[]
					rail_cells[key].append(record)
	var court:=boundary.grow(-.35)
	grid.region=Rect2i(Vector2i.ZERO,Vector2i((court.size/STEP).floor())+Vector2i.ONE)
	grid.offset=court.position
	grid.cell_size=Vector2.ONE*STEP
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var targets:={
		"store":Walk.flat(world.depot.apron.global_position),
		"wood":Walk.flat(world.processors.apron_position("wood")),
		"stone":Walk.flat(world.processors.apron_position("stone")),
		"meat":Walk.flat(world.lakeshore.apron_position()),
		"cooker_output":Walk.flat(world.lakeshore.output_apron_position()),
		"counter":Walk.flat(world.counter.service_point.global_position)}
	_paint_solid_shapes(grid_segments)
	var safe:=_free_cell(Vector2(1.72,1.8),false)
	if safe==Vector2i(-999,-999):return
	_fill_public_floor(safe,targets)
	ready=true

# Paint only the grid cells within each shape's bounding region. The original
# closed-distance predicates still determine which candidates become solid.
func _paint_bounds(low:Vector2,high:Vector2) -> Rect2i:
	var u:=Vector2i(((low-grid.offset)/STEP).floor()).max(grid.region.position)
	var v:=Vector2i(((high-grid.offset)/STEP).ceil()).min(grid.region.end-Vector2i.ONE)
	return Rect2i(u,(v-u+Vector2i.ONE).max(Vector2i.ZERO))

func _paint_solid_shapes(segments:Array[Array]) -> void:
	var body_margin:=.36
	var body_sq:=body_margin*body_margin
	for box:Rect2 in buildings:
		var ext:=box.grow(body_margin+.001)
		var cells:=_paint_bounds(ext.position,ext.end)
		for y in range(cells.position.y,cells.end.y):
			for x in range(cells.position.x,cells.end.x):
				var cell:=Vector2i(x,y)
				var p:=_at(cell)
				if p.distance_squared_to(p.clamp(box.position,box.end))<body_sq:
					grid.set_point_solid(cell)
	var center:=hearth.get_center()
	var radius:=hearth.size.x*.5+body_margin
	var ext:=Vector2.ONE*(radius+.001)
	var hearth_cells:=_paint_bounds(center-ext,center+ext)
	var hearth_sq:=pow(radius,2)
	for y in range(hearth_cells.position.y,hearth_cells.end.y):
		for x in range(hearth_cells.position.x,hearth_cells.end.x):
			var cell:=Vector2i(x,y)
			if _at(cell).distance_squared_to(center)<hearth_sq:
				grid.set_point_solid(cell)
	for seg:Array in segments:
		var first:Vector2=seg[0]
		var second:Vector2=seg[1]
		radius=SOLE+.026+float(seg[2])
		var radius_sq:=pow(radius,2)
		ext=Vector2.ONE*(radius+.001)
		var cells:=_paint_bounds(first.min(second)-ext,first.max(second)+ext)
		for y in range(cells.position.y,cells.end.y):
			for x in range(cells.position.x,cells.end.x):
				var cell:=Vector2i(x,y)
				if grid.is_point_solid(cell):continue
				var p:=_at(cell)
				if p.distance_squared_to(_closest(p,first,second))<radius_sq:
					grid.set_point_solid(cell)

# Preserve exactly the original FIFO order (left, right, up, down), including
# which service point wins when two valid floor cells have identical distance.
func _fill_public_floor(safe:Vector2i,targets:Dictionary) -> void:
	var width:=grid.region.size.x
	var height:=grid.region.size.y
	var total:=width*height
	# 0 unseen, 1 discovered walkable, 2 known solid. Each cell is checked
	# against AStarGrid2D at most once, and no Dictionary lookup is needed
	# when traversing a neighbor. Keep the public Dictionary for consumers.
	var seen:=PackedByteArray()
	seen.resize(total)
	var queue:=PackedInt32Array()
	queue.resize(total)
	var first:=safe.y*width+safe.x
	queue[0]=first
	seen[first]=1
	var tail:=1
	var cursor:=0
	while cursor<tail:
		var index:=queue[cursor]
		cursor+=1
		var column:=index%width
		@warning_ignore("integer_division")
		var row:=index/width
		if column>0 and seen[index-1]==0:
			if grid.is_point_solid(Vector2i(column-1,row)):seen[index-1]=2
			else:
				seen[index-1]=1
				queue[tail]=index-1
				tail+=1
		if column<width-1 and seen[index+1]==0:
			if grid.is_point_solid(Vector2i(column+1,row)):seen[index+1]=2
			else:
				seen[index+1]=1
				queue[tail]=index+1
				tail+=1
		if row>0 and seen[index-width]==0:
			if grid.is_point_solid(Vector2i(column,row-1)):seen[index-width]=2
			else:
				seen[index-width]=1
				queue[tail]=index-width
				tail+=1
		if row<height-1 and seen[index+width]==0:
			if grid.is_point_solid(Vector2i(column,row+1)):seen[index+width]=2
			else:
				seen[index+width]=1
				queue[tail]=index+width
				tail+=1
	# Service candidates need only lie within the original 20 m² limit.
	# Search each target's conservative grid window independently. Rank by
	# squared distance then original BFS index; predicates remain unchanged.
	var rank:=PackedInt32Array()
	rank.resize(total)
	for i in tail:
		var index:=queue[i]
		rank[index]=i+1
		@warning_ignore("integer_division")
		var row:=index/width
		public_cells[Vector2i(index%width,row)]=true
	for id:String in targets:
		var target:Vector2=targets[id]
		var relative:Vector2=(target-grid.offset)/STEP
		var cells:=sqrt(20.)/STEP+1.
		var low:=Vector2i((relative-Vector2.ONE*cells).floor()).max(Vector2i.ZERO)
		var high:=Vector2i((relative+Vector2.ONE*cells).ceil()).min(grid.region.size-Vector2i.ONE)
		var best:=INF
		var best_rank:=total+1
		for row in range(low.y,high.y+1):
			for column in range(low.x,high.x+1):
				var order:=rank[row*width+column]
				if order==0:continue
				var position:=_at(Vector2i(column,row))
				var closeness:=position.distance_squared_to(target)
				if closeness>20. or closeness>best or (closeness==best and order>=best_rank):continue
				var p:=Vector3(position.x,0,position.y)
				var accepts:=false
				match id:
					"store":accepts=world.depot.at_loading_area(p)
					"wood","stone":accepts=world.processors.at_station(p)==id and not world.lakeshore.at_cooker(p)
					"meat":accepts=world.lakeshore.at_cooker(p)
					"cooker_output":accepts=world.lakeshore.at_output(p)
					"counter":accepts=world.counter.at_service(p)
				if accepts:
					best=closeness
					best_rank=order
					services[id]=p

func _body_clear(p:Vector2,margin:=.323) -> bool:
	if p.distance_squared_to(hearth.get_center())<pow(hearth.size.x*.5+margin,2):return false
	for box:Rect2 in buildings:
		if p.distance_squared_to(p.clamp(box.position,box.end))<margin*margin:return false
	return true

func _body_line(a:Vector2,b:Vector2,margin:float) -> bool:
	if not _body_clear(a,margin) or not _body_clear(b,margin):return false
	if _closest(hearth.get_center(),a,b).distance_to(hearth.get_center())<hearth.size.x*.5+margin:return false
	var span:=Rect2(a,Vector2.ZERO).expand(b).grow(margin+.002)
	for box in buildings:
		if not span.intersects(box):continue
		var vertices:=[box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]
		for i in 4:
			var p:Vector2=vertices[i]
			var q:Vector2=vertices[(i+1)%4]
			if Geometry2D.segment_intersects_segment(a,b,p,q)!=null:return false
			if p.distance_squared_to(_closest(p,a,b))<margin*margin:return false
	return true

func _step_clear(a:Vector2,b:Vector2) ->bool:
	return _body_line(a,b,.331) and line_clear(a,b,.309)

# A foot exactly tangent to a rounded building corner needs one step out to
# the clear grid before it can use a long diagonal waypoint.
func _escape(start:Vector2,aim:Vector2) -> Vector2:
	var cell:=_key(start)
	var best:=INF
	var result:=start
	for dx in range(-2,3):
		for dz in range(-2,3):
			var id:=cell+Vector2i(dx,dz)
			if not grid.region.has_point(id) or grid.is_point_solid(id):continue
			var p:=_at(id)
			if p.distance_to(start)<.045:continue
			if not _body_line(start,p,.288) or not line_clear(start,p,.277):continue
			var score:=p.distance_to(aim)+p.distance_to(start)*.28
			if score<best:
				result=p
				best=score
	return result

func disc_clear(p:Vector2,radius:float) -> bool:
	if stock_machine.has_area() and p.distance_squared_to(p.clamp(stock_machine.position,stock_machine.end))<radius*radius:return false
	for seg:Array in rail_cells.get(_bucket(p),[]):
		var radius2:=pow(radius+float(seg[2]),2)
		if p.distance_squared_to(_closest(p,seg[0],seg[1]))<radius2:return false
	return true

func line_clear(a:Vector2,b:Vector2,radius:float,bodies:=false) -> bool:
	if bodies and not _body_line(a,b,radius+.006):return false
	var steps:=maxi(1,ceili(a.distance_to(b)/.075))
	for i in steps+1:
		var at:=a.lerp(b,float(i)/steps)
		if not disc_clear(at,radius):return false
	return true

func constrain(from:Vector3,to:Vector3,radius:float) -> Vector3:
	if rail_cells.is_empty():return to
	var p:=Walk.flat(to)
	if stock_machine.has_area():
		var before:=Walk.flat(from)
		var sweep:=Rect2(before,Vector2.ZERO).expand(p).grow(radius+.002)
		if sweep.intersects(stock_machine):
			# Follow the outside of the cabinet even for a long joystick frame.
			var segments:=maxi(1,ceili(before.distance_to(p)/.10))
			var delta:Vector2=(p-before)/segments
			p=before
			for step in segments:
				p+=delta
				var closest:=p.clamp(stock_machine.position,stock_machine.end)
				var outward:=p-closest
				if outward.length_squared()>=radius*radius:continue
				if outward.length_squared()<.000001:
					var middle:=p-stock_machine.get_center()
					var depth:=stock_machine.size*.5-middle.abs()
					if depth.x<depth.y:
						outward=Vector2.RIGHT if middle.x>=0 else Vector2.LEFT
						closest.x=stock_machine.end.x if middle.x>=0 else stock_machine.position.x
					else:
						outward=Vector2.DOWN if middle.y>=0 else Vector2.UP
						closest.y=stock_machine.end.y if middle.y>=0 else stock_machine.position.y
				p=closest+outward.normalized()*(radius+.003)
			to=Vector3(p.x,to.y,p.y)
	if disc_clear(p,radius):return to
	var previous:=Walk.flat(from)
	var result:=p
	for iteration in 3:
		var moved:=false
		for seg:Array in rail_cells.get(_bucket(result),[]):
			var near:=_closest(result,seg[0],seg[1])
			var delta:=result-near
			var reach:=float(seg[2])+radius+.002
			if delta.length_squared()>=reach*reach:continue
			if delta.length_squared()<.000001:delta=previous-near
			if delta.length_squared()<.000001:delta=Vector2.RIGHT
			result=near+delta.normalized()*reach
			moved=true
		if not moved:break
	if _body_clear(result) and disc_clear(result,radius):
		return Vector3(result.x,to.y,result.y)
	return from

func _free_cell(p:Vector2,known_public:bool) -> Vector2i:
	var middle:=_key(p)
	if grid.region.has_point(middle) and not grid.is_point_solid(middle) and (not known_public or public_cells.has(middle)):return middle
	for r in range(1,17):
		var nearest:=Vector2i(-999,-999)
		var best:=INF
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				if maxi(absi(x),absi(y))!=r:continue
				var test:=middle+Vector2i(x,y)
				if not grid.region.has_point(test) or grid.is_point_solid(test) or (known_public and not public_cells.has(test)):continue
				var dist:=p.distance_squared_to(_at(test))
				if dist<best:
					nearest=test
					best=dist
		if is_finite(best):return nearest
	return Vector2i(-999,-999)

func waypoint(from:Vector3,to:Vector3) -> Vector3:
	if not ready:return to
	var start:=Walk.flat(from)
	var aim:=Walk.flat(to)
	if not boundary.grow(.6).has_point(start) or not boundary.grow(.6).has_point(aim):
		return world.camp_layout.next_waypoint(from,to)
	if _step_clear(start,aim):return to
	if not _body_clear(start,.332) or not disc_clear(start,.309):
		var escape:=_escape(start,aim)
		if escape.distance_to(start)>.045:return Vector3(escape.x,to.y,escape.y)
	var a:=_free_cell(start,false)
	var b:=_free_cell(aim,true)
	if a==Vector2i(-999,-999) or b==Vector2i(-999,-999):return from
	var key:=Vector4i(a.x,a.y,b.x,b.y)
	if paths.has(key):
		var cached:Vector2=paths[key]
		if cached.distance_to(start)<.045 or not _step_clear(start,cached):paths.erase(key)
	if not paths.has(key):
		if paths.size()>768:paths.clear()
		var path:=grid.get_id_path(a,b)
		if path.is_empty():return from
		var next:=start
		for cell:Vector2i in path:
			var p:=_at(cell)
			if p.distance_to(start)<.05:continue
			if not _step_clear(start,p):break
			next=p
		if next.distance_to(start)<.045:next=_escape(start,aim)
		paths[key]=next
	var q:Vector2=paths[key]
	return Vector3(q.x,to.y,q.y)

# A saved position can be under a newly installed line after a layout update.
# Leave clear ground untouched; use the public grid for an obstructed arrival.
func resume_position(at: Vector3, radius: float) -> Vector3:
	var feet := Walk.flat(at)
	# The navigation grid routes couriers around buildings. A player saved
	# on the actual aisle inside the storehouse can safely remain there.
	if world.depot.house.on_walkable_aisle(at,radius) and disc_clear(feet,radius):return at
	if not ready or not boundary.has_point(feet):
		return at
	var cell := _free_cell(feet, true)
	if _body_clear(feet, radius) and disc_clear(feet, radius):
		# Gate thresholds sit outside the public interior grid. A clear approach
		# stays exactly where it was. Inside, also rule out fenced-off pockets.
		if not boundary.grow(-radius-.08).has_point(feet):
			return at
		if public_cells.has(cell) and _step_clear(feet, _at(cell)):
			return at
	if not public_cells.has(cell):
		return world.lifecycle.safe_start()
	var point := _at(cell)
	return Vector3(point.x, at.y, point.y)
