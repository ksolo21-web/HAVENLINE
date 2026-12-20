extends "res://tests/qa_storage_stream.gd"

## #137 authors nine L1 receipts, the tower/drill at L2, and the garage at L27.
const BUILD_ORDER = ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","orbit_upgrade","camp_cooker","saw_bench"]
const PaidPlotWalk = preload("res://tests/support/paid_plot_walk.gd")
var visits := []

func point_for(id: String) -> Vector3:
 return field.carry.receivers[id].global_position

func distance_to_target(point: Vector3, mark: Node3D) -> float:
 if is_instance_valid(mark):
  return field.Reach.plot_distance(mark, field.actor.global_position)
 return (field.actor.global_position-point).slide(Vector3.UP).length()

func touch_plot(point: Vector3, tolerance := .42, mark: Node3D = null, interior_legs: Array[Vector3] = []) -> bool:
 # Expansion pads can be outside the authored palisade. Keep the same
 # physical touch, time budget and payment checks; go through the real
 # resource gate instead of trying to drive through a fence.
 var route: Array[Vector3] = []
 var camp = field.field_env
 var feet: Vector3 = field.actor.global_position
 if field.camp_active and camp.is_inside_camp(feet) != camp.is_inside_camp(point):
  var gate: Node3D = field.gates[0]
  var inside := gate.to_global(Vector3(0., 0., -1.12))
  var outside := gate.to_global(Vector3(0., 0., 2.55))
  if camp.is_inside_camp(feet):
   route.assign([inside, outside])
   route.append_array(field.survivor._outdoor_path(outside, point))
  else:
   route = field.survivor._outdoor_path(feet, outside)
   route.append(inside)
 if route.is_empty(): route.append_array(interior_legs)
 if route.is_empty() or not route[-1].is_equal_approx(point): route.append(point)
 var leg := 0
 var last_target := point
 for tick in 360:
  if distance_to_target(point, mark) <= tolerance:
   steer(Vector2.ZERO)
   for settle in 12: await physics_frame
   if distance_to_target(point, mark) <= tolerance+.24: return true
  if leg < route.size()-1 and field.actor.global_position.distance_to(route[leg]) <= .32: leg += 1
  var target := route[leg]
  var at: Vector3 = field.actor.global_position
  if camp.is_inside_camp(at) and camp.is_inside_camp(target) and (
    (leg < route.size()-1 and not camp.travel_clear(at, target, .26)) or
    (leg == route.size()-1 and is_instance_valid(mark))):
   var next: Vector3 = field.camp_layout.next_waypoint(at, target, .26)
   if not next.is_equal_approx(at): target = next
  last_target = target
  move_to([target.x,target.z],.08)
  await physics_frame
 steer(Vector2.ZERO)
 print("PLOT_ROUTE stall goal=", point, " feet=", field.actor.global_position, " leg=",leg, " route=", route, " steered=",last_target)
 return false

# Measure this paid route against the moving player's own capsule and the
# imported scene colliders, not the AI's simplified placement rectangles.
func physical_clear(from: Vector3, to: Vector3) -> bool:
 var pose: Transform3D = field.actor.global_transform
 pose.origin = Vector3(from.x, field.actor.global_position.y, from.z)
 return not field.actor.test_move(pose, Vector3(to.x-from.x,0.,to.z-from.z), null, 0.006)

