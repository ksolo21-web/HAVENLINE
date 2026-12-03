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
    truck.attack_delay = 0.
    truck._sweep_blades()
    _assert("central leading edge chops a rooted pine",pine.strikes==3)
    _assert("central leading edge mines a bank",bank.phase=="mined" and field.lifecycle.cooling.has("truck-center-bank"))
    _assert("central leading edge damages a wolf once",wolf.hp==hp-5)
    _assert("side blade still chops and a target beyond reach stays untouched",side.strikes==3 and miss.strikes==0)
    truck._sweep_blades()
    _assert("blade cooldown prevents a duplicate hit",pine.strikes==3 and wolf.hp==hp-5)
    for id in ["truck-center-pine","truck-center-bank","truck-side-pine","truck-miss-pine"]:
        field.unload_resource_source(id)
    field.encounters._remove(wolf)
    truck.attack_delay = 0.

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
    field=load("res://field_opening.tscn").instantiate()
    root.add_child(field)
    camera=field.camera
    truck=field.snow_truck
    origin=root.get_visible_rect().size*Vector2(.30,.72)
    for i in 6: await physics_frame
    for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","snow_garage","snow_truck"]:
        _assert("paid "+id,_fund(id))
        if id=="center_hearth":
            for i in 14:await physics_frame
    for i in 5:await physics_frame
    field.actor.global_position=truck.body.position+Vector3(0,0,-1.9)
    await physics_frame
    await _key()
    _assert("driver mounted through normal control",truck.mounted)
    for skew:float in [-.8,.8]:
        truck._set_parked_transform()
        truck.drive_speed=0.
        await _hold(Vector3(skew,0,1).normalized(),150)
        var location:Vector3=truck.garage.to_local(truck.body.position)
        _assert("diagonal joystick fully clears garage "+str(skew),location.z < -truck.FRONT)
        print("EXIT ",skew," ",location)
    for skew:float in [-1.7,1.7]:
        truck.body.position=truck.garage.to_global(Vector3(skew,0,-4.3))
        truck.body.rotation.y=truck.garage.rotation.y+.43*signf(skew)
        truck.drive_speed=0.
        for i in 300:
            var delta:Vector3=truck.garage_return_park()-truck.body.position
            if delta.length()<.23:break
            steer(_heading(delta.normalized()))
            await physics_frame
        steer(Vector2.ZERO)
        for i in 38:await physics_frame
        _assert("angled return parks and closes shutter "+str(skew),truck.parked() and truck.door.collision_layer!=0)
        print("ENTRY ",skew," ",truck.garage.to_local(truck.body.position))
    await _close_field()
    print("SNOW_TRUCK_DIAGONAL ",JSON.stringify(checks))
    quit(0 if checks.values().all(func(p):return p) else 1)

func _close_field() -> void:
    field.set_physics_process(false)
    field.carry.set_physics_process(false)
    await drain(field)
    field.queue_free()
    for count in 3:await process_frame
