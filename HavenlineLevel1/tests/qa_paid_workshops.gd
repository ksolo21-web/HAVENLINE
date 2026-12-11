extends "res://tests/field_route.gd"

const Store = preload("res://field_save.gd")
const Progress = preload("res://field_progression.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const PlotWalk = preload("res://tests/support/paid_plot_walk.gd")
var checks := {}
var events_paid := {}
var frame_index := 0
var budget := 0
var capture_dir := OS.get_environment("MACHINE_QA_VIEWS")

func check(title: String, value: bool) -> void:
 checks[title] = value
 if not value:push_error(title)

func shot(label: String) -> void:
 if capture_dir.is_empty():return
 await process_frame
 RenderingServer.force_draw(false)
 root.get_texture().get_image().save_jpg(capture_dir.path_join(label+".jpg"),.93)

func tick_once() -> void:
 await physics_frame
 frame_index += 1

func walk_into_plot(kind: String, id: String) -> void:
 var plot: Node3D = field.offer_floors[id]
 var box:Rect2 = field.lakeshore._footprint(field.layout.actor_radius) if kind=="meat" else field.processors._rect(kind,field.layout.actor_radius)
 var path := {"start":plot.global_position+Vector3.BACK*2.2,"goal":plot.global_position}
 if kind=="stone":
  var route:=PlotWalk.approach(field, id, plot, box)
  check(kind+" has an unobstructed approach outside the final solid",not route.is_empty())
  if route.is_empty(): return
  path=route
 var destination:Vector3 = path.goal
 # Start outside payment reach and walk into it by screen touch.
 field.actor.position = path.start
 field.actor.velocity = Vector3.ZERO
 field.previous_dry_position = field.actor.position
 field.camera.position=field.actor.position+Vector3(7,11,11)
 for i in 7: await tick_once()
 check(kind+" priced plot visible before touch",plot.is_visible_in_tree())
 var before:Dictionary=field.inventory.paid[id].duplicate()
 var spent := false
 var sampling := OS.get_environment("MACHINE_QA_MOVIE") == "1" and kind == "meat"
 var captured := 0
 if sampling: await shot("sequence-%03d" % captured)
 for i in 180:
  if field.inventory.complete(id):break
  if field.Reach.plot_distance(plot,field.actor.position)<=.4:
   steer(Vector2.ZERO)
  else:
   move_to([destination.x,destination.z],.08)
  await tick_once()
  if sampling and (not field.carry.flights.is_empty() or spent) and i%4==0:
   captured+=1
   await shot("sequence-%03d" % captured)
  if not spent and field.inventory.paid[id]!=before:
   spent=true
   await shot(kind+"-spending")
 steer(Vector2.ZERO)
 if not field.inventory.complete(id):print("Unpaid ",id," here=",field.actor.position," goal=",destination," due=",field.inventory.remaining(id)," context=",field.context.descriptor)
 check(kind+" final receipt paid on nearby edge",field.inventory.complete(id) and not field.persist_blocked)
 check(kind+" buyer outside final solid on purchase frame",not box.has_point(Vector2(field.actor.position.x,field.actor.position.z)))
 events_paid[kind]={"elapsed_frames":frame_index,"landed":field.inventory.paid[id].duplicate(),"actor":pt(field.actor.position)}
 for i in 25:
  await tick_once()
  if sampling and i%4 == 0:
   captured+=1
   await shot("sequence-%03d" % captured)
 await shot(kind+"-owned")
 field.set_zoom_ratio(2)
 for i in 8:await tick_once()
 await shot(kind+"-pinch")
 field.set_zoom_ratio(1)
 var start:Vector3=field.actor.position
 var aisle:Vector3=Vector3((1.35 if kind=="wood" else start.x),0.,-4.9)
 if kind=="wood":aisle.z=-5.58
 if kind=="stone":aisle=path.start
 for i in 30:
  var next:Vector3=field.camp_layout.next_waypoint(field.actor.position,aisle,field.layout.actor_radius) if kind=="stone" else aisle
  move_to([next.x,next.z],.15)
  await tick_once()
  if start.distance_to(field.actor.position)>.55:break
 steer(Vector2.ZERO)
 check(kind+" buyer can leave following construction", start.distance_to(field.actor.position)>.32 and not box.has_point(Vector2(field.actor.position.x,field.actor.position.z)))

func fund_current_receipt(id: String, receipt_prefix: String, use_shelf := true) -> void:
 var book=field.inventory
 for item:String in book.remaining(id):
  var missing:=maxi(0,book.remaining(id)[item]-book.carried[item]-(book.stored[item] if use_shelf else 0))
  for i in missing:
   book.collect("play-"+receipt_prefix+item+str(i),item)
   if use_shelf and i%2==0:book.deposit(item)
 field.carry.sync()

func earn_east_wing(quarry: String) -> void:
 var id: String = field.CampCatalog.PLOT_RECEIPTS[2]
 var mark: Node3D = field.offer_floors[id]
 check("quarry is not offered before the paid East wing",not field.inventory.offer_open(quarry) and not field.offer_floors[quarry].visible)
 var path := PlotWalk.approach(field, id, mark, Rect2(), true, .19)
 check("East wing has a public payment approach",not path.is_empty())
 if path.is_empty(): return
 field.actor.position = path.start
 field.actor.velocity = Vector3.ZERO
 field.previous_dry_position = field.actor.position
 field.camera.position = field.actor.position + Vector3(7,11,11)
 # This pad is outside the palisade; a warehouse flight cannot cross it.
 fund_current_receipt(id,"east-wing",false)
 for i in 7:await tick_once()
 var goal:Vector3 = path.goal
 # 75 bundles at the unchanged 4-frame transfer cadence need over 300 frames.
 for i in range(75 * 4 + 120):
  if field.inventory.complete(id):break
  if field.Reach.plot_distance(mark,field.actor.position)<=.4 and field.field_env.travel_clear(field.actor.position,mark.global_position,.19):steer(Vector2.ZERO)
  else:move_to([goal.x,goal.z],.08)
  await tick_once()
 steer(Vector2.ZERO)
 check("East wing paid through actual plot",field.inventory.complete(id) and not field.persist_blocked)
 # Let the real chains/floor ceremony and its offer refresh finish.
 for i in 120:
  if field.field_env.camp_layout_level==2 and not field.showing_plot and field.offer_floors[quarry].visible:break
  await tick_once()
 check("Paid East wing exposes the quarry",field.field_env.camp_layout_level==2 and field.inventory.offer_open(quarry) and field.offer_floors[quarry].visible)

func verify_edges(kind:String) -> void:
 var box:Rect2=field.lakeshore._footprint(0.) if kind=="meat" else field.processors._rect(kind,0.)
 var center:=box.get_center()
 for side:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
  var middle:=center+side*(box.size*.5)
  for d in [.51,1.10]:
   var p:=middle+side*float(d)
   var at:=Vector3(p.x,0,p.y)
   var usable:bool=field.lakeshore.at_cooker(at) if kind=="meat" else field.processors.at_station(at)==kind
   check(kind+" "+str(side)+" approach "+str(d),usable==(d<1.))

func run()->void:
 var args:=OS.get_cmdline_user_args()
 var store:=Store.new()
 if not store.requested(args) or not store.configure(args):quit(2);return
 var path:=store.directory.path_join(Store.PRIMARY)
 if "--machine-reopen" not in args and not FileAccess.file_exists(path):
  # V6 handoff from Docs/QA/Field-Actions-2026-11-26/Verification/Completion/Completion-results.json.
  # The fixture moves one earned log from the pack to the partially worked hopper.
  if DirAccess.copy_absolute("res://tests/fixtures/paid_workshops_queue_v6.json",path)!=OK:quit(2);return
 if not preload("res://tests/qa_workshop_profile.gd").prepare(args):quit(2);return
 field=load("res://field_opening.tscn").instantiate()
 root.add_child(field)
 camera=field.camera
 origin=root.get_visible_rect().size*Vector2(.30,.72)
 var book=field.inventory
 check("baseline save reopened",not field.persist_blocked)
 if "--machine-reopen" in OS.get_cmdline_user_args():
  check("all three individual purchases survived cold launch",field.processors.available and field.lakeshore.available and book.is_machine_owned("wood") and book.is_machine_owned("stone"))
  check("original pending wood ran after purchase only",book.settlement.hoppers.wood==0 and book.settlement.processed_wood==2)
  check("prior output stock preserved",book.settlement.processed_stone==1 and book.settlement.cooked>=1)
 else:
  check("eight expansion receipts restore without machines",book.settlement.level==2 and book.build_order.size()==8 and not field.lakeshore.available and not field.processors.available)
  check("no collider or loading receipt before any station purchase",field.processors.guards.wood.collision_layer==0 and field.processors.guards.stone.collision_layer==0 and field.lakeshore.guard.collision_layer==0 and not field.lakeshore.at_cooker(field.lakeshore.APRON))
  for i in 110:await tick_once()
  check("v6 queue, prior work and cooked stock held intact before purchase",book.settlement.hoppers.wood==1 and is_equal_approx(book.settlement.work_seconds.wood,.42) and book.settlement.processed_wood==1 and book.settlement.cooked==1 and book.settlement.processed_stone==1)
  for kind:String in ["meat","wood","stone"]:
   var id:String=Progress.MACHINES[kind]
   var machine:Node3D=field.lakeshore.cooker if kind=="meat" else field.processors.machines[kind]
   check("future "+kind+" model absent",not machine.is_visible_in_tree())
   if kind=="stone" and book.quarry_requires_east_wing():await earn_east_wing(id)
   # Only stage the materials for the current offer; the transfer and save
   # receipts still come from the actual on-foot purchase.
   fund_current_receipt(id,kind)
   await walk_into_plot(kind,id)
   check(kind+" model and collision earned",machine.is_visible_in_tree() and (field.lakeshore.guard.collision_layer==1 if kind=="meat" else field.processors.guards[kind].collision_layer==1))
   verify_edges(kind)
  field.actor.position=Vector3(2,0,1)
  field.actor.velocity=Vector3.ZERO
  for i in 120:await tick_once()
  check("all production receipts conserved without remote forged grants",book.settlement.processed_wood==2 and book.settlement.processed_stone==1 and book.settlement.cooked>=1)
  field._persist_world()
 check("valid paid state",not field.persist_blocked)
 print("MACHINE_QA ",JSON.stringify({"checks":checks,"visits":events_paid}))
 field.set_physics_process(false)
 field.carry.set_physics_process(false)
 await Session.drain_field_audio(self,field);field.queue_free()
 for i in 5:await process_frame
 quit(1 if false in checks.values() else 0)
