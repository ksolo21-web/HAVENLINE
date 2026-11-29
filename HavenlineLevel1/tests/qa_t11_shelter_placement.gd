extends "res://tests/qa_camp_layout.gd"
## Opt-in QA. No shelter offer, save key, price, benefit, or main-scene loader.
const ASSET := "../Docs/Design/CampShelter/2026-11-29/Havenline-T11-Starter-Shelter-Detail.glb"
const ASSET_SHA := "78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151"
const Profile := preload("res://opening_save.gd")
const AUDIT_GROUPS := [
 ["center_hearth"],
 ["expansion_1","storage_wood","storage_stone","storage_meat"],
 ["expansion_2"],
 ["camp_cooker","saw_bench","quarry_drill","watchtower","orbit_upgrade","meal_conveyor","supply_conveyors","snow_garage","snow_truck"]
]
const STAGES := ["furnace_camp","first_expansion","second_expansion","all_existing_offers"]
const PREVIEW_HEIGHT := 2.8
const CampCamera = preload("res://field_camera.gd")
const CELL := .25
const ORIGIN := Vector2(1.72,1.8)
var scenes := {}
var network_solids: Array[Vector2i] = []
var rail_reserve: Array[Rect2] = []
var route_step:=CELL
var route_grid_origin:=Vector2.ZERO
var route_grid_count:=Vector2i.ZERO

func check_site(at:Vector2, shell:Rect2, floor:Rect2, reserve:Array[Rect2]) -> bool:
 var body := Rect2(shell.position+at,shell.size)
 var door := doorstep(at,shell)
 var front := Rect2(door-Vector2(.54,.54),Vector2(1.08,1.08))
 if not floor.encloses(body.grow(.32)) or not floor.encloses(front): return false
 for rect in reserve:
  if body.grow(.33).intersects(rect) or front.intersects(rect): return false
 return true

func doorstep(at:Vector2, shell:Rect2) -> Vector2:
 # Closed entry model, yaw zero: +Z is the authored front. This is an approach, not entry.
 return Vector2(at.x,at.y+shell.end.y+.74)

