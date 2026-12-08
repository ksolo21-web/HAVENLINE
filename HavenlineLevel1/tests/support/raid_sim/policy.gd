extends RefCounted

const ORDER = {"east": 0, "south": 1, "north": 2}
const TICK_MS := 50

var state := {"tick": -1, "next_ms": 0, "clear_since": -1, "help_gate": "", "counter": 0}
var gap_ms: int
var events: Array[Dictionary] = []

func _init(service_gap_ms := 1650) -> void:
	gap_ms = service_gap_ms

func step(tick: int, own_live: bool, own_due: int, remote: Array, reserve := false) -> Dictionary:
	assert(tick == int(state.tick) + 1)
	state.tick = tick
	if own_live:
		state.clear_since = -1
	elif state.clear_since < 0:
		state.clear_since = tick
	var due := own_due >= tick and own_due - tick <= 40
	var candidate := {}
	if not own_live and not due and tick - int(state.clear_since) >= 20:
		for gate: Dictionary in remote:
			if not gate.los or gate.reach > 13.0 or gate.count <= 0: continue
			if candidate.is_empty() or ranks_before(gate, candidate): candidate = gate
	var help_gate := ""
	if not candidate.is_empty() and tick - int(candidate.first) >= 10:
		help_gate = candidate.gate
	if state.help_gate != help_gate:
		if state.help_gate != "":
			var reason := "own_live" if own_live else ("own_due" if due else "range_los_or_dwell")
			events.append({"event": "tower_help_end", "tick": tick, "reason": reason})
			if own_live or due:
				events.append({"event": "tower_turn_back_delay_ms", "tick": tick, "delay_ms": 0})
		if help_gate != "":
			events.append({"event": "tower_help_start", "tick": tick, "gate": help_gate})
		state.help_gate = help_gate
	var target := "own" if own_live else help_gate
	if target == "" or tick * TICK_MS < int(state.next_ms) or (reserve and not own_live):
		return {}
	state.counter = int(state.counter) + 1
	state.next_ms = tick * TICK_MS + gap_ms
	return {"id": state.counter, "target": target, "tick": tick}

static func ranks_before(a: Dictionary, b: Dictionary) -> bool:
	if a.hp != b.hp: return a.hp < b.hp
	if a.count != b.count: return a.count > b.count
	return ORDER[a.gate] < ORDER[b.gate]
