extends RefCounted
## RXS-M-XS permutation on the 32-bit PCG state. Explicit masks keep the stream portable.
var state: int
func _init(seed_value: int) -> void:
	state = seed_value & 0xffffffff

func draw() -> int:
	state = (state * 747796405 + 2891336453) & 0xffffffff
	var word := (((state >> ((state >> 28) + 4)) ^ state) * 277803737) & 0xffffffff
	return (word >> 22) ^ word
