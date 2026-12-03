extends SceneTree
var field
var camera:Camera3D
var origin:=Vector2.ZERO
var touch_held:=false
var last_input:=Vector2.ZERO
func touch(id:int,pos:Vector2,pressed:bool)->void:
 var e:=InputEventScreenTouch.new()
 e.index=id
 e.position=pos
 e.pressed=pressed
 root.push_input(e,true)

func steer(direction:Vector2)->void:
 if direction.is_zero_approx():
  if touch_held:
   touch(0,origin,false)
   touch_held=false
   last_input=Vector2.ZERO
  return
 if not touch_held:
  touch(0,origin,true)
  touch_held=true
 if last_input.distance_to(direction)<.006: return
 var e:=InputEventScreenDrag.new()
 e.index=0
 e.position=origin+direction*82.
 e.relative=(direction-last_input)*82.
 e.screen_relative=e.relative
 root.push_input(e,true)
 last_input=direction

func drain(w):
 w.sound.stop_playback()
 for i in 12:
  OS.delay_msec(20)
  await process_frame

var checks := {}
var truck

func _initialize():
 if OS.has_environment("T10_OVERLAY"):ProjectSettings.load_resource_pack(OS.get_environment("T10_OVERLAY"))
 if not preload("res://opening_save.gd").new().configure(OS.get_cmdline_user_args()):quit(4);return
 run.call_deferred()

func _assert(key:String, predicate:bool) -> void:
    checks[key] = predicate
    if not predicate: print("FAILED TRUCK: ",key)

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

func _heading(direction: Vector3) -> Vector2:
    var right := camera.global_basis.x
    return Vector2(direction.dot(right), direction.dot(right.cross(Vector3.UP))).normalized()

func _hold(direction: Vector3,ticks:int) -> void:
    steer(_heading(direction))
    for count in ticks:await physics_frame
    steer(Vector2.ZERO)
    for count in 23:
        await physics_frame

func _key() -> void:
    var event := InputEventKey.new()
    event.physical_keycode = KEY_T
    event.pressed = true
    root.push_input(event,true)
    await physics_frame

func _blade_checks() -> void:
    var center: float = truck.BLADE_DEPTH
    var pine_at: Vector3 = truck.body.to_global(Vector3(0.,0.,center-.86))
    var bank_at: Vector3 = truck.body.to_global(Vector3(0.,0.,center-1.01))
    var wolf_at: Vector3 = truck.body.to_global(Vector3(0.,0.,center-.92))
    var side_at: Vector3 = truck.body.to_global(Vector3(.99,0.,center-.68))
    var miss_at: Vector3 = truck.body.to_global(Vector3(0.,0.,center-1.06))
    var pine := field.add_resource_source("truck-center-pine","wood",Vector2(pine_at.x,pine_at.z)) as Node3D
    var bank := field.add_resource_source("truck-center-bank","stone",Vector2(bank_at.x,bank_at.z)) as Node3D
    var side := field.add_resource_source("truck-side-pine","wood",Vector2(side_at.x,side_at.z)) as Node3D
    var miss := field.add_resource_source("truck-miss-pine","wood",Vector2(miss_at.x,miss_at.z)) as Node3D
    var wolf = field.encounters._add(wolf_at,true,998,wolf_at)
    var hp: int = wolf.hp
    var stone_before: int = truck.state().cargo.get("stone", 0)
    bank.cooldown = .25
    truck._sweep_blades()
    _assert("central leading edge chops a rooted pine",pine.strikes==3)
    _assert("central leading edge mines a bank",bank.phase=="mined" and field.lifecycle.cooling.has("truck-center-bank"))
    _assert("central leading edge damages a wolf once",wolf.hp==maxi(0,hp-truck.BLADE_DAMAGE))
    _assert("side blade still chops and a target beyond reach stays untouched",side.strikes==3 and miss.strikes==0)
    _assert("crushed stone yields six stone immediately", truck.state().cargo.get("stone", 0) == stone_before + 6)
    var next_at: Vector3 = truck.body.to_global(Vector3(.75, 0., center - .72))
    var next_bank = field.add_resource_source("truck-next-bank", "stone", Vector2(next_at.x, next_at.z))
    truck.drive(Vector2.ZERO, 1. / 60.)
    _assert("idle spinning blade hits a newly touching rock during a wolf cooldown", next_bank.phase == "mined" and wolf.hp == maxi(0, hp - truck.BLADE_DAMAGE))
    _assert("two consecutive crushes deliver twelve real stone", truck.state().cargo.get("stone", 0) == stone_before + 12)
    var saved = field.Inventory.new()
    _assert("truck stone is journaled with the harvest", saved.configure(field.Progress.offers()) and field.field_save.load_into(saved) == OK and saved.vehicle_state().cargo.get("stone", 0) == stone_before + 12)
    truck._sweep_blades()
    _assert("per-target cooldown prevents repeat damage and repeated stone", pine.strikes == 3 and wolf.hp == maxi(0, hp - truck.BLADE_DAMAGE) and truck.state().cargo.get("stone", 0) == stone_before + 12)
    for id in ["truck-center-pine","truck-center-bank","truck-side-pine","truck-miss-pine","truck-next-bank"]:
        field.unload_resource_source(id)
    field.encounters._remove(wolf)

