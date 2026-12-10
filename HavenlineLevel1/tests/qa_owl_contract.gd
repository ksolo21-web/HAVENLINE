extends "res://tests/field_route.gd"
## Archived partial and owned owl receipts survive a cold load. The former
## purchase site cannot take remaining tender.
const Session=preload("res://tests/lifecycle_test_profile.gd")
const Save=preload("res://field_save.gd")
const Crew=preload("res://field_crew.gd")
const SELF="res://tests/qa_owl_contract.gd"
var checks:Dictionary={}

func check(label:String, ok:bool)->void:
 checks[label]=ok
 if not ok:push_error(label)

func archived_cash(state:Dictionary)->Dictionary:
 var stored:Dictionary=Save.Inventory.EMPTY.duplicate()
 var carried:Dictionary=Save.Inventory.EMPTY.duplicate()
 for kind in Save.Inventory.KINDS:
  stored[kind]=int(state.stored.get(kind,0))
  carried[kind]=int(state.carried.get(kind,0))
 return {"collected":state.collected.size(),"stored":stored,"carried":carried,"worker_meal":state.settlement.worker_meal,"served":state.settlement.served,"owl_hits":state.settlement.owl_hits}

func run()->void:
 var args:=OS.get_cmdline_user_args()
 var phase:=args[-1] if not args.is_empty() else ""
 if phase not in ["partial","reopen","owned","legacy"]:
  var path=Session.make_directory()
  var code=0
  for step in ["partial","reopen","owned"]:
   if code==0:code=Session.child(SELF,path,step)
  Session.remove_owned(path)
  path=Session.make_directory()
  if code==0:
   code=DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/legacy_rescued_worker.json"),path.path_join(Save.PRIMARY))
   if code==0:code=Session.child(SELF,path,"legacy")
  Session.remove_owned(path)
  quit(code);return
 if not Save.Profile.new().configure(args):quit(2);return
 if phase=="partial" and not preload("res://tests/qa_workshop_profile.gd").install_legacy_start(args,[]):
  quit(2);return
 if phase=="legacy" and not preload("res://tests/qa_workshop_profile.gd").prepare(args):
  quit(2);return
 field=load("res://field_opening.tscn").instantiate()
 root.add_child(field)
 camera=field.camera
 origin=Vector2(root.size.x*.20,root.size.y*.72)
 # Inspect the load synchronously, before any previously reserved meal is served.
 var inv=field.inventory
 var j:Dictionary=inv.settlement
 var works=field.settlement_loop.works
 for wolf in field.enemies.duplicate():field.encounters._remove(wolf)
 field.encounters.remaining=400.
 check("save_ready",field.field_ready and not field.persist_blocked)
 match phase:
  "partial":
   for i in inv.costs.center_hearth.wood:
    inv.collect("contract-hearth-%s"%i,"wood");inv.payment("center_hearth","wood",false)
   field._finish_purchase("center_hearth");field._apply_hearth(true,false)
   # Reproduce a v18 slot with payments made before the purchase was retired.
   check("archived_partial_receipts",preload("res://tests/qa_workshop_profile.gd").install_owl_receipts(inv,3))
   check("partial_tender_left_no_unearned_owl",j.owl_meat==3 and not Crew.owns_owl(j) and works.get("owl_plot")==null and not field.owl.visible and not j.survivor_paid)
  "reopen":
   check("three_paid_receipts_reopen",j.owl_meat==3 and not j.survivor_paid)
   for i in 3:inv.collect("contract-extra-%s"%i,"meat")
   field.carry.sync(true)
   field.actor.position=Vector3(3.15,0,9.75)
   for i in 100:await physics_frame
   check("former_roost_cannot_accept_remaining_meat",inv.carried.meat==3 and j.owl_meat==3 and works.get("owl_plot")==null)
   check("archived_full_receipts",preload("res://tests/qa_workshop_profile.gd").install_owl_receipts(inv,3))
   field.owl.advance(.01)
   check("paid_owl_independent_of_rescue",Crew.owns_owl(j) and field.owl.visible and not j.survivor_paid and works.plot.visible)
  "owned":
   field.owl.advance(.01)
   check("owl_ownership_survives_relaunch",Crew.owns_owl(j) and field.owl.visible and not j.owl_legacy and j.owl_meat==6 and not j.survivor_paid)
  "legacy":
   var original=JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_rescued_worker.json")).payload)
   field.owl.advance(.01)
   check("genuine_version9_paid_bundle_grandfathered",original.version==9 and original.settlement.survivor_paid and j.owl_legacy and Crew.owns_owl(j) and j.owl_meat==0 and works.get("owl_plot")==null and field.owl.visible)
   check("legacy_earnings_unchanged",archived_cash(original)==archived_cash(JSON.parse_string(JSON.stringify(inv.snapshot()))))
 field._persist_world()
 check("all_transactions_persist",not field.persist_blocked)
 var out:=OS.get_environment("WORKER_PROOF")
 if not out.is_empty():
  var f:=FileAccess.open(out.path_join("Owl-contract-"+phase+".json"),FileAccess.WRITE)
  f.store_string(JSON.stringify({"checks":checks,"paid_meat":j.owl_meat,"legacy":j.owl_legacy,"survivor":j.survivor_paid,"feet":str(field.actor.position),"cost_display":field.Progress.units(Crew.OWL_MEAT)}," "));f.close()
 print("OWL_CONTRACT ",phase," ",JSON.stringify(checks))
 await Session.drain_field_audio(self,field);field.queue_free()
 for i in 3:await process_frame
 quit(int(false in checks.values()))