func capsule_path(goal: Vector3) -> Array[Vector3]:
 var from: Vector3 = field.actor.global_position
 if physical_clear(from, goal): return [goal]
 var box: Rect2 = field.camp_layout.bounds()
 var step := .25
 var region := Rect2i(0, 0, ceili(box.size.x/step), ceili(box.size.y/step))
 var offset := box.position + Vector2.ONE * .125
 var grid_feet := func(cell: Vector2i) -> Vector3:
  var pos := offset + Vector2(cell) * step
  return Vector3(pos.x, from.y, pos.y)
 var rounded := Vector2i(((Vector2(from.x,from.z)-offset)/step).round())
 var origin_marker := Vector2i(-100,-100)
 var queue: Array[Vector2i] = []
 var parents := {}
 # Open cells by the current capsule sweep, not a rectangular planner.
 # The original route's 360 physical ticks stay unchanged.
 for dx in [0,-1,1,-2,2]:
  for dz in [0,-1,1,-2,2]:
   var starter := rounded+Vector2i(dx,dz)
   if not region.has_point(starter) or parents.has(starter): continue
   var seed:Vector3 = grid_feet.call(starter)
   if field.field_env.is_inside_camp(seed) and physical_clear(from,seed):
    parents[starter]=origin_marker
    queue.append(starter)
 var index := 0
 var stride_dirs: Array[Vector2i] = [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
 while index < queue.size():
  var cell := queue[index]
  index += 1
  var at:Vector3 = grid_feet.call(cell)
  if (at-goal).slide(Vector3.UP).length() < 0.80 and physical_clear(at,goal):
   var route:Array[Vector3] = [goal]
   var tail:=cell
   while tail != origin_marker:
    route.push_front(grid_feet.call(tail))
    tail = parents[tail]
   return route
  for dir in stride_dirs:
   var next:=cell+dir
   if not region.has_point(next) or parents.has(next): continue
   var end:Vector3 = grid_feet.call(next)
   if not field.field_env.is_inside_camp(end) or not physical_clear(at,end): continue
   parents[next]=cell
   queue.append(next)
 return []

func walk_capsule_legs(goal: Vector3, route: Array[Vector3]) -> bool:
 if route.is_empty():
  var from: Vector3 = field.actor.global_position
  var ways := {}
  for delta: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
   var pose: Transform3D = field.actor.global_transform
   var hit := KinematicCollision3D.new()
   if field.actor.test_move(pose, delta*.35, hit, .006):
    ways[str(delta)] = str(hit.get_collider())
   else:
    ways[str(delta)] = "clear"
  print("CAPSULE_ROUTE no path from ",from," to ",goal,"; local ",ways)
  return false
 var leg := 0
 for tick in 360:
  var feet: Vector3 = field.actor.global_position
  if (feet-goal).slide(Vector3.UP).length() <= .16:
   steer(Vector2.ZERO)
   return true
  # String-pull only when the actual capsule clears the shortcut.
  while leg+1 < route.size() and physical_clear(feet,route[leg+1]): leg += 1
  move_to([route[leg].x,route[leg].z],.08)
  await physics_frame
 steer(Vector2.ZERO)
 return false

func walk_machine_plot(id:String) -> bool:
 var site:Node3D=field.carry.receivers[id]
 var floor=field.settlement_loop.conveyors.network.aisles
 if not floor:
  # A painted edge can have a locally valid parcel trace but no path
  # through the actual colliders from the previous paid plot. Check each
  # authored side without altering the walk budget or moving the pad.
  for direction: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
   var edge: Dictionary = PaidPlotWalk.approach(field, id, site, Rect2(), true, .1, direction)
   if edge.is_empty(): continue
   var route := capsule_path(edge.goal)
   print("PLOT_APPROACH ",id," side=",direction," goal=",edge.goal," nodes=",route.size())
   if not route.is_empty(): return await walk_capsule_legs(edge.goal,route)
  return false
 var goal:=Vector3.INF
 var closest:=INF
 for cell:Vector2i in floor.public_cells:
  var xz:Vector2=floor._at(cell)
  var at:=Vector3(xz.x,0,xz.y)
  if field.Reach.plot_distance(site,at)>.38:continue
  var distance:float=at.distance_squared_to(field.actor.global_position)
  if distance<closest:
   closest=distance
   goal=at
 if not goal.is_finite():return false
 for tick in 1200:
  var feet:Vector3=field.actor.global_position
  if field.inventory.complete(id) or field.Reach.plot_distance(site,feet)<=.40:
   steer(Vector2.ZERO)
   return true
  var next:Vector3=floor.waypoint(feet,goal)
  move_to([next.x,next.z],.045)
  await physics_frame
 steer(Vector2.ZERO)
 return false

func purchase(id: String, should_finish := true) -> void:
 var inv=field.inventory
 var before:Dictionary=inv.paid[id].duplicate()
 var reached:bool
 if id in field.Progress.MACHINES.values():
  reached=await walk_machine_plot(id)
 elif id in ["expansion_2", "storage_stone", "storage_meat"] and field.field_env.is_inside_camp(point_for(id)):
  # The separate west tender needs a route around the storehouse shell.
  # Keep the same physical capsule and 360-tick walk budget.
  var goal := point_for(id)
  reached=await walk_capsule_legs(goal, capsule_path(goal))
 elif id == "orbit_upgrade":
  reached=await touch_plot(point_for(id), .42, field.carry.receivers[id])
 else:
  reached=await touch_plot(point_for(id))
 for i in 100: await physics_frame
 var pos:Vector3=field.actor.global_position
 visits.append({"id":id,"funded":inv.paid[id].duplicate(),"position":[pos.x,pos.z],"before":before,"next":field.next_project,"prompt":field.opening_hud.prompt.text})
 verify("Touch reaches "+id,reached)
 if should_finish:
  verify(id+" completed exactly once",inv.complete(id) and inv.build_order.count(id)==1)
 else:
  verify(id+" partial receipt lands without a free unlock",not inv.complete(id) and inv.paid[id]!=before)

func upgrade_departure() -> Vector3:
 # Leave the painted footprint AND the capsule-adjusted payment reach.
 # The former fixed offsets could leave a cold visit armed incorrectly.
 var mark: Node3D = field.depot.upgrade_mark
 var bounds: Rect2 = field.Reach.approach_bounds(mark)
 var exit_z: float = bounds.position.y - field.Reach.NEAR - float(field.layout.actor_radius) - .45
 return mark.to_global(Vector3(0., 0., exit_z))

func verify_marker(id:String) -> void:
 var inv=field.inventory
 var floor=field.carry.receivers[id]
 var price:Dictionary=inv.remaining(id)
 verify(id+" visibly offers the actual target",floor.is_visible_in_tree() and floor.get_node("Brackets").is_visible_in_tree() and floor.get_node("Gray").is_visible_in_tree())
 if id == "center_hearth": return
 var glyph:Node3D=floor.icon if floor.icon else floor.emblem.get_node_or_null("InlaidPurpose")
 verify(id+" displays its building or equipment glyph",glyph!=null and glyph.is_visible_in_tree())
 verify(id+" offers the correct recipe",floor.title.text==field.Progress.TITLES[id] and price.keys().all(func(kind):return str(field.Progress.units(price[kind]))==floor.price.get_node(NodePath(kind)).text))
 if id in ["storage_stone","storage_meat"]:
  verify(id+" is separate from the actual loading door",floor.global_position.distance_to(field.depot.APRON)>1.8 and not field.depot.on_upgrade_side(field.depot.APRON))

func fresh_partial() -> void:
 var inv=field.inventory
 verify("New profile offers only the hearth",field.next_project=="center_hearth" and not field.depot.apron.visible and not field.depot.upgrade_mark.visible)
 for match_ in [["wood",37],["stone",14],["meat",3]]: supply(match_[0],match_[1])
 field.carry.sync()
 for id in BUILD_ORDER.slice(0,3):
  verify_marker(id)
  await purchase(id)
 verify_marker("storage_stone")
 verify("Starter has one priced upgrade and a separate place to stock",field.depot.house.tier==1 and field.depot.apron.get_node("Gray").visible==false and field.depot.upgrade_mark.visible)
 # Deposit through the real doorway. Since vc26 the starter storehouse stores
 # every resource, so the carried stone is banked here too; the upgrade
 # balances must still stay untouched until the player pays at its own pad.
 await touch_plot(field.depot.SITE+Vector3(0,0,.48),.22)
 for i in 64: await physics_frame
 verify("House loading leaves its upgrade balances available", inv.stored.wood==1 and inv.stored.stone==2 and inv.stored.meat==3 and inv.carried.stone==0 and inv.paid.storage_stone=={"wood":0,"stone":0})
 await touch_plot(field.depot.APRON+Vector3(0,0,-.16),.20)
 var departure := upgrade_departure()
 await walk_capsule_legs(departure, capsule_path(departure))
 await purchase("storage_stone",false)
 verify("Partial payment correctly combines stored timber with carried stone",inv.paid.storage_stone=={"wood":1,"stone":2} and inv.stored.wood==0 and inv.carried.stone==0 and inv.stored.meat==3)
 verify_marker("storage_stone")
 field._persist_world()

# Read the next global objective from ordinary camp floor. Standing on a
# finished workshop or the depot legitimately gives that contextual HUD
# priority. The route is walked and persists; no receipt is granted.
func leave_purchase_context() -> bool:
 for point: Vector3 in [Vector3(-3.35,0.,3.75),Vector3(-4.2,0.,3.4),Vector3(-3.1,0.,1.6)]:
  if not field.field_env.is_inside_camp(point):continue
  if field.depot.at_loading_area(point) or field.depot.at_apron(point):continue
  var route := capsule_path(point)
  if route.is_empty():continue
  if not await walk_capsule_legs(point, route):continue
  for frame in 14: await physics_frame
  return not field.depot.at_loading_area(field.actor.global_position) and not field.depot.at_apron(field.actor.global_position)
 return false

func finish_build() -> void:
 var inv=field.inventory
 verify("Restored partial is the next visible plot",field.next_project=="storage_stone" and field.depot.offer=="storage_stone" and inv.paid.storage_stone=={"wood":1,"stone":2})
 verify_marker("storage_stone")
 for row in [["wood",73],["stone",56],["meat",9]]: supply(row[0],row[1])
 # Accounts created by the previous process intentionally have overlapping
 # fixture sequence IDs; use distinct per-process ID ranges before supplying.
 field.carry.sync()
 for i in 44: await physics_frame
 verify("Cold resume on a plot cannot spend until a new visit",inv.paid.storage_stone=={"wood":1,"stone":2})
 await touch_plot(upgrade_departure())
 await purchase("storage_stone")
 verify_marker("storage_meat")
 verify("Standing on reinforced plot cannot cascade into advanced tier",inv.paid.storage_meat=={"wood":0,"meat":0})
 await touch_plot(upgrade_departure())
 await purchase("storage_meat")
 verify("Completed advanced house retires its upgrade floor",not field.depot.upgrade_mark.is_visible_in_tree() and inv.stored.meat>=0)
 if not field.field_env.is_inside_camp(point_for("expansion_2")):
  await touch_plot(Vector3(-1.86,0,-1.18))
 for id in BUILD_ORDER.slice(5):
  verify_marker(id)
  await purchase(id)
 verify("All nine offers retire with no duplicate purchases",inv.build_order==BUILD_ORDER and field.next_project.is_empty() and field.offer_floors.values().all(func(mark):return not mark.is_visible_in_tree()))
 verify("Later equipment stays locked at Level 1",[field.Progress.GARAGE,"quarry_drill","watchtower"].all(func(id):return not inv.offer_open(id)))
 var before_survivor: int = inv.settlement.survivor_wood
 verify("Touch leaves the contextual purchase area without funding the survivor",await leave_purchase_context() and inv.settlement.survivor_wood==before_survivor and not inv.settlement.survivor_paid)
 print("SURVIVOR_ROUTE live prompt=",field.opening_hud.prompt.text, " feet=",field.actor.global_position," paid=",inv.settlement.survivor_wood)
 verify("Late game directs an unpaid player to the remaining survivor objective",field.opening_hud.prompt.text.contains("80 wood") and field.settlement_loop.works.plot.is_visible_in_tree())
 field._persist_world()

func final_cold() -> void:
 var inv=field.inventory
 verify("Completed world reopens with the same nine receipts",inv.build_order==BUILD_ORDER and field.next_project.is_empty() and not field.offer_floors[field.Progress.GARAGE].is_visible_in_tree() and field.depot.house.tier==3)
 print("SURVIVOR_ROUTE cold prompt=",field.opening_hud.prompt.text, " feet=",field.actor.global_position," paid=",inv.settlement.survivor_wood)
 verify("Late restored profile keeps real unfinished objectives visible",not field.depot.upgrade_mark.visible and field.settlement_loop.works.plot.is_visible_in_tree() and field.opening_hud.prompt.text.contains("80 wood"))
 verify("No new plot until a genuine recipe exists",not field.ready_to_enter_level_2() if field.has_method("ready_to_enter_level_2") else not field.settlement_loop.ready())

func run() -> void:
 field=Scene.instantiate()
 root.add_child(field)
 current_scene=field
 camera=field.camera
 origin=root.get_visible_rect().size*Vector2(.30,.72)
 for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
 field.encounters.remaining=600.0
 await physics_frame
 if "--plot6-start" in OS.get_cmdline_user_args(): await fresh_partial()
 elif "--plot6-resume" in OS.get_cmdline_user_args():
  receipt_id=1000
  await finish_build()
 elif "--plot6-end" in OS.get_cmdline_user_args(): final_cold()
 else: verify("Explicit route phase",false)
 field.set_physics_process(false)
 field.carry.set_physics_process(false)
 await Session.drain_field_audio(self,field)
 field.queue_free()
 for i in 4: await process_frame
 print("PLOT_ROUTE ",JSON.stringify({"checks":checks,"visits":visits}))
 quit(1 if checks.values().has(false) else 0)
