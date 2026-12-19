extends StaticBody3D
## The three paid receipts own the frame, firebox and curing rack. Rebuild
## from those receipts on load or rollback. There is no second food ledger.
const Catalog = preload("res://field_camp_catalog.gd")
const Art = preload("res://field_art.gd")
const FRAME := ["Floor","WholeRightPost","StarterRope","RightPostRope"]
const WALLS := ["BackWall","LeftWall","BackArmor","LeftDetail"]
const CANOPY := ["Roof","Gables","Track","RoofStuds"]
var footprint: Rect2
var stage := 0
var rack: Node3D
var smoke: GPUParticles3D
var shell: Node3D

func install(world) -> void:
	name = "Smokehouse"
	var site := Catalog.slot(Catalog.plan(world.inventory.settlement.level),"process.smokehouse")
	var center := Catalog.point(site.xz)
	var size := Catalog.point(site.size)
	footprint = Rect2(center-size*0.5,size)
	position = Vector3(center.x,0,center.y)
	world.add_child(self)
	var guard := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(size.x,2.3,size.y)
	guard.shape = bounds
	guard.position.y = bounds.size.y*0.5
	add_child(guard)
	shell = load("res://assets/storage_house/camp_storehouse.glb").instantiate()
	shell.name = "TimberFrame"
	shell.scale = Vector3(0.73,0.95,0.73)
	for part in shell.get_children():
		if String(part.name) not in FRAME + WALLS + CANOPY: part.free()
	add_child(shell)

func sync(world, paid: int, smoking: bool) -> void:
	if stage != paid:
		for part in shell.get_children():
			var key := String(part.name)
			part.visible = key in FRAME or (key in WALLS and paid >= 2) or paid == 3
		if paid >= 2 and not has_node("Firebox"):
			var stove := Node3D.new()
			stove.name = "Firebox"
			add_child(stove)
			stove.position = Vector3(-0.18,0.16,-0.05)
			world.model(load("res://assets/field_camp/furnace.glb"),stove,1.03)
		if paid == 3 and not rack: _hang_rack(world)
		stage = paid
	if rack:
		rack.visible = smoking
		smoke.emitting = smoking

func _hang_rack(world) -> void:
	# Hang the same cooked cuts from the exposed crossbar. Reuse the
	# kitchen stack's particle resources, never the kitchen's live emitter.
	rack = Node3D.new()
	rack.name = "CuringRack"
	add_child(rack)
	for index in 6:
		var strip := Art.make("meal",0.60)
		strip.scale = Vector3(1,0.44,0.43)
		strip.rotation.z = -PI*0.5
		strip.position = Vector3(-0.87+index*0.31,1.41,0.91)
		rack.add_child(strip)
	smoke = world.lakeshore.smoke.duplicate()
	smoke.position = Vector3(0.0,2.69,0.0)
	add_child(smoke)

# One normal meal portion, cut into strips. The counter commits its usual
# atomic stock and cash receipt only at the hand-off, even after interruption.
func portion() -> Node3D:
	var bundle := Node3D.new()
	bundle.name = "Jerky"
	for i in 3:
		var slice := Art.make("meal")
		slice.scale = Vector3(1,0.48,0.32)
		slice.position.z = (i-1)*0.092
		bundle.add_child(slice)
	return bundle
