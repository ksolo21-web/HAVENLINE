extends "res://tests/qa_storage_stream.gd"

func reach_tier(want:int) -> void:
 var d=field.depot
 var inv=field.inventory
 var id:String=field.Progress.STORAGE[want-1]
 var pad:Vector3=(d.apron if want==1 else d.upgrade_mark).global_position
 var offer:Dictionary=inv.remaining(id)
 for kind:String in offer:supply(kind,offer[kind])
 field.carry.sync()
 if not await walk_to(pad):print("approach ended at ",field.actor.global_position)
 steer(Vector2.ZERO)
 for i in 190:
  if inv.complete(id):break
  await physics_frame
 verify("%s paid once at runtime display tier %d"%[id,want],inv.complete(id) and inv.build_order.count(id)==1 and d.house.tier==want)
 measurements[id]={"paid":inv.paid[id],"tier":d.house.tier,"node":d.house.name,"path":str(field.actor.global_position),"position":str(pad)}
 if want<3:
  await walk_to(Vector3(-2.18,0.,3.20))
  print("DEPART ",id," ",field.actor.global_position," distance=",field.Reach.plot_distance(d.upgrade_mark,field.actor.global_position)," visit=",d.visit)
  steer(Vector2.ZERO)
  for i in 12:await physics_frame

func run() -> void:
 field=Scene.instantiate()
 root.add_child(field)
 camera=field.camera
 await physics_frame
 if "--cold" in OS.get_cmdline_user_args():
  var inv=field.inventory
  verify("Cold restore retains advanced house and three exact paid tier IDs",field.depot.house.tier==3 and field.Progress.STORAGE.all(func(id):return inv.complete(id) and inv.build_order.count(id)==1))
  verify("Cold restore keeps paid stone and meat bins, and hides final upgrade pad",field.depot.bins.stone.visible and field.depot.bins.meat.visible and not field.depot.upgrade_mark.visible)
 else:
  for id in ["center_hearth","expansion_1"]:open_site(id)
  field.actor.position=Vector3(-2.60,0.,.65)
  for tier in [1,2,3]:await reach_tier(tier)
  verify("No final upgrade or next camp extension before all storage tiers",not field.depot.upgrade_mark.visible and field.inventory.offer_open("expansion_2"))
  field._persist_world()
 print("T11_TIER_CATALOGUE ",JSON.stringify({"checks":checks,"measurements":measurements}))
 field.set_physics_process(false)
 field.carry.set_physics_process(false)
 await Session.drain_field_audio(self,field)
 field.queue_free()
 for i in 4:await process_frame
 quit(1 if checks.values().has(false) else 0)
