# Desktop test only: normal scene physics and scheduler; scripted approach position.
# Run with tools/havenline/w1camp/run_storage_interruption.py in disposable profiles.
extends "res://tests/qa_storage_stream.gd"

const Save = preload("res://field_save.gd")
const TYPES := ["wood", "stone", "meat"]
const AMOUNTS := {"wood": 17, "stone": 17, "meat": 18}
func _same(a: Dictionary, b: Dictionary) -> bool:
 for k in TYPES:
  if int(a[k]) != int(b[k]): return false
 return true
func _units(data: Dictionary) -> int:
 var total := 0
 for k in TYPES: total += int(data[k])
 return total
func _conserved(stored: Dictionary, carried: Dictionary) -> bool:
 for k in TYPES:
  if int(stored[k]) + int(carried[k]) != AMOUNTS[k]: return false
 return true
func _split(stage: String) -> void:
 print("BULK ", stage, " ", JSON.stringify({"stored":field.inventory.stored,"carried":field.inventory.carried,"flights":field.carry.flights.size(),"revision":field.field_save.revision}))
func _quit_safe() -> void:
 field.set_physics_process(false)
 field.carry.set_physics_process(false)
 await Session.drain_field_audio(self,field)
 field.queue_free()
 for i in 4: await process_frame
 print("BULK VERDICT ", JSON.stringify(checks))
 quit(1 if checks.values().has(false) else 0)
func run() -> void:
 var mode := OS.get_environment("BULK_PHASE")
 var args := OS.get_cmdline_user_args()
 var guard := Save.new()
 if mode not in ["seed", "pause", "kill", "reopen_pause", "reopen_kill", "verify_pause", "verify_kill"] or args.size() != 1 or not guard.requested(args) or not guard.configure(args):
  printerr("Requires one valid disposable profile and an explicit test phase.")
  quit(2)
  return
 if mode == "seed" and not WorkshopProfile.install_legacy_start(args,PAID_WORKSHOPS):
  quit(2)
  return
 field = Scene.instantiate()
 root.add_child(field)
 await physics_frame
 var inv = field.inventory
 if field.persist_blocked or not field.persist_requested:
  printerr("Disposable save could not open.")
  quit(2)
  return
 verify("disposable save open",not field.persist_blocked and field.persist_requested)
 if mode == "seed":
  field.actor.global_position=Vector3(0,0,4)
  for k in TYPES: supply(k, AMOUNTS[k])
  field.carry.sync()
  field._persist_world()
  field.flush_saves()
  verify("seed all in hand", _same(inv.carried, AMOUNTS) and _units(inv.stored)==0)
  _split("SEEDED")
  await _quit_safe()
  return
 if mode.begins_with("verify_"):
  verify("second cold launch restores every stored type",_same(inv.stored,AMOUNTS))
  verify("second cold launch has empty carried stock and no flights",_units(inv.carried)==0 and field.carry.flights.is_empty())
  # Move away and re-enter the real transfer apron; no source remains to replay.
  field.actor.global_position=Vector3(0,0,4)
  for i in 12: await physics_frame
  verify("scripted actor is outside loading area",not field.depot.at_loading_area(field.actor.global_position))
  field.actor.global_position=field.depot.apron.global_position
  for i in 90: await physics_frame
  verify("scripted actor returned to loading area",field.depot.at_loading_area(field.actor.global_position))
  verify("no deposit event replayed",not field.events.any(func(e: Dictionary): return str(e.get("event","")).begins_with("deposit_")))
  verify("re-entry cannot restart completed transfer",_same(inv.stored,AMOUNTS) and _units(inv.carried)==0 and field.carry.flights.is_empty())
  field.flush_saves()
  verify("no new resource balance on flush",not field.persist_blocked and _same(inv.stored,AMOUNTS) and _units(inv.carried)==0)
  _split("SECOND_COLD")
  await _quit_safe()
  return
 if mode.begins_with("reopen_"):
  var expected_value: Variant = JSON.parse_string(OS.get_environment("BULK_EXPECT_STORED"))
  if not expected_value is Dictionary:
   printerr("Missing expected saved stock.")
   quit(2)
   return
  var expected_stored: Dictionary = expected_value
  if TYPES.any(func(kind: String): return not expected_stored.has(kind)):
   printerr("Expected saved stock must include every test type.")
   quit(2)
   return
  verify("written split recovered exactly",_same(inv.stored,expected_stored) and _conserved(inv.stored,inv.carried))
  _split("REOPEN")
  field.actor.global_position=field.depot.apron.global_position
  for i in 130:
   await physics_frame
   if _same(inv.stored, AMOUNTS): break
  verify("finishes every type once",_same(inv.stored,AMOUNTS) and _units(inv.carried)==0)
  for i in 40: await physics_frame
  field.flush_saves()
  verify("idle repeat cannot duplicate",not field.persist_blocked and _same(inv.stored,AMOUNTS) and _units(inv.carried)==0)
  _split("FINISHED")
  await _quit_safe()
  return
 verify("starts with same saved batch", _same(inv.carried,AMOUNTS) and _units(inv.stored)==0)
 var base_revision: String = field.field_save.revision
 field.actor.global_position=field.depot.apron.global_position
 for i in 110:
  await physics_frame
  if _units(inv.stored) > 0: break
 verify("first landing while further pieces are still in flight", _units(inv.stored)>0 and _units(inv.carried)>0 and field._transfer_in_flight())
 verify("typed quantities present before interruption",_conserved(inv.stored,inv.carried))
 verify("normal running has not committed first landing", field.is_physics_processing() and field.field_save.revision==base_revision)
 _split("INTERRUPT")
 if mode == "pause":
  field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
  verify("pause synchronously publishes a new revision", field.field_save.revision != base_revision and not field.persist_blocked)
  _split("PAUSED")
 print("BULK VERDICT ", JSON.stringify(checks))
 print("BULK CUT READY")
 # No SceneTree close request or subsequent frame before termination.
 OS.delay_msec(15000)
 quit(3)
