extends "res://tests/t11_shelter_inspection_camera.gd"
## Test-only profiler for the exact camera decorator. A single sample
## records scope time, not a rendered frame or a device performance result.
var prewarm:=false
var samples:Dictionary

func attach(world:Node,authored:MeshInstance3D,doorstep:Vector2)->void:
	var begin:=Time.get_ticks_usec()
	super(world,authored,doorstep)
	if prewarm:
		_mesh_projection(world.camera.global_basis)
	samples.attach_us.append(Time.get_ticks_usec()-begin)

func _strict_fit(player:Rect2,shelter:Rect2,view:Rect2,panels:Array[Rect2],want:Vector2)->Vector2:
	var begin:=Time.get_ticks_usec()
	var offset:=super(player,shelter,view,panels,want)
	samples.solve_us.append(Time.get_ticks_usec()-begin)
	return offset

func _mesh_projection(basis:Basis)->Rect2:
	var begin:=Time.get_ticks_usec()
	var builds:=projection_builds
	var bounds:=super(basis)
	var elapsed:=Time.get_ticks_usec()-begin
	if builds==projection_builds: samples.mesh_cached_us.append(elapsed)
	else: samples.mesh_build_us.append(elapsed)
	return bounds

func update(world,dt:float)->void:
	var before:=active
	var begin:=Time.get_ticks_usec()
	super(world,dt)
	# Keep transition/first build samples in the active set.
	var elapsed:=Time.get_ticks_usec()-begin
	if before or active:samples.active_us.append(elapsed)
	else:samples.ordinary_us.append(elapsed)
