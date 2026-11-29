extends "res://tests/qa_t11_shelter_placement.gd"
## Actual HUD-control exercise; the parent owns placement and projection.

func placement_context_ready() -> void:
 await objective_gestures()

func extra_projection_trials(mesh:MeshInstance3D) -> void:
 scenes["actual_compact_objective_fit"]=await actual_fit(mesh)

func key(code:Key) -> void:
 for down in [true,false]:
  var ev:=InputEventKey.new()
  ev.keycode=code
  ev.physical_keycode=code
  ev.pressed=down
  root.push_input(ev,true)
 await process_frame

func swish(id:int, point:Vector2) -> void:
 var ev:=InputEventScreenDrag.new()
 ev.index=id
 ev.position=point
 ev.relative=Vector2(90,70)
 root.push_input(ev,true)

func controls_untouched(hud, ratio:float) -> bool:
 return field.touch_id==-1 and field.trial_camera.fingers.is_empty() and field.get_zoom_ratio()==ratio and hud.objective_primary==-2

func objective_gestures() -> void:
 var hud=field.opening_hud
 var counts_before:=construction_ledger()
 verify("normal mode creates no objective button and retains expanded strip",hud.objective_toggle==null and hud.objective.visible)
 supply("wood",1)
 verify("fixture funds one unit into the real hearth quote",field.inventory.payment("center_hearth","wood",false))
 field._refresh_field()
 # Explicitly select the live quote rather than arbitrary location-sensitive prompt.
 hud.field_status(field.inventory.carried,field.build_hint("center_hearth"))
 var full_quote:String=hud.prompt.text
 var fraction:float=hud.payment_track.value
 verify("existing hearth payment computes a nonzero incomplete fraction",fraction>0. and fraction<1.)
 var partially_paid:=construction_ledger()
 for raster in [Vector2i(1080,2520),Vector2i(2184,1968)]:
  for large in [false,true]:
   root.size=raster
   field.access.values.large_ui=large
   field._apply_hud_scale()
   await process_frame
   # Freeze only physics during synthetic gestures, preserving active input routing.
   field.set_physics_process(false)
   hud.field_status(field.inventory.carried,field.build_hint("center_hearth"))
   var name:="%s/%s: "%[raster,"Large UI" if large else "standard"]
   hud.set_objective_inspection(true)
   var ratio:float=field.get_zoom_ratio()
   var hit:Rect2=hud.objective_toggle.get_global_rect()
   var pt:=hit.get_center()
   verify(name+"real compact target includes accessibility minimum; old siblings hidden",hit.size.x>=hud.min_touch_canvas() and hit.size.y>=hud.min_touch_canvas() and not hud.objective.visible and not hud.prompt.visible and not hud.payment_track.visible)
   verify(name+"compact accessibility retains current quote and paid progress",hud.objective_toggle.accessibility_name.contains(hud.prompt.text) and hud.objective_toggle.accessibility_name.contains("percent paid") and "%" in hud.objective_toggle.text)
   var outside:=Vector2(hud._safe_rect().get_center().x,hud._safe_rect().get_center().y)
   touch(22,pt,true)
   swish(22,outside)
   touch(22,outside,false)
   verify(name+"drag out does not activate or leak into movement or pinch",hud.objective_compact and controls_untouched(hud,ratio))
   touch(27,pt,true)
   swish(27,outside)
   swish(27,pt)
   touch(27,pt,false)
   verify(name+"drag outside and back still cancels the original tap",hud.objective_compact and controls_untouched(hud,ratio))
   var dock_pt:Vector2=hud.camp_dock.build.get_global_rect().get_center()
   touch(23,dock_pt,true)
   verify(name+"first pointer actually holds dock",hud.camp_dock.finger==23)
   touch(24,pt,true)
   touch(23,dock_pt,false)
   swish(24,outside)
   touch(24,pt,false)
   verify(name+"second HUD pointer stays quarantined after dock release",hud.objective_compact and controls_untouched(hud,ratio))
   hud.camp_dock.dismiss()
   touch(25,pt,true)
   touch(25,pt,false)
   verify(name+"tap opens authored purchase ticket with identical progress",not hud.objective_compact and hud.objective.visible and hud.ticket.visible and hud.payment_track.visible and hud.payment_track.value==fraction and hud.ticket.heading=="Build hearth")
   verify(name+"camera envelope contains painted payment and expanded control",hud.objective_screen_bounds().encloses(hud.payment_track.get_global_rect()) and hud.objective_screen_bounds().encloses(hud.objective_toggle.get_global_rect()))
   await key(KEY_ESCAPE)
   verify(name+"Escape restores compact mode",hud.objective_compact)
   hud.objective_toggle.grab_focus()
   await key(KEY_ENTER)
   verify(name+"focused native keyboard activation opens",not hud.objective_compact)
   verify(name+"focused activation retains focus after reflow",hud.objective_toggle.has_focus())
   await key(KEY_ESCAPE)
   touch(26,hud.objective_toggle.get_global_rect().get_center(),true)
   field.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
   swish(26,outside)
   touch(26,hud.objective_toggle.get_global_rect().get_center(),false)
   verify(name+"interruption cancels armed release without movement or pinch",hud.objective_compact and controls_untouched(hud,ratio))
   await tap(hud.objective_toggle.get_global_rect().get_center())
   verify(name+"fresh touch works after focus interruption",not hud.objective_compact)
   await key(KEY_ESCAPE)
   touch(28,hud.objective_toggle.get_global_rect().get_center(),true)
   root.size=Vector2i(1080,2412) if raster.y==2520 else Vector2i(2184,1900)
   await process_frame
   swish(28,outside)
   await tap(hud.objective_toggle.get_global_rect().get_center())
   verify(name+"fresh touch works after focus interruption",not hud.objective_compact)
   await key(KEY_ESCAPE)
   touch(28,hud.objective_toggle.get_global_rect().get_center(),false)
   verify(name+"raster resize cancels pending toggle",hud.objective_compact and controls_untouched(hud,ratio))
   root.size=raster
   await process_frame
   hud.field_status(field.inventory.carried,"Construction recovery message")
   await click(hud.objective_toggle.get_global_rect().get_center())
   verify(name+"fallback sibling is restored and included in painted envelope",not hud.objective_compact and hud.prompt.visible and hud.objective_screen_bounds().encloses(hud.prompt.get_global_rect()))
   hud.field_status(field.inventory.carried,full_quote)
   hud.set_objective_inspection(false)
   verify(name+"exit restores normal layout and purchase remains untouched",not hud.objective_toggle.visible and hud.objective.visible and hud.payment_track.visible and construction_ledger()==partially_paid)
   field.set_physics_process(true)
 field.access.values.large_ui=false
 field._apply_hud_scale()
 verify("only fixture purchase changed the ledger",counts_before!=partially_paid and construction_ledger()==partially_paid)

func actual_fit(mesh:MeshInstance3D) -> Dictionary:
 var rows:={}
 var hud=field.opening_hud
 for raster in [Vector2i(1080,2520),Vector2i(2184,1968)]:
  for large in [false,true]:
   root.size=raster
   field.access.values.large_ui=large
   field._apply_hud_scale()
   field.trial_camera.set_ratio(field.camera,2.)
   for i in 32:await physics_frame
   var tag:="%s/%s"%[raster,"Large UI" if large else "standard"]
   var expanded:=trial_focus(mesh)
   await tap_probe_enable(hud)
   var fit:=trial_focus(mesh)
   verify(tag+" real compact HUD admits both model and actor at 2x",fit.full_hud_translation_found and fit.both_subject_envelopes_fit_safe_view and not fit.hud_panel_envelope_overlap)
   rows[tag]={"actual_compact":fit,"expanded":expanded,"logical_objective_bounds":str(hud.objective_screen_bounds()),"game_automatically_tracks_shelter":false}
   hud.set_objective_inspection(false)
 return rows

func tap_probe_enable(hud) -> void:
 hud.set_objective_inspection(true)
 await process_frame
