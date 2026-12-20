extends Node3D
## Mining surface used by the starter quarry and streamed mineral deposits.
const STONE_BANK := preload("res://assets/reference_forest/mine-stone.glb")
const BANK_SCALE := 1.156
const ROCK_ID := "stone-a"
const MIN_REACH := 0.52
const MAX_REACH := 1.65
const MIN_FACING_DOT := 0.80
const CONTACT_COOLDOWN := 0.32
const RETURN_SECONDS := 0.45
var phase := "seated"
var strikes := 0
var last_sequence := 0
var cooldown := 0.0
var _mesh: MeshInstance3D

var fracture := preload("res://mining_break.gd").new()
var bank_body: StaticBody3D

func attach_bank_body() -> void:
	bank_body = StaticBody3D.new()
	bank_body.name = "MineableBankBody"
	var collision := CollisionShape3D.new()
	collision.shape = _mesh.mesh.create_trimesh_shape()
	bank_body.add_child(collision)
	_mesh.add_child(bank_body)

func set_bank_active(available: bool) -> void:
	if bank_body:
		bank_body.collision_layer = 1 if available else 0

func set_size(factor: float) -> void:
	_mesh.scale = Vector3.ONE * factor
	_mesh.position.y = -_mesh.mesh.get_aabb().position.y * factor

func restore_strikes(count: int) -> void:
	strikes = count
	if bank_body:
		fracture.show_contacts(_mesh,count)

func set_available(available: bool) -> void:
	phase = "seated" if available else "mined"
	strikes = 0 if available else 3
	_mesh.visible = available
	set_bank_active(available)
	if bank_body: fracture.show_contacts(_mesh,0)
	if available:
		fracture.clear()
		cooldown = 0.0
		set_size(1.0)

func show_return(remaining: float) -> void:
	# The bank rises from the ground on the same clock that owns its collision.
	_mesh.visible = remaining < RETURN_SECONDS
	if _mesh.visible:
		set_size(lerpf(0.02, 1.0, smoothstep(0.0, RETURN_SECONDS, RETURN_SECONDS - remaining)))

func build() -> void:
	var mount := Node3D.new()
	add_child(mount)
	mount.scale = Vector3.ONE * BANK_SCALE
	var stone := STONE_BANK.instantiate() as Node3D
	mount.add_child(stone)
	_mesh = stone as MeshInstance3D
	if _mesh == null:
		_mesh = stone.find_children("*","MeshInstance3D",true,false)[0]
	set_size(1.0)
	var warm_kind: String = get_meta("resource_kind", "stone") if has_meta("resource_kind") else "stone"
	fracture.prime(_mesh, warm_kind)

func can_address(feet: Vector3, facing: Vector3) -> bool:
	if phase != "seated":
		return false
	var to_target := global_position - feet
	to_target.y = 0.0
	var planar := Vector3(facing.x, 0, facing.z)
	if to_target.length() < 0.001 or planar.length() < 0.001:
		return false
	var dist := to_target.length()
	return dist >= MIN_REACH and dist <= float(get_meta("orbit_reach", MAX_REACH)) and planar.normalized().dot(to_target.normalized()) >= MIN_FACING_DOT

func strike(source: String, sequence: int, feet: Vector3, facing: Vector3, surface_contact := false, strength := 1, ignore_cooldown := false) -> bool:
	if source != ROCK_ID or sequence <= last_sequence:
		return false
	last_sequence = sequence
	if (not ignore_cooldown and cooldown > 0.0 and strength < 3) or phase != "seated" or (not surface_contact and not can_address(feet, facing)):
		return false
	cooldown = CONTACT_COOLDOWN
	strikes = mini(3,strikes + clampi(strength,1,3))
	if bank_body:
		fracture.show_contacts(_mesh,strikes)
	if strikes >= 3:
		phase = "mined"
		if bank_body and has_meta("resource_kind"):
			fracture.separate(_mesh,get_meta("resource_kind"))
		if _mesh:
			_mesh.hide()
		set_bank_active(false)
	return true

func advance(dt: float) -> void:
	fracture.advance(dt)
	cooldown = maxf(cooldown - clampf(dt, 0.0, 0.04), 0.0)