func _check_vehicle_offer(id:String) -> void:
    var layout=field.camp_layout
    var mark:Node3D=field.offer_floors[id]
    var printed:Rect2=layout._plot_rect(mark,layout.xz(mark.global_position))
    var stand_query := PhysicsShapeQueryParameters3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.height=1.32
    capsule.radius=float(field.layout.actor_radius)
    stand_query.shape=capsule
    stand_query.collision_mask=1
    stand_query.exclude=[field.actor.get_rid()]
    _assert(id+" visible before payment",mark.is_visible_in_tree())
    var slot:=0
    for dir:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
        var pos:=printed.get_center()+dir*(printed.size*.5+Vector2.ONE*.27)
        var feet:=Vector3(pos.x,0,pos.y)
        stand_query.transform=Transform3D(Basis.IDENTITY,feet+Vector3.UP*.85)
        _assert(id+" clear usable approach "+str(dir),field.field_env.is_inside_camp(feet) and field.Reach.plot_distance(mark,feet)<.50 and field.get_world_3d().direct_space_state.intersect_shape(stand_query,1).is_empty())
        slot+=1
        var due:int=field.inventory.remaining(id).wood
        field.actor.global_position=feet
        field.previous_dry_position=feet
        field.actor.velocity=Vector3.ZERO
        field.carry.pickup("vehicle-offer-%s-%d"%[id,slot],"wood",feet)
        for frame in 160:
            await physics_frame
            if int(field.inventory.remaining(id).wood)==due-1:break
        _assert(id+" payment from approach "+str(dir),int(field.inventory.remaining(id).wood)==due-1 and not field.persist_blocked)
    print("VEHICLE OFFER ",id," ",mark.position)

func _gate_escape() -> void:
    var gate: Node3D = field.gates[0]
    truck.body.position = gate.to_global(Vector3(1.14,0.,-3.5))
    truck.body.rotation.y = gate.rotation.y + PI
    truck.drive_speed = 0.
    var inward := gate.global_basis.z
    await _hold(inward,65)
    var corner: Vector3 = gate.to_local(truck.body.position)
    await _hold(-inward,45)
    var cleared: Vector3 = gate.to_local(truck.body.position)
    _assert("returns steering control after contacting a gate corner",cleared.z < corner.z - 1.1)
    _assert("vehicle cannot shortcut through the pedestrian gate corner",corner.z < -.15)
    truck.body.position = truck.garage.to_global(Vector3(0,0,-4.8))
    truck.body.rotation.y = truck.garage.rotation.y
    truck.drive_speed = 0.

