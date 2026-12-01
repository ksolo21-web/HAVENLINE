extends "res://tests/qa_t11_basic_placement.gd"

const RAW := {"wood":"planks","stone":"blocks"}

func counts() -> Dictionary:
 var inv=field.inventory
 var j:Dictionary=inv.settlement
 return {"stored":{"planks":j.product_store.planks,"blocks":j.product_store.blocks},"hand":j.hand_products.duplicate(),"hoppers":j.hoppers.duplicate(),"processed":[j.processed_wood,j.processed_stone],"carried":[inv.carried.wood,inv.carried.stone]}

func writer(profile: String) -> void:
 var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("W1_ENTRY_DATA")))
 var l4:Dictionary=data.levels[3]
 var expected:Dictionary={}
 for product:String in RAW.values():
  expected[product]=int(l4.bill_bundles[product])
 verify("exact draft L4 asks for two of each product, one per work order",l4.local_level==4 and expected=={"planks":2,"blocks":2} and l4.items.slice(0,2).all(func(item):return item.bill.planks==1 and item.bill.blocks==1))
 for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench","watchtower","quarry_drill"]:open_site(id)
 var inv=field.inventory
 var j:Dictionary=inv.settlement
 var initial:=counts()
 var supply_id:String=field.Progress.SUPPLY_LINE
 verify("both prior machines are paid and no automation or finished stock is staged",inv.is_machine_owned("wood") and inv.is_machine_owned("stone") and not inv.complete(supply_id) and initial.stored=={"planks":0,"blocks":0} and initial.hand==initial.stored and initial.processed==[0,0])
 var purchase_order:Array=inv.build_order.duplicate()
 var visited:Array=[]
 for raw:String in RAW:
  var product:String=RAW[raw]
  supply(raw,expected[product])
  field.carry.sync()
  # Position outside the hopper approach to isolate the final native input.
  var at:Vector3=field.processors.apron_position(raw)
  field.actor.global_position=at+Vector3.BACK*.85
  field.previous_dry_position=field.actor.global_position
  field.actor.velocity=Vector3.ZERO
  var entered:=false
  for i in 110:
   if field.settlement_loop.works.machine_distance(raw,field.actor.global_position)<=.55:
    entered=true
    break
   move_to([at.x,at.z],.07)
   await physics_frame
  steer(Vector2.ZERO)
  var began:float=field.simulation_time
  for i in 720:
   if j.hand_products[product]==expected[product] or field.persist_blocked:break
   await physics_frame
  verify(raw+" feeds the native machine and collects exact finished quantity via proximity",entered and inv.carried[raw]==0 and j.hoppers[raw]==0 and j["processed_"+raw]==expected[product] and j.hand_products[product]==expected[product] and j.product_store[product]==0 and not field.persist_blocked)
  visited.append({"resource":raw,"seconds":snappedf(field.simulation_time-began,.001),"position":str(field.actor.global_position),"counts":counts()})
  if checks.values().has(false):break
 var at:Vector3=field.depot.APRON
 field.actor.global_position=at+Vector3.BACK*1.55
 field.previous_dry_position=field.actor.global_position
 field.actor.velocity=Vector3.ZERO
 for i in 150:
  if j.product_store.planks==2 and j.product_store.blocks==2:break
  move_to([at.x,at.z],.10)
  await physics_frame
 steer(Vector2.ZERO)
 for i in 75:await physics_frame
 field.flush_saves()
 verify("native loading square banks both products exactly, no extra purchases",j.product_store.planks==2 and j.product_store.blocks==2 and j.hand_products.planks==0 and j.hand_products.blocks==0 and inv.build_order==purchase_order and not field.persist_blocked)
 report={"initial":initial,"draft":expected,"visits":visited,"final":counts(),"sha":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}

func placement_cold(profile: String) -> void:
 var inv=field.inventory
 var first:=counts()
 verify("new process restores exact two planks and two blocks",not field.persist_blocked and first.stored=={"planks":2,"blocks":2} and first.hand=={"planks":0,"blocks":0} and first.processed==[2,2] and first.carried==[0,0])
 report={"cold":first,"sha":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}
