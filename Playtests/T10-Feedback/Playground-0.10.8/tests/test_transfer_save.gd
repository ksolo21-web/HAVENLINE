extends SceneTree
## 0.10.8 regression for item 5: a transfer counts pieces in memory and the
## profile is written once at the end; flight timing is untouched.
const Scheduler = preload("res://field_save.gd").SaveScheduler
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
var failures: Array[String] = []
var fake_now := 0
class FakeStore:
	var committed_state := {}
	var calls := 0
	func commit(inv) -> int:
		calls += 1
		committed_state = inv.snapshot()
		return OK
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)
func capture_of(inv: Inventory) -> Callable:
	return func(): return {"costs": inv.configured_costs.duplicate(true), "state": inv.snapshot().duplicate(true)}
func pump(s: Scheduler, inv: Inventory) -> void:
	s.poll(capture_of(inv))
	if s.busy(): s.flush(capture_of(inv))

func _initialize() -> void:
	var inv := Inventory.new()
	inv.configure(Progress.offers())
	var store := FakeStore.new()
	var s := Scheduler.new()
	s.configure(store, func(): return fake_now)
	# 24 pieces, one every 120 ms (2.9 s transfer).
	s.hold(true)
	for piece in 24:
		fake_now = piece * 120
		inv.collect("piece-%d" % piece, "wood")
		s.request()
		pump(s, inv)
	check(store.calls == 0, "no disk write while the transfer is in flight (got %d)" % store.calls)
	fake_now += 16
	s.hold(false)
	pump(s, inv)
	check(store.calls == 1, "exactly one write when the transfer ends")
	check(store.committed_state.collected.size() == 24, "that write holds all 24 pieces")
	# Pause/close mid-transfer still writes.
	s.hold(true)
	inv.collect("piece-pause", "wood")
	s.request()
	s.flush(capture_of(inv))
	check(store.calls == 2 and store.committed_state.collected.size() == 25, "pause/close flush writes even during a transfer")
	# Very long transfer: crash-safety save after MAX_HOLD_MSEC.
	s.hold(false)
	s.hold(true)
	var start := fake_now
	var saved_at := -1
	for i in 120:
		fake_now = start + i * 100
		inv.collect("long-%d" % i, "wood")
		s.request()
		var before := store.calls
		pump(s, inv)
		if saved_at < 0 and store.calls > before: saved_at = fake_now - start
	check(saved_at >= Scheduler.MAX_HOLD_MSEC and saved_at < Scheduler.MAX_HOLD_MSEC + 1000, "a transfer longer than %d ms still saves (at %d ms)" % [Scheduler.MAX_HOLD_MSEC, saved_at])
	# Same speed: only the save path changed; flight code is the 0.10.7 code.
	var carry := FileAccess.get_file_as_string("res://field_carry.gd")
	check(carry.contains("var flights: Array[Dictionary] = []") and not carry.contains("save_scheduler"), "carry flight timing untouched by the save change")
	var opening := FileAccess.get_file_as_string("res://field_opening.gd")
	check(opening.contains("save_scheduler.hold(_transfer_in_flight())"), "opening holds saves while a transfer is in flight")
	# Kaleb 9:13: transfer speed stays as shipped in 0.10.7.
	var Carry = load("res://field_carry.gd")
	check(is_equal_approx(Carry.HOPPER_SPACING, 2.0 / 60.0), "HOPPER_SPACING unchanged at 2/60 s (%s)" % Carry.HOPPER_SPACING)
	print("TRANSFER ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
