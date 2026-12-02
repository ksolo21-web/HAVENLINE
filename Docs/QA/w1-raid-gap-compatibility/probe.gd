extends SceneTree
const LEGACY := preload("legacy.gd")
const RETUNE := preload("constants_only.gd")
const COMPAT := preload("compat_fixture.gd")

func quiet_at(seconds:float)->Dictionary:
	var clock = LEGACY.new()
	clock.begin_attack()
	clock.end_attack(false,seconds)
	return clock.snapshot()

func _initialize()->void:
	var low=quiet_at(3000.)
	var high=quiet_at(3300.)
	var mid=quiet_at(3175.)
	var revised=RETUNE.new()
	revised.begin_attack()
	revised.end_attack(false,3300.)
	var invalid=high.duplicate()
	invalid.seconds_left=3301.
	var recovered=COMPAT.new()
	var checks={
		"legacy 3000 and 3300 snapshots are valid":LEGACY.new().restore(low) and LEGACY.new().restore(high),
		"constants-only reschedules fresh successful quiet gaps at new cap":revised.seconds_left==3000.,
		"constants-only admits exactly 3000 remaining":RETUNE.new().restore(low),
		"constants-only rejects legitimate legacy 3175 and 3300":not RETUNE.new().restore(mid) and not RETUNE.new().restore(high),
		"separate persisted cap admits legacy 3175 without resetting":recovered.restore(mid) and recovered.seconds_left==3175. and recovered.raids_started==1,
		"separate persisted cap rejects 3301":not COMPAT.new().restore(invalid)
	}
	var first:String=recovered.advance(3174.,true,true,func():return "gate-east")
	var second:String=recovered.advance(1.,true,true,func():return "gate-east")
	checks["legacy countdown reaches one five-minute warning at original deadline"]=first.is_empty() and second=="warning" and recovered.seconds_left==300.
	print(JSON.stringify(checks))
	quit(1 if checks.values().has(false) else 0)