func routes(at:Vector2, shell:Rect2, obstacles:Array[Rect2], goals:Dictionary) -> Dictionary:
 var radius:=float(field.layout.actor_radius)
 var origin:=route_grid_origin
 var count:=route_grid_count
 var grid:=AStarGrid2D.new()
 grid.region=Rect2i(Vector2i.ZERO,count)
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
 grid.update()
 var occupied:=obstacles.duplicate() if network_solids.is_empty() else []
 if at.is_finite():occupied.append(Rect2(at+shell.position,shell.size))
 for base in occupied:
  var r:Rect2=base.grow(radius+.04)
  var begin:=Vector2i(((r.position-origin)/route_step).ceil()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
  var end:=Vector2i(((r.end-origin)/route_step).floor()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
  if begin.x<=end.x and begin.y<=end.y: grid.fill_solid_region(Rect2i(begin,end-begin+Vector2i.ONE))
 for cell in network_solids:
  if grid.is_in_boundsv(cell):grid.set_point_solid(cell)
 var start:=Vector2i(((ORIGIN-origin)/route_step).round())
 if not grid.is_in_boundsv(start) or grid.is_point_solid(start):return {}
 var result:={}
 for key:String in goals:
  var dest:=Vector2i(((Vector2(goals[key])-origin)/route_step).round())
  if not grid.is_in_boundsv(dest) or grid.is_point_solid(dest):return {}
  var path:=grid.get_id_path(start,dest)
  if path.is_empty():return {}
  result[key]=path.size()
 return result

func load_network_clearance(floor:Rect2) -> int:
 network_solids.clear()
 rail_reserve.clear()
 var net=field.settlement_loop.conveyors.network
 var inner:=floor.grow(-float(field.layout.actor_radius)-.19)
 route_step=CELL
 route_grid_origin=inner.position
 route_grid_count=Vector2i((inner.size/CELL).floor())+Vector2i.ONE
 if not net.aisles or not net.aisles.ready:return 0
 var ng:AStarGrid2D=net.aisles.grid
 route_step=ng.cell_size.x
 route_grid_origin=ng.offset
 route_grid_count=ng.region.size
 for x in route_grid_count.x:
  for z in route_grid_count.y:
   var cell:=Vector2i(x,z)
   if ng.is_point_solid(cell):network_solids.append(cell)
 if net.aisles.stock_machine.has_area():rail_reserve.append(net.aisles.stock_machine)
 var seen:={}
 for bucket in net.aisles.rail_cells.values():
  for rail in bucket:
   if seen.has(rail):continue
   seen[rail]=true
   var a:Vector2=rail[0]
   var b:Vector2=rail[1]
   rail_reserve.append(Rect2(a.min(b),(a-b).abs()).grow(float(rail[2])))
 return net.routes.size()

func choose(shell:Rect2) -> Dictionary:
 var floor:Rect2=layout.bounds()
 var reserve:Array[Rect2]=layout._fixed_clearance()
 var rr:=load_network_clearance(floor)
 reserve.append_array(rail_reserve)
 var hard:Array[Rect2]=layout.obstacles()
 var sampled:=0
 var route_misses:=0
 var baseline_routes:={}
 var valid:=0
 var choices:Array[Dictionary]=[]
 var goals:={"south_gate_inside":Vector2(0,floor.end.y-.85),"east_gate_inside":Vector2(floor.end.x-.85,0)}
 for id:String in layout.NAMES:
  var pos:Vector2=layout.center(id)
  reserve.append(layout.footprint(id,pos))
  var service:Array[Rect2]=layout.service_areas(id,pos)
  reserve.append_array(service)
  if layout.owned(id) and rr==0:
   for i in service.size():
    var goal:=service[i].get_center()
    if floor.grow(-.5).has_point(goal):goals["%s_service_%d"%[id,i]]=goal
 for id:String in field.offer_floors:
  var marker:Node3D=field.offer_floors[id]
  if not field.inventory.offer_open(id):continue
  var pad:Vector2=layout.xz(marker.global_position)
  if floor.grow(-.5).has_point(pad):
   goals[id+"_plot"]=pad
   reserve.append(layout._plot_rect(marker,pad))
 if rr>0:
  var net=field.settlement_loop.conveyors.network
  for key:String in net.aisles.services:
   var point:Vector3=net.aisles.services[key]
   if point.is_finite():goals["native_"+key]=Vector2(point.x,point.z)
 for key:String in goals:
  baseline_routes[key]=not routes(Vector2.INF,shell,hard,{key:goals[key]}).is_empty()
 for x in range(ceili(floor.position.x*2),floori(floor.end.x*2)+1):
  for z in range(ceili(floor.position.y*2),floori(floor.end.y*2)+1):
   sampled+=1
   var at:=Vector2(x,z)*.5
   if not check_site(at,shell,floor,reserve):continue
   var requested:=goals.duplicate()
   requested["shelter_front"]=doorstep(at,shell)
   var p:=routes(at,shell,hard,requested)
   if p.is_empty():
    route_misses+=1
    continue
   valid+=1
   choices.append({"at":at,"route":p,"distance":at.distance_squared_to(Vector2(-3.,-2.))})
 choices.sort_custom(func(a,b):return a.distance<b.distance)
 return {"sampled":sampled,"failed_routes":route_misses,"passing":valid,"choice":choices.front() if not choices.is_empty() else {},"passing_locations":choices.map(func(c):return str(c.at)),"reserve_count":reserve.size(),"baseline_goal_access":baseline_routes,"observed_paid_conveyor_routes":rr,"native_blocked_path_cells_mapped":network_solids.size()}

func mesh_screen(mesh:MeshInstance3D) -> Rect2:
 var verts:PackedVector3Array=mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
 var first:=true
 var bounds:=Rect2()
 for local in verts:
  var pixel:Vector2=field.camera.unproject_position(mesh.to_global(local))
  if first:
   bounds=Rect2(pixel,Vector2.ZERO)
   first=false
  else:bounds=bounds.expand(pixel)
 return bounds

func nearest_camera_fit(player:Rect2, shell:Rect2, view:Rect2, panels:Array[Rect2], wish:Vector2) -> Dictionary:
 var valid:=CampCamera._limits(player.merge(shell),view).grow(-.001)
 if not valid.has_area():return {"fits":false,"reason":"player and shelter envelopes exceed safe viewport"}
 var x_bounds:Array[float]=[valid.position.x,valid.end.x,clampf(wish.x,valid.position.x,valid.end.x)]
 var y_bounds:Array[float]=[valid.position.y,valid.end.y,clampf(wish.y,valid.position.y,valid.end.y)]
 var forbidden:Array[Rect2]=[]
 # The overlap of two screen-aligned rectangles maps to an excluded camera shift rectangle.
 for panel:Rect2 in panels:
  for subject in [player,shell]:
   var block:=Rect2(subject.position-panel.end,subject.size+panel.size)
   forbidden.append(block)
   for x:float in [block.position.x-.002,block.end.x+.002]:
    if x>=valid.position.x and x<=valid.end.x:x_bounds.append(x)
   for y:float in [block.position.y-.002,block.end.y+.002]:
    if y>=valid.position.y and y<=valid.end.y:y_bounds.append(y)
 var best:=Vector2.INF
 var score:=INF
 for x in x_bounds:
  for y in y_bounds:
   var p:=Vector2(x,y)
   var d:=p.distance_squared_to(wish)
   if d<score and not forbidden.any(func(r:Rect2):return r.has_point(p)):
    best=p
    score=d
 if not best.is_finite():return {"fits":false,"reason":"no full-envelope translation avoids all modeled HUD rectangles"}
 return {"fits":true,"shift":best}

func trial_focus(mesh:MeshInstance3D, probe_panels:=false) -> Dictionary:
 var camera:Camera3D=field.camera
 var feet:Vector3=field.actor.global_position
 var basis:=camera.global_basis
 var flat_up:=basis.y.slide(Vector3.UP)
 var canvas:=root.get_visible_rect()
 var span:=CampCamera.view_span(camera.size,canvas.size)
 var hud=field.opening_hud
 var view:=CampCamera._screen_rect(hud._safe_rect().intersection(canvas).grow(-minf(canvas.size.x,canvas.size.y)*.027),canvas,span)
 var head:=float(field.layout.actor_height)*basis.y.y
 var player:=Rect2(Vector2(-.51,-head-.105),Vector2(1.02,head+.205))
 var panels:=CampCamera._panel_rects(hud,canvas,span)
 var prev:=camera.global_position
 var base:Vector3=feet+field.camera_follow_offset
 var wish:=CampCamera.screen_offset(prev-base,basis)
 var hull:=CampCamera._screen_rect(mesh_screen(mesh),canvas,span)
 hull.position+=wish
 var strict:=nearest_camera_fit(player,hull,view,panels,wish)
 var panel_probes:={}
 if probe_panels:
  var names:Array[String]=["counts"]
  var controls:Dictionary={"plate":hud.plate,"objective":hud.objective,"dock_navigation":hud.camp_dock.nav,"dock_build":hud.camp_dock.build,"level_continue":hud.level_continue,"compass":hud.get_node_or_null("HomeCompass"),"quality":hud.quality}
  for name:String in controls:
   if is_instance_valid(controls[name]) and controls[name].visible:names.append(name)
  if names.size()==panels.size():
   for idx in panels.size():
    var mask:=panels.duplicate()
    mask.remove_at(idx)
    panel_probes[names[idx]]=nearest_camera_fit(player,hull,view,mask,wish).fits
  if "objective" in names and names.size()==panels.size():
   var idx:=names.find("objective")
   var box:Rect2=hud.objective.get_global_rect()
   # Simulate a tap target, not removal: existing header anchor with space for a label.
   for width:float in [112.,144.,176.]:
    var short:=Rect2(box.position,Vector2(width,48.))
    var mask:=panels.duplicate()
    mask[idx]=CampCamera._screen_rect(short.grow(7.),canvas,span)
    var compact:=nearest_camera_fit(player,hull,view,mask,wish)
    panel_probes["objective_%dx48"%int(width)]={"fit":compact.fits,"logical_bounds":str(short)}
   var retained:=panels.duplicate()
   retained.remove_at(idx)
   var other_panels:=retained.duplicate()
   for x:float in [14.,canvas.size.x-158.]:
    for y:float in [76.,120.,canvas.size.y-144.]:
     var chip:=Rect2(x,y,144.,48.)
     var in_world:=CampCamera._screen_rect(chip.grow(7.),canvas,span)
     if other_panels.any(func(r:Rect2):return r.intersects(in_world)):continue
     var mask:=retained.duplicate()
     mask.append(in_world)
     var placement:=nearest_camera_fit(player,hull,view,mask,wish)
     if placement.fits:
      panel_probes["relocated_144x48"]={"fit":true,"logical_bounds":str(chip)}
      break
    if panel_probes.has("relocated_144x48"):break
  panel_probes["no_hud_diagnostic"]=nearest_camera_fit(player,hull,view,[],wish).fits
 var desired:Vector2=strict.get("shift",CampCamera._compose([player,hull],view,panels,wish))
 camera.global_position=base+basis.x*desired.x-flat_up*(desired.y/flat_up.length_squared())
 var pixels:=mesh_screen(mesh)
 var p_screen:=Rect2(player.position-desired,player.size)
 var hull_screen:=Rect2(hull.position-desired,hull.size)
 var overlap:=panels.any(func(panel:Rect2):return panel.intersects(hull_screen) or panel.intersects(p_screen))
 camera.global_position=prev
 return {"mesh_bounds_px":str(pixels),"mesh_fits_view":canvas.encloses(pixels),"both_subject_envelopes_fit_safe_view":view.encloses(p_screen) and view.encloses(hull_screen),"hud_panel_envelope_overlap":overlap,"full_hud_translation_found":strict.fits,"fit_diagnostic":strict.get("reason","clear"),"reflow_probes":panel_probes}

func frames_for(mesh:MeshInstance3D, at:Vector2, shell:Rect2) -> Dictionary:
 var result:={}
 var door:=doorstep(at,shell)
 var inside:Rect2=layout.bounds().grow(-float(field.layout.actor_radius)-.10)
 var approach:=Vector2(door.x,door.y+.40).clamp(inside.position,inside.end)
 field.actor.global_position=Vector3(approach.x,field.actor.global_position.y,approach.y)
 verify("camera probe starts inside the camp",field.field_env.is_inside_camp(field.actor.global_position))
 scenes["camera_approach_fixture"]={"within_camp":true,"actor_xz":str(approach)}
 for raster in [Vector2i(1080,2520),Vector2i(2184,1968)]:
  root.size=raster
  for zoom:float in [1.,1.6,2.]:
   field.trial_camera.set_ratio(field.camera,zoom)
   for i in 28: await physics_frame
   var box:=mesh_screen(mesh)
   result["%s at %sx"%[raster,zoom]]={"mesh_bounds_px":str(box),"canvas":str(root.get_visible_rect()),"within_view":root.get_visible_rect().encloses(box),"within_hud_safe_rect":field.opening_hud._safe_rect().encloses(box),"fractions":str(box.size/root.get_visible_rect().size),"camera_focus_trial":trial_focus(mesh,zoom==2. and raster.x==2184)}
 return result

func approach_grid(mesh:MeshInstance3D, at:Vector2, shell:Rect2) -> Dictionary:
 var door:=doorstep(at,shell)
 root.size=Vector2i(2184,1968)
 field.trial_camera.set_ratio(field.camera,2.)
 var alternatives:={}
 var original:Vector3=field.actor.global_position
 var inner:Rect2=layout.bounds().grow(-float(field.layout.actor_radius)-.10)
 for ox:float in [-.52,-.26,0.,.26,.52]:
  for oz:float in [-.28,0.,.20]:
   var probe:=door+Vector2(ox,oz)
   if not inner.has_point(probe):continue
   # If a paid belt or machine blocks this input position, don't call it a viable camera probe.
   if not field.settlement_loop.conveyors.network.pedestrian_clear(Vector3(probe.x,0,probe.y),Vector3(probe.x,0,probe.y)):continue
   field.actor.global_position=Vector3(probe.x,original.y,probe.y)
   for n in 24:await physics_frame
   var result:=trial_focus(mesh)
   alternatives[str(probe)]=result
 field.actor.global_position=original
 return alternatives

# Hooks keep opt-in HUD interaction evidence out of the geometry-only route.
func placement_context_ready() -> void:
 pass

func extra_projection_trials(_mesh:MeshInstance3D) -> void:
 pass

func run() -> void:
 var guard:=Profile.new()
 if not guard.configure(OS.get_cmdline_user_args()):
  push_error("An isolated, marked /tmp profile is required.")
  quit(2)
  return
 var asset_file:=ProjectSettings.globalize_path("res://").path_join(ASSET).simplify_path()
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--t11-shelter-asset="):asset_file=arg.trim_prefix("--t11-shelter-asset=")
 if FileAccess.get_sha256(asset_file)!=ASSET_SHA:
  push_error("Wrong asset: expected published refined starter SHA-256.")
  quit(2)
  return
 var gltf:=GLTFDocument.new()
 var state:=GLTFState.new()
 if gltf.append_from_file(asset_file,state)!=OK:
  push_error("Install the exact published refined starter GLB as the QA fixture and import it.")
  quit(2)
  return
 field=Scene.instantiate()
 root.add_child(field)
 current_scene=field
 layout=field.camp_layout
 await physics_frame
 await placement_context_ready()
 var room:=Node3D.new()
 room.name="QA_T11_Starter_Shelter"
 field.add_child(room)
 var imported:=gltf.generate_scene(state) as Node3D
 room.add_child(imported)
 var matches:=imported.find_children("*","MeshInstance3D",true,false)
 verify("one imported authored mesh",matches.size()==1)
 if matches.size()!=1:
  quit(3)
  return
 var mesh:=matches[0] as MeshInstance3D
 var aabb:=room.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
 var scale_factor:=PREVIEW_HEIGHT/aabb.size.y
 imported.scale=Vector3.ONE*scale_factor
 imported.position=-scale_factor*Vector3(aabb.get_center().x,aabb.position.y,aabb.get_center().z)
 var shell:=Rect2(Vector2(-aabb.size.x,-aabb.size.z)*scale_factor*.5,Vector2(aabb.size.x,aabb.size.z)*scale_factor)
 room.hide()
 for s in STAGES.size():
  for id:String in AUDIT_GROUPS[s]:open_site(id)
  for i in 10:await physics_frame
  var result:=choose(shell)
  if s<2:
   var slim:=Rect2(shell.position*(2.5/PREVIEW_HEIGHT),shell.size*(2.5/PREVIEW_HEIGHT))
   result["2.5m_height_geometry_only_passing"]=choose(slim).passing
  verify(STAGES[s]+": camp built",field.camp_active and layout.bounds().has_area())
  if s==STAGES.size()-1:verify("late fixture has all eight paid conveyor routes",result.observed_paid_conveyor_routes==8)
  var best:Dictionary=result.choice
  if not best.is_empty():best.at=str(best.at)
  scenes[STAGES[s]]=result
 var all:Dictionary=scenes.all_existing_offers
 var early_late:Array=scenes.first_expansion.passing_locations.filter(func(k):return k in all.passing_locations)
 var mid_late:Array=scenes.second_expansion.passing_locations.filter(func(k):return k in all.passing_locations)
 scenes["stable_site_intersections"]={"first_to_paid":early_late,"second_to_paid":mid_late}
 var placement_case:Dictionary=all if not all.choice.is_empty() else scenes.second_expansion
 if not mid_late.is_empty():verify("second expansion shares a stable site with the paid camp",true)
 verify("second-expansion candidate available",not placement_case.choice.is_empty())
 var geometrical_only:=true
 if not placement_case.choice.is_empty():
  var parts:Array=placement_case.choice.at.trim_prefix("(").trim_suffix(")").split(",")
  var at:=Vector2(float(parts[0]),float(parts[1]))
  var ledger_before:=construction_ledger()
  var layout_before:Dictionary=layout.snapshot()
  room.global_position=Vector3(at.x,0.,at.y)
  room.show()
  verify("mesh installed in isolated Level 1 scene",room.is_visible_in_tree())
  var actual:=mesh.global_transform*mesh.get_aabb()
  verify("mesh envelope ground aligned at provisional height",absf(actual.position.y)<.001 and absf(actual.size.y-PREVIEW_HEIGHT)<.001)
  scenes["installed_asset"]={"scale":scale_factor,"height":PREVIEW_HEIGHT,"shell_xz":str(shell),"ground_y":actual.position.y,"placement":str(at),"front_approach":str(doorstep(at,shell))}
  scenes["screen_projection"]=await frames_for(mesh,at,shell)
  verify("isolated placement debits nothing and adds no saved layout",construction_ledger()==ledger_before and layout.snapshot()==layout_before)
  for key:String in scenes.screen_projection:
   var row:Dictionary=scenes.screen_projection[key]
   if key.ends_with("1.0x"):verify("baseline mesh fits at "+key,row.within_view)
   elif key.ends_with("1.6x") or (key.begins_with("(1080,") and key.ends_with("2.0x")):
    verify("focus trial keeps mesh in frame at "+key,row.camera_focus_trial.mesh_fits_view)
    verify("focus trial keeps both subject envelopes inside safe view at "+key,row.camera_focus_trial.both_subject_envelopes_fit_safe_view)
    verify("focus trial avoids modeled HUD panels at "+key,not row.camera_focus_trial.hud_panel_envelope_overlap)
  scenes["inner_max_approach_alternatives"]=await approach_grid(mesh,at,shell)
  field.access.values.large_ui=true
  field._apply_hud_scale()
  field.opening_hud.reflow()
  for i in 32:await physics_frame
  scenes["large_ui_inner_max"]=trial_focus(mesh,true)
  var inner:Dictionary=scenes.screen_projection["(2184, 1968) at 2.0x"].camera_focus_trial
  verify("standard inner objective chip projection can fit without removing other modeled HUD",inner.reflow_probes.get("objective_144x48",{}).get("fit",false))
  verify("large inner objective chip projection can fit without removing other modeled HUD",scenes.large_ui_inner_max.reflow_probes.get("objective_144x48",{}).get("fit",false))
  await extra_projection_trials(mesh)
  field.access.values.large_ui=false
  field._apply_hud_scale()
  scenes["inner_max_focus_feasible_at_probe"]=inner.mesh_fits_view and inner.both_subject_envelopes_fit_safe_view and not inner.hud_panel_envelope_overlap
 await Session.drain_field_audio(self,field)
 field.queue_free()
 await process_frame
 print("T11_SHELTER_PLACEMENT "+JSON.stringify({"checks":checks,"candidate_sites":scenes,"qa_only":geometrical_only,"renderer":DisplayServer.get_name(),"godot":Engine.get_version_info().string,"live_build_changed":false}))
 quit(1 if checks.values().has(false) else 0)
