extends "res://tests/qa_camp_layout.gd"

func drag(id:int, pos:Vector2, offset:Vector2)->void:
 var e:=InputEventScreenDrag.new()
 e.index=id
 e.position=pos
 e.relative=offset
 e.screen_relative=offset
 root.push_input(e,true)

func rect(node:Control)->Rect2:
 return node.get_global_rect()

func map_free(dock, probe:Vector2)->bool:
 if dock.sheet.visible and rect(dock.sheet).has_point(probe):return false
 for n in [dock.nav,dock.build,dock.pack_button,field.opening_hud.quality,field.opening_hud.level_continue]:
  if is_instance_valid(n) and n.visible and rect(n).has_point(probe):return false
 return true

func snap_state(dock)->Dictionary:
 return {"dock_owner":dock.finger,"menu":dock.tab,"world_owner":field.touch_id,"pinch_fingers":field.trial_camera.fingers.keys(),"zoom":field.get_zoom_ratio(),"move_owner":layout.pointer,"move_active":layout.active}

func run()->void:
 field=Scene.instantiate()
 root.add_child(field)
 current_scene=field
 layout=field.camp_layout
 await physics_frame
 for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:
  open_site(id)
 field.actor.global_position=Vector3(.65,0,-3.2)
 for i in 30:await physics_frame
 var dock=field.opening_hud.camp_dock
 for raster:Vector2i in [Vector2i(1080,2520),Vector2i(2184,1968)]:
  root.size=raster
  for large:bool in [false,true]:
   var name := "%s/%s"%[raster,"large" if large else "normal"]
   field.access.values.large_ui=large
   field._apply_hud_scale()
   field.opening_hud.reflow()
   for i in 3:await process_frame
   dock.dismiss()
   # Different indices so the second finger cannot claim the active dock slot.
   var menu:=rect(dock.tabs.Camp).get_center()
   verify(name+" active writable fixture",field.field_ready and dock.visible and not field.persist_blocked and layout.owned(COOKER))
   touch(4,menu,true)
   verify(name+" first finger owns Camp",dock.finger==4 and dock.tab=="Camp")
   var ledger:Dictionary=construction_ledger()
   var second:=rect(dock.build).get_center()
   var actor_before:Vector3=field.actor.global_position
   var state:Dictionary=snap_state(dock)
   touch(9,second,true)
   var after_down:=snap_state(dock)
   drag(9,second-Vector2(75,80),Vector2(-75,-80))
   for i in 7:await physics_frame
   var after_drag:=snap_state(dock)
   var moved:float=field.actor.global_position.distance_to(actor_before)
   touch(4,menu,false)
   drag(9,second-Vector2(100,110),Vector2(-25,-30))
   var after_owner_release:=snap_state(dock)
   touch(9,second,false)
   var after_release:=snap_state(dock)
   verify(name+" occupied dock second Build touch never owns world or pinch",after_down.world_owner==state.world_owner and after_drag.world_owner==state.world_owner and after_down.pinch_fingers==state.pinch_fingers and after_drag.pinch_fingers==state.pinch_fingers)
   verify(name+" occupied dock does not move player or zoom",moved<.002 and after_drag.zoom==state.zoom)
   verify(name+" no menu switch, placement, or ledger debit",after_release.menu=="Camp" and not layout.active and construction_ledger()==ledger)
   verify(name+" second finger cannot leak after first release",after_owner_release.world_owner==state.world_owner and after_owner_release.pinch_fingers==state.pinch_fingers)
   verify(name+" release recovers all gesture owners",dock.finger==-2 and field.touch_id<0 and field.trial_camera.fingers.is_empty())
   measurements[name]={"window": str(root.size),"canvas":str(root.get_visible_rect().size),"before":state,"second_down":after_down,"second_drag":after_drag,"after_owner_release":after_owner_release,"second_release":after_release,"travel_metres":moved}
   dock.dismiss()
   var safe:Rect2=field.opening_hud._safe_rect()
   var corners:Array[Vector2]=[safe.position+Vector2(12,12),Vector2(safe.end.x-12,safe.position.y+12),Vector2(safe.position.x+12,safe.end.y-12),safe.end-Vector2(12,12)]
   for corner in corners.size():
    var c:Vector2=corners[corner]
    if not map_free(dock,c):continue
    touch(11,c,true)
    verify(name+" free near-corner %d starts movement"%corner,field.touch_id==11)
    touch(11,c,false)
   await open_layout()
   verify(name+" normal Move tap still works",layout.active)
   await select_building(COOKER)
   var before:Vector2=layout.center(COOKER)
   var dest:=Vector2(4.75,2.75)
   await tap(layout.map_camera.unproject_position(layout.on_ground(dest)))
   verify(name+" normal placement preview valid",layout.preview_set and layout.candidate_reason.is_empty())
   var place:=rect(layout.overlay.place).get_center()
   touch(4,place,true)
   touch(9,place,true)
   touch(9,place,false)
   await physics_frame
   verify(name+" second finger cannot confirm while Move owns Place",layout.center(COOKER)==before and layout.pointer==4 and construction_ledger()==ledger)
   touch(4,place-Vector2(0,100),false)
   await physics_frame
   verify(name+" release outside confirmation does not commit",layout.center(COOKER)==before and layout.pointer==-2 and construction_ledger()==ledger)
   var old_raster:Vector2i=root.size
   touch(4,place,true)
   root.size=old_raster+Vector2i(0,18)
   for i in 3:await process_frame
   touch(4,rect(layout.overlay.place).get_center(),false)
   verify(name+" actual resize cancels armed placement",layout.center(COOKER)==before and layout.pointer==-2 and not layout.preview_set and layout.active and construction_ledger()==ledger)
   root.size=old_raster
   for i in 3:await process_frame
   await tap(rect(layout.overlay.done).get_center())
   verify(name+" Done restores gameplay",not layout.active)
 field.set_physics_process(false)
 field.carry.set_physics_process(false)
 await Session.drain_field_audio(self,field)
 field.queue_free()
 for i in 4:await process_frame
 print("T11_FOLD_TOUCH ",JSON.stringify({"checks":checks,"measurements":measurements,"display":DisplayServer.get_name(),"engine":Engine.get_version_info().string}))
 quit(int(checks.values().has(false)))
