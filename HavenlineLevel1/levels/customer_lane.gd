extends Node3D
## Two short approaches converge on the original west hatch. Waiting places
## are visitors only. The market still reserves and charges one order at a time.
const EXTRA_PLACES := 2
const SEPARATION := 0.70
const EXIT_OFFSET := 0.96
var stage := 0
var waiting := 0
var delay := 0.0

func install(counter, paid: int) -> void:
	name = "CustomerLane"
	counter.add_child(self)
	position = counter.customer_point.position
	stage = paid
	# Reuse the storehouse's textured timber entry boards under the guests.
	# Only hold the mesh. None of its parent building enters the field.
	var building: Node3D = load("res://assets/storage_house/camp_storehouse.glb").instantiate()
	var apron: Mesh = building.get_node("Apron").mesh
	building.free()
	var bounds := apron.get_aabb()
	for row in paid:
		for side in 2:
			var boards := MeshInstance3D.new()
			boards.mesh = apron
			boards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			boards.scale = Vector3((SEPARATION - 0.03) / bounds.size.x, 0.32, (counter.SPACING - 0.02) / bounds.size.z)
			var at := Vector3(offset(side), 0.022, (row + 1) * counter.SPACING)
			boards.position = at - boards.scale * Vector3(bounds.get_center().x,bounds.end.y,bounds.get_center().z)
			add_child(boards)

func offset(order: int) -> float:
	return SEPARATION * (0.5 if order % 2 == 0 else -0.5)

func slot(counter, index: int, order: int) -> Vector3:
	if index == 0: return position
	return position + Vector3(offset(order),0.0,(1 + (index-1)/2) * counter.SPACING)

func schedule(counter, dt: float, remaining: int, interval: float) -> void:
	# A sale already committed is on its way out. It no longer counts
	# against the remaining deliveries but still occupies a visible place.
	var live: int = counter.queue.size() - int(counter.sale_committed)
	var places: int = mini(counter.queue_capacity() + EXTRA_PLACES,remaining)
	waiting = mini(waiting, maxi(0,places - live))
	delay = maxf(0.0, delay - dt)
	if live + waiting < places and delay <= 0:
		waiting += 1
		delay = interval

func reset() -> void:
	waiting = 0
	delay = 0.0