func run() -> void:
    field = load("res://field_opening.tscn").instantiate()
    root.add_child(field)
    camera = field.camera
    truck = field.snow_truck
    origin = root.get_visible_rect().size * Vector2(.30,.72)
    for count in 6:await physics_frame
    _assert("a fresh camp boots",not field.persist_blocked)
    _assert("garage and truck begin locked",not field.inventory.offer_open("snow_garage") and not field.inventory.offer_open("snow_truck"))
    for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:
        _assert("setup: "+id,_fund(id))
        if id=="center_hearth":
            for count in 14:await physics_frame
    _assert("truck stays locked until garage is built",field.inventory.offer_open("snow_garage") and not field.inventory.offer_open("snow_truck"))
    await _check_vehicle_offer("snow_garage")
    _assert("pay separate garage offer",_fund("snow_garage"))
    _assert("garage replaces a fence section and keeps both walk gates",field.layout.walls_xz.size()==7 and field.gates.size()==2 and truck.garage.visible)
    await physics_frame
    await _check_vehicle_offer("snow_truck")
    _assert("pay separate truck offer",_fund("snow_truck"))
    for count in 5:await physics_frame
    _assert("durable owned truck starts at full health",truck.state().purchases==1 and truck.state().hp==truck.MAX_HP and not field.persist_blocked)
    _assert("whole new truck is parked in the bay",truck.parked())
    field.actor.global_position = truck.body.position + Vector3(0,0,-1.9)
    await physics_frame
    await _key()
    _assert("mounted using player input",truck.mounted)
    await _hold(Vector3.BACK,100)
    print("SNOW TRUCK OUT ",truck.body.position, " door=",truck.opening, " hp=",truck.state().hp)
    _assert("normal thumbstick drives out through garage",truck.body.position.z>8. and not field.field_env.is_inside_camp(truck.body.position))
    var tire_prints := 0
    for chunk in field.tracks.chunks.values():
        for mark in chunk.marks:
            if mark.tire and not field.field_env.is_inside_camp(mark.p):tire_prints+=1
    _assert("moving truck leaves paired treads outside camp",tire_prints>=4)
    var drop_id := "truck-native-wood-1"
    field._place_drop(drop_id,"wood",truck.body.position,truck.body.position,0.,0.)
    for count in 23:await physics_frame
    _assert("ground pickup goes into truck, not player pack",truck.state().cargo.get("wood",0)==1 and field.inventory.carried.wood==0 and not field.drops.has(drop_id))
    var source_at := Vector2(truck.body.position.x,truck.body.position.z+3.32)
    var ore: Node3D = field.add_resource_source("truck-test-ore","metal",source_at)
    steer(_heading(Vector3.BACK))
    for count in 114:
        await physics_frame
        if field.lifecycle.cooling.has("truck-test-ore"):break
    steer(Vector2.ZERO)
    for count in 29:await physics_frame
    _assert("driven blades break a real metal bank",is_instance_valid(ore) and field.lifecycle.cooling.has("truck-test-ore"))
    _assert("all eight metal bundles go to truck exactly once",truck.state().cargo.get("metal",0)==8)
    # Drive past a second bank at speed and keep throttle held through the impact.
    # Cargo must arrive even after the truck has passed the fall zone.
    var next_stone_at: Vector3 = truck.body.to_global(Vector3(0., 0., -5.1))
    var driven_stone = field.add_resource_source("truck-driven-stone", "stone", Vector2(next_stone_at.x, next_stone_at.z))
    var carried_stone: int = truck.state().cargo.get("stone", 0)
    steer(_heading(-truck.body.global_basis.z))
    for count in 95:
        await physics_frame
        if field.lifecycle.cooling.has("truck-driven-stone"): break
    for count in 15: await physics_frame
    steer(Vector2.ZERO)
    _assert("normal throttle crushes and collects stone without a stop", driven_stone.phase == "mined" and truck.state().cargo.get("stone", 0) == carried_stone + 6)
    var stone_before_dock: int = field.inventory.stored.stone
    var stock_before: int=field.inventory.stored.wood
    var metal_before: int=field.inventory.stored.metal
    var inbound: Dictionary = truck.state().cargo.duplicate()
    steer(_heading(Vector3.FORWARD))
    for count in 260:
        await physics_frame
        if not truck.state().cargo.is_empty(): inbound = truck.state().cargo.duplicate()
        if truck.body.position.z<=2.85: break
    steer(Vector2.ZERO)
    for count in 46:await physics_frame
    print("SNOW TRUCK IN ",truck.body.position, " parked=",truck.parked()," door=",truck.opening)
    _assert("reverse returns into garage and parks",truck.parked())
    var parked_stock: Dictionary = field.inventory.stored.duplicate()
    print("DOCK STOCK ", parked_stock, " inbound=", inbound, " cargo=", truck.state().cargo)
    _assert("park transfers the entire cargo once", truck.state().cargo.is_empty()
        and parked_stock.wood == stock_before + int(inbound.get("wood", 0))
        and parked_stock.metal == metal_before + int(inbound.get("metal", 0))
        and parked_stock.stone == stone_before_dock + int(inbound.get("stone", 0))
        and parked_stock.stone >= stone_before_dock + carried_stone + 6
        and not field.persist_blocked)
    await _hold(Vector3.FORWARD,125)
    var limit: Rect2 = truck._garage_hull(truck.body.position,truck.body.basis)
    _assert("held throttle docks fully and stops at rear while mounted",truck.mounted and truck.parked() and limit.end.y <= truck.BAY_DEPTH+.002 and limit.end.y>=truck.BAY_DEPTH-.08)
    _assert("shutter closes after the entire vehicle clears the opening",is_zero_approx(truck.opening) and truck.door.collision_layer!=0)
    _assert("remaining docked cannot credit the same cargo again", field.inventory.stored == parked_stock)
    await _key()
    _assert("restored player controls and backpack",not truck.mounted and field.hero_model.visible and field.carry.rack.visible and field.actor.collision_layer!=0)
    field.inventory.vehicle_collect("truck-native-salvage","stone")
    var stock_stone: int=field.inventory.carried.stone
    truck.receive_damage(truck.MAX_HP)
    _assert("interior wreck retains salvage",truck.state().wreck=="inside" and truck.state().salvage.get("stone",0)==1)
    field.actor.global_position=truck.body.position+Vector3(0,0,-1.83)
    await physics_frame
    await _key()
    _assert("recover interior cargo exactly once",truck.state().salvage.is_empty() and field.inventory.carried.stone==stock_stone+1 and not field.persist_blocked)
    for kind in field.inventory.costs.snow_truck:
        for count in field.inventory.costs.snow_truck[kind]:
            field.inventory.collect("truck-replacement-%s-%d"%[kind,count],kind)
    _assert("affordable replacement at the garage",truck.repair_or_replace() and truck.state().hp==truck.MAX_HP and truck.state().purchases==2)
    field.actor.global_position=truck._exit_position()
    field.actor.velocity=Vector3.ZERO
    for frame in 4:await physics_frame
    await _key()
    _assert("can drive the replacement truck",truck.mounted)
    await _hold(Vector3.BACK,104)
    _assert("replacement is completely outside camp",truck.body.position.z > 8.)
    _blade_checks()
    await _gate_escape()
    _assert("replacement takes cargo before wreck",field.inventory.vehicle_collect("truck-native-lost","coal"))
    var fatal_contact := false
    for count in 48:
        if truck.damage_grace <= 0. and truck.receive_damage(truck.MAX_HP):
            fatal_contact = true
            break
        await physics_frame
    _assert("lethal contact applies after damage cooldown",fatal_contact)
    _assert("outside wreck loses cargo without salvage",truck.state().wreck=="outside" and truck.state().cargo.is_empty() and truck.state().salvage.is_empty() and truck.state().lost.get("coal",0)==1)
    _assert("save remains usable after all truck operations",not field.persist_blocked and not truck.mounted)
    var wreck_position:Vector3 = truck.body.position
    await _close_field()
    field = load("res://field_opening.tscn").instantiate()
    root.add_child(field)
    camera = field.camera
    truck = field.snow_truck
    for count in 6:await physics_frame
    _assert("outside loss survives cold reload",not field.persist_blocked and truck.state().wreck=="outside" and truck.state().lost.get("coal",0)==1 and truck.state().cargo.is_empty())
    _assert("outside wreck position survives cold reload",truck.body.position.distance_to(wreck_position)<.012 and not truck.mounted and field.hero_model.visible)
    await _close_field()
    print("SNOW_TRUCK_NATIVE ",JSON.stringify({"checks":checks}))
    quit(0 if checks.values().all(func(p):return p) else 1)

func _close_field() -> void:
    field.set_physics_process(false)
    field.carry.set_physics_process(false)
    await drain(field)
    field.queue_free()
    for count in 3:await process_frame
