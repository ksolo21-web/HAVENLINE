extends RefCounted

const Tower = preload("policy.gd")
var rows := {}

func remote(gate := "east", hp := 20, count := 1, reach := 12.9, los := true, first := 0) -> Dictionary:
	return {"gate": gate, "hp": hp, "count": count, "reach": reach, "los": los, "first": first}

func advance(tower: Tower, from: int, to: int, targets: Array, due := -1) -> Tower:
	for tick in range(from, to + 1):
		tower.step(tick, false, due, targets)
	return tower

func run() -> Dictionary:
	var east := [remote()]
	var a := advance(Tower.new(), 0, 19, east)
	rows["quiet 0.95 s is not ready"] = a.state.help_gate == ""
	a.step(20, false, -1, east)
	rows["quiet exactly 1.00 s can help"] = a.state.help_gate == "east"

	var late := [remote("east", 20, 1, 12.9, true, 11)]
	var b := advance(Tower.new(), 0, 20, late)
	rows["target presence 0.45 s is below dwell"] = b.state.help_gate == ""
	b.step(21, false, -1, late)
	rows["target presence exactly 0.50 s is eligible"] = b.state.help_gate == "east"
	rows["own arrival exactly 2.00 s blocks help"] = advance(Tower.new(), 0, 20, east, 60).state.help_gate == ""

	var d := advance(Tower.new(), 0, 19, east, 61)
	var flight := d.step(20, false, 61, east)
	rows["own arrival 2.05 s away can permit help"] = d.state.help_gate == "east"
	var phase: int = d.state.next_ms
	d.step(21, false, 61, east)
	rows["turn-back on threshold without waiting for shot"] = d.state.help_gate == ""
	rows["turn-back does not reset clock"] = d.state.next_ms == phase
	rows["in-flight bolt keeps old target"] = flight.get("target") == "east"
	advance(d, 22, 60, east, 61)
	var shot := d.step(61, true, -1, east)
	rows["next legal new shot at own threat"] = shot.get("target") == "own" and shot.get("tick") == 61

	var choose := func(candidates: Array): return advance(Tower.new(), 0, 20, candidates).state.help_gate
	rows["lower absolute HP wins before headcount"] = choose.call([remote("east",40,8),remote("north",20,1)]) == "north"
	rows["headcount breaks equal HP"] = choose.call([remote(),remote("north",20,8)]) == "north"
	rows["fixed order east, south, north breaks tie"] = choose.call([remote("north"),remote(),remote("south")]) == "east"
	rows["hold if highest-ranked eligible gate has not met its dwell"] = choose.call([remote("east",1,1,12.9,true,19),remote("north",10)]) == ""
	rows["body exactly at 13.00 m remains eligible"] = choose.call([remote("east",20,1,13)]) == "east"
	rows["body beyond 13.00 m is rejected"] = choose.call([remote("east",20,1,13.01)]) == ""
	rows["in-range body without LOS is rejected"] = choose.call([remote("east",20,1,12.5,false)]) == ""

	var original := advance(Tower.new(), 0, 19, east)
	var fired := [original.step(20,false,-1,east).tick]
	var restored := Tower.new()
	restored.state = JSON.parse_string(JSON.stringify(original.state))
	var same := true
	for tick in range(21,54):
		var left := original.step(tick,false,-1,east)
		var right := restored.step(tick,false,-1,east)
		same = same and left == right and original.state.next_ms == restored.state.next_ms
		if not left.is_empty(): fired.append(left.tick)
	rows["serialized phase, help mode, and bolt ids preserve new-fire sequence"] = same
	rows["one unchanged cooldown between bolts"] = fired == [20,53]
	return rows
