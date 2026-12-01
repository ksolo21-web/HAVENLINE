extends "res://tests/qa_t11_basic_placement.gd"


const FUEL_CUES: Dictionary = {"extract_crude_oil":"pry_fuel","drop_crude_oil":"drop_fuel","deposit_crude_oil":"deposit_fuel","refine_fuel":"deposit_fuel"}
var heard: Array[Dictionary] = []
var observed: Array[Dictionary] = []
var seen_events: Dictionary = {}

func track_cue(id: String, _game_seconds: float, _voice: int) -> void:
 if id in FUEL_CUES.values():
  heard.append({"cue":id,"t":snappedf(field.simulation_time,.001)})

func observe_feedback() -> void:
 for i in range(field.events.size()-1, -1, -1):
  var e: Dictionary = field.events[i]
  if field.simulation_time-float(e.t)>.05:break
  if not FUEL_CUES.has(e.event):continue
  var key: String = "%s/%s" % [e.event,e.t]
  if seen_events.has(key):continue
  seen_events[key] = true
  var label: Label = field.opening_hud.event_caption
  var showing := is_instance_valid(label) and label.is_visible_in_tree()
  observed.append({"id":e.event,"t":e.t,"text":label.text if showing else "","spoken":label.accessibility_name if showing else "","passive":showing and label.mouse_filter==Control.MOUSE_FILTER_IGNORE and label.accessibility_live==AccessibilityServer.LIVE_POLITE})

func transit(target: Vector3, tolerance := .2, limit := 900) -> bool:
 for i in limit:
  if move_to([target.x, target.z], tolerance): return true
  await physics_frame
 steer(Vector2.ZERO)
 print("ROUTE_STUCK at=",field.actor.position," target=",target," hp=",field.player_hp)
 return false

