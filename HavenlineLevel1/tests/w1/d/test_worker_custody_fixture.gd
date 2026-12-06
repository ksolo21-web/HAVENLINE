extends SceneTree

const Lab := preload("res://w1/camp/worker_custody_fixture.gd")
const A := "world_01/6/survivor_recruit"
const B := "world_01/14/survivor_recruit"
const NONE := "world_01/22/survivor_recruit"
# Intentionally identical opening balances: actor binding, not amounts, must reject a swap.
const STOCK := {"wood": 15, "meat": 9}
const ROSTER := {A: STOCK, B: STOCK}
var passed := 0
var failed := 0


func check(label: String, ok: bool) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("%s %s" % ["PASS" if ok else "FAIL", label])


func fixture() -> RefCounted:
	var model := Lab.new()
	model.configure(ROSTER)
	return model


func _initialize() -> void:
	var model := fixture()
	check("unearned worker cannot create or read custody", not model.reserve(NONE, "task-1", "wood", 1)
		and model.balances(NONE, "wood").is_empty())
	check("one worker reserves wood; same local op label can hold meat on the other",
		model.reserve(A, "task-1", "wood", 6) and model.reserve(B, "task-1", "meat", 7))
	check("separate resource and worker sources", model.balances(A, "meat").source == 9
		and model.balances(B, "wood").source == 15)
	check("movement changes only the chosen scoped worker", model.move(A, "task-1", "dispatch")
		and model.balances(A, "wood").transit == 6 and model.balances(B, "meat").reserved == 7)
	check("one worker paused with intact payload", model.set_paused(A, true)
		and not model.move(A, "task-1", "arrive") and model.balances(A, "wood").transit == 6)
	check("second worker continues while first paused", model.move(B, "task-1", "dispatch")
		and model.move(B, "task-1", "arrive") and model.move(B, "task-1", "credit"))
	var saved: Variant = bytes_to_var(var_to_bytes(model.snapshot()))
	var cold := fixture()
	var swapped: Dictionary = saved.duplicate(true)
	swapped.slots[A] = saved.slots[B].duplicate(true)
	swapped.slots[B] = saved.slots[A].duplicate(true)
	var pristine: Dictionary = cold.snapshot()
	check("wrong worker payload binding held atomically even with identical opening stock",
		not cold.restore(swapped) and cold.snapshot() == pristine)
	var removed: Dictionary = saved.duplicate(true)
	removed.slots.erase(B)
	check("incomplete roster restore denied atomically", not cold.restore(removed) and cold.snapshot() == pristine)
	check("exact saved scoped payloads restore", cold.restore(saved) and cold.snapshot() == saved)
	check("paused and credited statuses both survive reconstruction",
		not cold.move(A, "task-1", "arrive") and cold.balances(A, "wood").transit == 6
		and cold.balances(B, "meat").credited == 7)
	check("credited worker's duplicate cannot credit again", cold.move(B, "task-1", "credit")
		and cold.balances(B, "meat").credited == 7)
	check("a resumed first worker can finish without rewriting the second",
		cold.set_paused(A, false) and cold.move(A, "task-1", "arrive") and cold.move(A, "task-1", "credit")
		and cold.balances(A, "wood").credited == 6 and cold.balances(B, "meat").credited == 7)
	check("older snapshot cannot overwrite existing custody", not cold.restore(saved)
		and cold.balances(A, "wood").credited == 6)
	for scope in ROSTER:
		for kind in STOCK:
			var total := 0
			for amount: int in cold.balances(scope, kind).values():
				total += amount
			check("conservation for %s %s" % [scope, kind], total == STOCK[kind])
	print("W1_LANE_D_WORKER_CUSTODY %d pass, %d fail (no live roster, cash or save)" % [passed, failed])
	quit(1 if failed else 0)
