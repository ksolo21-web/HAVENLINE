extends RefCounted


const GAP: = 0.57
const BOARD_ENTRY_Z: = 0.55
const BOARD_PICKUP_Z: = - 0.44
const STAGING_LIMIT: = 4
var tracks: Array[Curve3D] = []
var runs: Dictionary = {}
var receiver
var counter: Node3D

func install(network) -> void :
	counter = network.world.counter
	receiver = network.receiver
	var origin: = counter.global_position
	var board: = origin + Vector3( - 0.23, 1.088, BOARD_PICKUP_Z)
	var entry: = board
	entry.z = origin.z + BOARD_ENTRY_Z
	for column in (2 if receiver else 1):
		var track: = Curve3D.new()
		track.bake_interval = 0.035
		var source: Vector3 = network.counter_buffer_position(column)
		if receiver:
			var out: Vector3 = receiver.flow
			var turn: Vector3 = receiver.point(receiver.LENGTH + 0.08, 0.822, - 0.93)
			track.add_point(source, Vector3.ZERO, out * 0.32)
			track.add_point(turn, Vector3.BACK * 0.29, Vector3.FORWARD * 0.23)
			var return_belt: Vector3 = receiver.point(receiver.LENGTH - 0.34, 0.96, 1.02 - 2.42)
			track.add_point(return_belt, out * 0.23, - out * 0.32)
			var near_board: = Vector3(entry.x + out.x * 0.58, entry.y, return_belt.z)
			track.add_point(near_board, out * 0.3, - out * 0.29)
		else:
			var upstream: Vector3 = network.counter_buffer_position(1)
			var flow: = upstream.direction_to(source)
			track.add_point(source, Vector3.ZERO, flow * 0.15)
			var turn: = Vector3(source.x + flow.x * 0.24, 0.965, origin.z + 1.07)
			track.add_point(turn, Vector3.BACK * 0.16, Vector3.FORWARD * 0.15)
			var approach: = Vector3(lerpf(turn.x, entry.x, 0.57), 1.055, origin.z + 0.72)
			var tangent: = (entry - turn).normalized() * 0.19
			track.add_point(approach, - tangent, tangent)
		track.add_point(entry, Vector3.BACK * 0.22, Vector3.FORWARD * 0.26)
		track.add_point(board, Vector3.BACK * 0.26)
		tracks.append(track)

func retain_if_unchanged(previous) -> void :
	if not previous or tracks.size() != previous.tracks.size():
		return
	for i in tracks.size():
		var before: Curve3D = previous.tracks[i]
		var after: = tracks[i]
		for point in after.point_count:
			if not after.get_point_position(point).is_equal_approx(before.get_point_position(point)):
				return
	runs = previous.runs

func guide_paths() -> Array[PackedVector3Array]:
	var paths: Array[PackedVector3Array] = []
	for i in tracks.size():
		var track: = tracks[i]
		var last: = track.get_baked_length() - (BOARD_ENTRY_Z - BOARD_PICKUP_Z)

		if i > 0:
			last = _merge_distance(track)
		var path: = PackedVector3Array()
		var count: = ceili(last / 0.14)
		for step in count + 1:
			path.append(track.sample_baked(last * float(step) / count))
		paths.append(path)
	return paths

func _merge_distance(track: Curve3D) -> float:
	var merge: Vector3 = receiver.point(receiver.LENGTH + 0.08, 0.822, - 0.93)
	return track.get_closest_offset(merge)

func ready(sold: int, count: int) -> bool:
	for rank in count:
		var run: Dictionary = runs.get(sold + rank, {})
		if run.is_empty() or run.remaining > rank * GAP + 0.001:
			return false
	return true

func step(sold: int, available: int, dt: float, speed: float, requested: bool) -> void :
	for id: int in runs.keys():
		if id < sold:
			runs.erase(id)
	var previous: = - GAP
	for rank in mini(available, STAGING_LIMIT if receiver else 2):
		var id: = sold + rank
		if not runs.has(id):
			if not requested:
				break
			var slot: int = receiver.position_in_queue(rank, sold) if receiver else rank
			var source: Vector3 = counter.stock_position("meal", rank)
			var piece: Node3D = counter.meal_pile_piece(id)
			if not piece or not piece.visible or piece.global_position.distance_squared_to(source) > 1e-06:
				break
			var track: = tracks[slot % 2 if receiver else 0]
			var length: = track.get_baked_length() + source.distance_to(track.get_point_position(0))
			if length < previous + GAP:
				break
			runs[id] = {"track": track, "remaining": length, "source": source, 
				"position": source, "yaw": piece.global_rotation.y}
			previous = length
			continue
		var run: Dictionary = runs[id]
		var remaining: = maxf(run.remaining - speed * dt, previous + GAP)
		var track: Curve3D = run.track
		var curve_length: = track.get_baked_length()
		var entry: = track.get_point_position(0)
		var point: Vector3
		if remaining > curve_length:
			point = entry.move_toward(run.source, remaining - curve_length)
		else:
			point = track.sample_baked(curve_length - remaining)
		var motion: Vector3 = point - run.position
		if motion.length_squared() > 1e-06:
			var yaw: = atan2( - motion.z, motion.x)
			if absf(angle_difference(run.yaw, yaw)) > PI * 0.5:
				yaw += PI
			run.yaw = rotate_toward(run.yaw, yaw, dt * 8.0)
		run.position = point
		run.remaining = remaining
		previous = remaining