func writer(profile: String) -> void:
 for id in ["center_hearth", "expansion_1", "storage_wood"]: open_site(id)
 var muted := "--feedback-muted" in OS.get_cmdline_user_args()
 var captions := not "--feedback-no-captions" in OS.get_cmdline_user_args()
 field.events.clear()
 field.access.values.captions = captions
 field.sound.set_muted(muted,false)
 field.sound.cue_started.connect(track_cue)
 physics_frame.connect(observe_feedback)
 var book = field.inventory
 var oil = field.fuel_salvage
 var gate: Vector3 = field.gates[1].global_position
 var stock0: int = oil.supply
 var start_time: float = field.simulation_time
 var before: Dictionary = book.paid.duplicate(true)
 verify("only prerequisite sites staged; no oil, fuel, coal, truck, or prior refinery cycle", book.build_order == ["center_hearth","expansion_1","storage_wood"] and book.carried.crude_oil==0 and book.stored.crude_oil==0 and book.stored.fuel==0 and book.stored.coal==0 and book.settlement.refinery.batches==0 and not field.snow_truck.owned())
 var interior := gate + Vector3(-1.25,0,0)
 var exterior := gate + Vector3(2.3,0,0)
 var reached_well := true
 var returned_with_cargo := true
 var gathered := true
 var per_trip: Array = []
 var approach_time := 0.0
 for trip in 3:
  var trip_start: float = field.simulation_time
  var outward: Array = [Vector3(6,0,6.6),Vector3(10.0,0,5.7),exterior] if trip==0 else [Vector3(-3.05,0,1.50),Vector3(.6,0,1.65),Vector3(2.8,0,1.15),interior,exterior]
  outward.append_array([Vector3(11.45,0,-3.8),Vector3(13.15,0,-8.4),oil.SITE+Vector3(0,0,1.25)])
  for target: Vector3 in outward:
   if not await transit(target,.13,600):
    verify("outbound trip %d joystick waypoints reached" % trip,false)
    return
  reached_well = reached_well and not field.snow_truck.mounted and not field.field_env.is_inside_camp(field.actor.position)
  if trip==0: approach_time=field.simulation_time-start_time
  for i in 540:
   await physics_frame
   if book.carried.crude_oil>0: break
  print("OIL trip=",trip," stock=",oil.supply," selected=",field.context.selected()," carried=",book.carried.crude_oil," hp=",field.player_hp)
  gathered = gathered and oil.supply==stock0-trip-1 and book.carried.crude_oil==1 and book.stored.fuel==trip
  if not gathered:
   verify("trip %d native pry and physical pickup" % trip,false)
   return
  for target: Vector3 in [Vector3(13.15,0,-8.4),Vector3(11.45,0,-3.8),exterior,interior]:
   if not await transit(target,.18,600):
    verify("return trip %d joystick waypoints reached" % trip,false)
    return
  returned_with_cargo = returned_with_cargo and field.field_env.is_inside_camp(field.actor.position) and book.carried.crude_oil==1
  for target: Vector3 in [Vector3(2.8,0,1.15),Vector3(0.6,0,1.65),Vector3(-3.05,0,1.50),field.depot.APRON]:
   if not await transit(target,.18,600):
    verify("return trip %d depot waypoints reached" % trip,false)
    return
  for i in 600:
   await physics_frame
   if book.carried.crude_oil==0 and book.stored.crude_oil==0 and book.stored.fuel==trip+1: break
  if book.stored.fuel!=trip+1:
   verify("trip %d refined once" % trip,false)
   return
  per_trip.append(snappedf(field.simulation_time-trip_start,.001))
 verify("all three touch routes reached the actual oil well on foot",reached_well)
 verify("all three trips returned through the east gate carrying actual crude",returned_with_cargo)
 verify("native pry reduced oil well stock and player picked up each physical crude",gathered)
 var units: int=stock0-oil.supply
 var crude_ids: Array = book.collected.keys().filter(func(k): return book.collected[k]=="crude_oil")
 verify("real storehouse refined every extracted drum before truck ownership and with zero coal",units==3 and book.carried.crude_oil==0 and book.stored.crude_oil==0 and book.stored.fuel==units and book.stored.coal==0 and book.settlement.refinery.batches==units and not field.snow_truck.owned())
 verify("crude ids came from actual world drops and no extra plot purchase",crude_ids.size()==units and crude_ids.all(func(k):return String(k).begins_with("crude_oil-")) and book.paid==before)
 var recorded: Array = field.events.filter(func(e): return e.event in ["extract_crude_oil","drop_crude_oil","deposit_crude_oil","refine_fuel"])
 var expected := {"extract_crude_oil":3,"drop_crude_oil":3,"deposit_crude_oil":3,"refine_fuel":3}
 var seen := {"extract_crude_oil":0,"drop_crude_oil":0,"deposit_crude_oil":0,"refine_fuel":0}
 var ordered := true
 for row: Dictionary in recorded:
  seen[row.event] += 1
  ordered = ordered and seen.extract_crude_oil>=seen.drop_crude_oil and seen.drop_crude_oil>=seen.deposit_crude_oil and seen.deposit_crude_oil>=seen.refine_fuel
 verify("three exact extraction, landing, deposit, and refinery events in causal order",seen==expected and ordered)
 var refinery_ids: Array = book.collected.keys().filter(func(k): return book.collected[k]=="fuel")
 var exact_ids: Array = [1,2,3].map(func(n): return book.Settlement.REFINERY_TOKEN+str(n))
 verify("the native ledger records one distinct fuel output per drum", refinery_ids.size()==3 and exact_ids.all(func(id):return refinery_ids.has(id)))
 field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
 verify("native journal committed without failure",not field.persist_blocked and field.last_good.stored.fuel==units)
 report={"fuel":units,"oil_stock":oil.supply,"crude_ids":crude_ids,"return_position":str(field.actor.position),"final_hp":field.player_hp,"approach_seconds":snappedf(approach_time,.001),"route_and_refine_seconds":snappedf(field.simulation_time-start_time,.001),"events":recorded,"fuel_ids":refinery_ids,"trip_seconds":per_trip}
 physics_frame.disconnect(observe_feedback)
 var expected_caption: Dictionary = field.access.CAPTIONS
 var non_drop := observed.filter(func(e):return e.id!="drop_crude_oil")
 verify("captions: all oil events sampled before their displays expire",observed.size()==12 and non_drop.size()==9)
 verify("caption setting: every extraction, crude delivery and refinery completion uses the distinct text and live region, or is hidden when disabled",non_drop.all(func(e):return (e.text==expected_caption[e.id] and e.spoken==e.text and e.passive) if captions else e.text.is_empty()))
 verify("audio setting: each unmuted oil action starts its expected cue on the same simulation tick; mute starts none",heard.is_empty() if muted else (heard.size()==12 and observed.all(func(e):return heard.any(func(c):return c.cue==FUEL_CUES[e.id] and absf(c.t-e.t)<.002))))
 report["feedback"]={"muted":muted,"captions":captions,"labels":observed,"cue_starts":heard}
 var witness:=FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
 witness.store_string(JSON.stringify(report))
 witness.close()

func placement_cold(profile: String) -> void:
 var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
 var book=field.inventory
 verify("fresh process restores refined fuel, its exact batch count, and depleted oil well",not field.persist_blocked and book.stored.fuel==int(saved.fuel) and book.settlement.refinery.batches==int(saved.fuel) and field.fuel_salvage.supply == int(saved.oil_stock))
 verify("fresh process preserves all actual crude receipts and zero residual crude/coal",saved.crude_ids.all(func(id):return book.collected.get(id)=="crude_oil") and book.stored.crude_oil==0 and book.carried.crude_oil==0 and book.stored.coal==0 and not field.snow_truck.owned())
 verify("all three refined receipts retained with no phantom fourth output", saved.fuel_ids.size()==3 and saved.fuel_ids.all(func(id):return book.collected.get(id)=="fuel") and not book.collected.has(book.Settlement.REFINERY_TOKEN+"4"))
 report=saved
