extends "res://tests/qa_t11_basic_placement.gd"

func pause_frames(n:int) -> void:
 for i in n:await process_frame

func size_view(size_:Vector2i) -> void:
 root.content_scale_size=Vector2i(720,720)
 root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 root.size=size_
 await pause_frames(5)
 field.opening_hud.reflow()
 await pause_frames(4)

func movement_drag(id:int, at:Vector2) -> void:
 var e:=InputEventScreenDrag.new()
 e.index=id
 e.position=at
 root.push_input(e,true)

func writer(_profile:String) -> void:
 for id in ["center_hearth","expansion_1","storage_wood"]:open_site(id)
 field.actor.global_position=Vector3(.5,0,1.45)
 field.previous_dry_position=field.actor.global_position
 field.actor.velocity=Vector3.ZERO
 field.flush_saves()
 var expect_fixed := "--expect-fixed" in OS.get_cmdline_user_args()
 supply("wood",30)
 supply("stone",30)
 field.carry.sync(true)
 field.flush_saves()
 var dock=field.opening_hud.camp_dock
 var found:Array=[]
 var stable:=true
 var leaked:=0
 for row:Array in [["cover",Vector2i(360,840)],["inner",Vector2i(720,840)]]:
  var name_:String=row[0]
  await size_view(row[1])
  var original:Dictionary=ledger()
  var start_at:Vector3=field.actor.global_position
  var zoom:float=field.get_zoom_ratio()
  var launch:Vector2=dock.build.get_global_rect().get_center()
  touch(17,launch,true)
  await pause_frames(4)
  verify(name_+" first pointer owns Build, not the gameplay camera",dock.tab=="Build" and dock.finger==17 and field.touch_id<0 and field.trial_camera.fingers.is_empty())
  if dock.commands.is_empty():return
  var item:Array=dock.commands[0]
  var funds:Dictionary=field.inventory.remaining(item[1])
  verify(name_+" command has enough stock to purchase",not funds.is_empty() and funds.keys().all(func(kind):return field.inventory.carried.get(kind,0)>=funds[kind]))
  var target:Vector2=item[0].get_global_rect().get_center()
  verify(name_+" second start is on a real visible Build command",dock.sheet.is_visible_in_tree() and item[0].is_visible_in_tree() and dock.sheet.get_global_rect().has_point(target))
  touch(24,target,true)
  var camera_has:bool=field.trial_camera.fingers.has(24)
  var movement_has:bool=field.touch_id==24
  if expect_fixed:
   verify(name_+" suppresses the second contact while the first owns Build",dock.blocked_dock_contacts.has(24) and not camera_has and not movement_has)
   if name_=="inner":
    touch(17,launch,false)
    verify("inner first release does not orphan the secondary contact",dock.finger==-2 and dock.blocked_dock_contacts.has(24))
  movement_drag(24,target+Vector2(-90,0))
  for i in 8:await physics_frame
  var delta:float=field.actor.global_position.distance_to(start_at)
  if camera_has or movement_has:leaked+=1
  var snapshot:Dictionary={"layout":name_,"emulated_window":str(root.size),"logical_view":str(root.get_visible_rect().size),"command":item[1],"touch_owned_by_gameplay":movement_has,"touch_seen_by_camera":camera_has,"travel_m":snappedf(delta,.0001),"zoom_unchanged":field.get_zoom_ratio()==zoom,"ledger_unchanged":ledger()==original}
  # Resize with both contacts still down; the subsequent old releases must not execute.
  await size_view(Vector2i(720,840) if name_=="cover" else Vector2i(360,840))
  touch(24,target,false)
  touch(17,launch,false)
  await pause_frames(3)
  var cleared:bool=dock.finger==-2 and field.touch_id<0 and field.trial_camera.fingers.is_empty() and not field.trial_camera.pinching and (not expect_fixed or dock.blocked_dock_contacts.is_empty())
  snapshot["resize_cleared"]=cleared
  verify(name_+" actual viewport resize and stale releases clear both contact owners",cleared)
  verify(name_+" no purchase, tracked command or zoom change",ledger()==original and not dock.tracked_point().is_finite() and field.get_zoom_ratio()==zoom)
  stable=stable and cleared
  dock.dismiss()
  if expect_fixed:
   verify(name_+" UI drag does not move the avatar",delta<.001)
   var free:Vector2=root.get_visible_rect().size*Vector2(.38,.42)
   touch(24,free,true)
   verify(name_+" same finger ID can immediately steer after resizing",field.touch_id==24 and field.trial_camera.fingers.has(24))
   touch(24,free,false)
  found.append(snapshot)
 verify("two-finger Build ownership matches the selected baseline or fixed expectation",stable and leaked==(0 if expect_fixed else 2) and found.size()==2)
 if expect_fixed:
  for signal_id in [Node.NOTIFICATION_APPLICATION_PAUSED,Node.NOTIFICATION_APPLICATION_FOCUS_OUT]:
   var build_at:Vector2=dock.build.get_global_rect().get_center()
   touch(17,build_at,true)
   await pause_frames(3)
   if dock.commands.is_empty():
    verify("Build command is ready for interrupt control",false)
    return
   var center:Vector2=dock.commands[0][0].get_global_rect().get_center()
   touch(24,center,true)
   verify("interruption %d fixture owns both contacts"%signal_id,dock.finger==17 and dock.blocked_dock_contacts.has(24))
   field.notification(signal_id)
   verify("interruption %d disarms both contacts"%signal_id,dock.finger==-2 and dock.blocked_dock_contacts.is_empty() and field.touch_id<0)
   touch(24,center,false)
   touch(17,build_at,false)
   dock.dismiss()
 report={"cases":found}
