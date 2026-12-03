extends SceneTree
var field
var checks:={}
var results:={}
var receipt_t:=0
var save_done_t:=0
var buy_done_t:=0
func _initialize():
 if not preload("res://opening_save.gd").new().configure(OS.get_cmdline_user_args()):quit(4);return
 run.call_deferred()
func _fund(id:String) -> bool:
    for kind in field.inventory.remaining(id):
        var due: int = field.inventory.remaining(id)[kind]
        if kind in field.inventory.KINDS:
            for index in due:
                field.inventory.collect("%s-%s-fixture-%d"%[id,kind,index],kind)
            if not field.inventory.payment(id,kind,false,due):return false
        else:
            var raw := "wood" if kind=="planks" else "stone"
            field.inventory.settlement["processed_"+raw] += due
            for index in due:
                var token := "%s-%s-fixture-%d"%[id,kind,index]
                field.inventory.collected[token] = raw
            field.inventory.settlement.hand_products[kind] += due
            if not field.inventory.payment(id,kind,false,due):return false
    field._inventory_changed()
    if field.persist_blocked: return false
    field._finish_purchase(id)
    return field.inventory.complete(id)


func bench(id:String):
 var reserved:=""
 var needs:Dictionary=field.inventory.remaining(id)
 for kind:String in needs:
  var count:int=needs[kind]
  for i in count:
   field.inventory.collect("prefund-"+id+kind+str(i),kind)
  if reserved.is_empty():
   reserved=kind
   count-=1
  if count and not field.inventory.payment(id,kind,false,count):return false
 field._inventory_changed()
 var mark:Node3D=field.carry.receivers[id]
 field.actor.position=mark.global_position+Vector3(0,0,.12)
 field.carry.sync(true)
 field.carry.stop_visit(field.carry.visit_target)
 field.carry.visit(id)
 var ticks:=0
 while ticks<90 and not field.inventory.complete(id):
  var start:=Time.get_ticks_usec()
  save_done_t=0;buy_done_t=0
  field.carry.visit(id)
  field.carry.advance(1./60.)
  var landed:=Time.get_ticks_usec()
  if field.inventory.complete(id):
   var con=field.settlement_loop.conveyors
   var nav_before=con.network.aisles
   con.advance(0.)
   var nav_done:=Time.get_ticks_usec()
   field._physics_process(1./60.)
   var finish:=Time.get_ticks_usec()
   var disk=field.Inventory.new();disk.configure(field.Progress.offers())
   var persisted:bool=field.field_save.load_into(disk)==OK and disk.complete(id)
   results[id]={"landing_us":landed-start,"landing_through_save_and_hud_us":save_done_t-start,"completed_event_us":buy_done_t-save_done_t,"conveyor_tick_us":nav_done-landed,"remaining_world_tick_us":finish-nav_done,"total_us":finish-start,"aisles_replaced":con.network.aisles!=nav_before,"disk_complete":persisted}
   if con.network.aisles:
    var aisle=con.network.aisles
    var blocked=[]
    for y in aisle.grid.region.size.y:
     for x in aisle.grid.region.size.x:
      if aisle.grid.is_point_solid(Vector2i(x,y)):blocked.append(Vector2i(x,y))
    var sorted_services=aisle.services.duplicate()
    sorted_services.sort()
    print("GEOMETRY ",id," ",[hash(var_to_bytes(con.network.routes)), hash(var_to_bytes(blocked)), hash(var_to_bytes(aisle.public_cells.keys())),hash(var_to_bytes(sorted_services))])
   print("PURCHASE_SAMPLE ",id," ",JSON.stringify(results[id]))
   return persisted
  ticks+=1
 print("FAIL_PAYMENT ",id," ",field.inventory.remaining(id)," ",field.carry.flights.size()," ",field.actor.position," ",field.persist_blocked)
 return false
func run():
 if OS.has_environment("T10_OVERLAY"):print("loaded overlay ",ProjectSettings.load_resource_pack(OS.get_environment("T10_OVERLAY")))
 field=load("res://field_opening.tscn").instantiate()
 root.add_child(field)
 for i in 5:await physics_frame
 print("FIRST_PLAYABLE_US ", Time.get_ticks_usec())
 for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:
  if not _fund(id):quit(5);return
  if id=="center_hearth":
   for i in 14:await physics_frame
 field.set_physics_process(false);field.carry.set_physics_process(false)
 field.carry.inventory_changed.connect(func():save_done_t=Time.get_ticks_usec())
 field.carry.purchase_completed.connect(func(_id):buy_done_t=Time.get_ticks_usec())
 for id in ["camp_cooker","meal_conveyor","saw_bench","quarry_drill","snow_garage","snow_truck"]:
  if id=="meal_conveyor" and OS.has_environment("CUSTOM_DOCK"):
   var home:Vector2=field.camp_layout.center("camp_cooker")
   var moved:=false
   for delta in [Vector2(0,0.50),Vector2(0,-0.5),Vector2(0.75,0),Vector2(-0.75,0)]:
    if field.camp_layout.relocate("camp_cooker",home+delta):
     moved=true
     print("MOVED_COOKER ",home," ",field.camp_layout.center("camp_cooker"))
     break
   if not moved: print("FAILED_CUSTOM");quit(9);return
  if not bench(id):quit(6);return
 field.sound.stop_playback()
 print("FINAL_PAYMENTS ",JSON.stringify(results))
 field.queue_free()
 for i in 5:await process_frame
 quit()
