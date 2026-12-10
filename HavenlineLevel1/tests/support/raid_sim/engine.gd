extends RefCounted

const Policy = preload("policy.gd")
const Geometry = preload("geometry.gd")
const Stream = preload("prng.gd")
const TICK := 50
const SIDES := ["south","east","north"]

class Raider:
	var id: int
	var side: int
	var health: float
	var height: float
	var strike_at := -1
	var damage: int
	var windup_ticks: int
	var cycle_ticks: int
	var born: int
	var position: Vector3
	var shield: bool
	var eta := -1

var geometry: Geometry
var settings: Dictionary
var combat: Dictionary
var roster := []
var origins := PackedVector3Array()
var bases := PackedVector3Array()
var gates := PackedVector3Array()
var directions := PackedVector3Array()
var ray_cache := {}

var cfg: Dictionary
var remaining_hp: Array[int]
var trace: PackedInt32Array
var strikes: Dictionary
var clocks: Array[Policy]
var enemies: Array[Raider]
var flights: Array[Dictionary]
var events: Array[Dictionary]
var reached := []
var first_live := []
var rng: Stream
var player: Vector3
var focus := -1
var next_axe := 0
var own_delays: Array[int]
var eligible_at: Array[int]
var help_shots := 0
var own_during_help := 0
var declines := 0
var credited: Dictionary
var retain_events: bool

func _init(geo: Geometry, assumptions: Dictionary, rules: Dictionary) -> void:
	geometry = geo
	settings = assumptions.inputs
	combat = rules
	for row: Array in rules.raiders:
		for n in int(row[1]): roster.append(row)
	var rest: Array = settings.muzzle.value.rest_offset_xyz_m
	for row: Array in geo.fixture.towers:
		var base := Geometry.point(row[3])
		var gate := Geometry.point(geo.fixture.gates[row[2]])
		var horizontal := base.direction_to(gate)
		origins.append(base + horizontal*float(rest[0]) + Vector3.UP*float(rest[1]))
		bases.append(base)
		gates.append(gate)
	directions = PackedVector3Array([Vector3.BACK,bases[0].direction_to(gates[1]),Vector3.FORWARD])

func help_origin() -> Vector3:
	if cfg.has("arm"): return bases[0] + Vector3(cfg.arm[0],cfg.arm[1],cfg.arm[2])
	var rest: Array = settings.muzzle.value.rest_offset_xyz_m
	return bases[0] + directions[1]*float(rest[0]) + Vector3.UP*float(rest[1])

func run(waves: Array, options: Dictionary, seed_value := -1, keep_events := false) -> Dictionary:
	cfg = options
	rng = Stream.new(seed_value)
	retain_events = keep_events
	var hp: int = settings.starting_gate_hp.value
	remaining_hp = [hp,hp,hp]
	trace = PackedInt32Array([hp])
	strikes = {}
	clocks = []
	events = []
	credited = {}
	own_delays = [0,0,0]
	eligible_at = [-1,-1,-1]
	for i in SIDES.size(): clocks.append(Policy.new(int(settings.clock.value.effective_gap_ms)))
	player = gates[SIDES.find(waves[0][0])]
	focus = -1
	next_axe = 0
	help_shots = 0
	own_during_help = 0
	declines = 0
	var time := 0
	var failure := {}
	var wave_rows := []
	var future_south := false
	for wave in waves.size():
		future_south = false
		for later in range(wave+1,waves.size()):
			if "south" in waves[later]: future_south = true
		prepare(waves[wave],time,50 if waves.size() == 1 else (wave+1)*10)
		var start := time
		var wave_help := help_shots
		while true:
			var live := advance_to(time)
			advance_flights(time,false)
			var own := fire(time,live,future_south)
			advance_flights(time,true)
			player_step(time,live,seed_value >= 0)
			gate_attacks(time,live)
			trace.append(remaining_hp[0])
			for i in SIDES.size():
				if remaining_hp[i] <= 0 and failure.is_empty():
					failure = {"tick": time, "cause": "breach", "gate": SIDES[i], "overshoot": -remaining_hp[i]}
			var alive := live_remaining()
			for i in SIDES.size():
				if eligible_at[i] >= 0 and own[i] == false: finish_eligibility(i,time)
			if not failure.is_empty() or not alive: break
			if (time+1)*TICK >= int(combat.max_ms):
				failure = {"tick": time, "cause": "time_limit"}
				break
			time += 1
		time += 1
		var phase := {}
		for i in SIDES.size():
			phase[geometry.fixture.towers[i][1]] = maxi(0,int(clocks[i].state.next_ms)-time*TICK)
		wave_rows.append({"time_ms": (time-start)*TICK, "floors": floor_map(), "help_shots": help_shots-wave_help, "clock_remaining_ms": phase})
		if not failure.is_empty(): break
	var worst: int = remaining_hp.min()
	return {
		"passed": failure.is_empty(), "floor": worst, "worst_gate": SIDES[remaining_hp.find(worst)],
		"floors": floor_map(), "waves": wave_rows, "first_failure": failure,
		"time_ms": time*TICK, "help_shots": help_shots, "declines": declines,
		"own_gate_shots_during_help": own_during_help, "max_own_wait_ms": maxi(own_delays[0],maxi(own_delays[1],own_delays[2])),
		"turn_back_ms": 0, "actor_hp": settings.player.value.starting_pool_hp,
		"south_trace": trace, "south_strikes": strikes, "events": events
	}

func floor_map() -> Dictionary:
	return {"south":remaining_hp[0],"east":remaining_hp[1],"north":remaining_hp[2]}

func prepare(sides: Array, tick: int, level: int) -> void:
	enemies = []
	flights = []
	first_live = [-1,-1,-1]
	var count := roster.size() if level == 50 else int(settings.mr10_to_mr40_rosters.value[level/10-1])
	for i in count:
		var entry: Array = roster[i]
		var attack: Array = entry[4][0]
		var gate := i % sides.size()
		var enemy := Raider.new()
		enemy.id = tick*roster.size()+i
		enemy.side = SIDES.find(sides[gate])
		enemy.health = entry[2]
		enemy.height = entry[3]
		enemy.shield = String(entry[0]) == "shield_raider"
		enemy.damage = attack[3]
		enemy.windup_ticks = ceili(float(attack[0])*1000.0 / (60*TICK))
		enemy.cycle_ticks = ceili(float(attack[1])/TICK)
		var arrival: Dictionary = settings.arrival.value
		enemy.born = tick+int((i*int(arrival.spawn_stagger_ms)+gate*int(arrival.side_stagger_ms))/TICK)
		enemy.position = address(enemy,enemy.born)
		var travel_ticks := ceili(float(arrival.approach_m)/(float(arrival.speed_m_per_s)*TICK/1000.0))
		for offset in range(travel_ticks+1):
			if origins[enemy.side].distance_to(address(enemy,enemy.born+offset)) <= float(combat.reach):
				enemy.eta = enemy.born+offset
				break
		enemies.append(enemy)

func address(enemy: Raider, tick: int) -> Vector3:
	var start: Dictionary = settings.arrival.value
	var depth := maxf(0.0,float(start.approach_m)-maxi(0,tick-enemy.born)*float(start.speed_m_per_s)*TICK/1000.0)
	return gates[enemy.side]+directions[enemy.side]*depth+Vector3.UP*enemy.height

func advance_to(tick: int) -> Array:
	var live := [[],[],[]]
	for enemy in enemies:
		if enemy.health <= 0.0 or tick < enemy.born: continue
		enemy.position = address(enemy,tick)
		live[enemy.side].append(enemy)
	for i in SIDES.size():
		if live[i].is_empty(): first_live[i] = -1
		elif first_live[i] < 0: first_live[i] = tick
	return live

func opposed_eta(tick: int, source: String, queued_only: bool) -> int:
	var eta := 9223372036854775807
	for enemy in enemies:
		if enemy.side != 0 or enemy.health <= 0 or (queued_only and enemy.born <= tick): continue
		if source == "geometric":
			var outside := maxf(0, origins[0].distance_to(enemy.position)-float(combat.reach))
			eta = mini(eta,maxi(tick,enemy.born)+floori(outside*1000.0/(3.65*TICK)))
		elif enemy.eta >= tick:
			eta = mini(eta,enemy.eta)
	return -1 if eta == 9223372036854775807 else eta

func target(bodies: Array, origin: Vector3, tick: int, remote := false) -> Raider:
	var best: Raider
	var score := -INF
	for e: Raider in bodies:
		if e.health <= 0: continue
		var distance := origin.distance_to(e.position)
		if distance > float(combat.reach): continue
		if remote and cfg.has("arm") and bases[0].distance_to(e.position) > float(combat.reach): continue
		if remote and cfg.los == "geometry" and not clear_help(origin,e.position): continue
		var rank := -distance
		if cfg.get("priority",false):
			var eta := maxf(.15,float(e.windup_ticks if e.strike_at < 0 else maxi(0,e.strike_at-tick))*TICK/1000.0)
			rank = 1.5*e.damage+1.0/eta-.05*e.health-enemies.find(e)-(.0 if not e.shield else 1.25)-.25*e.damage
			if e.health <= bolt_damage(e): rank -= 2.0
		if rank > score:
			score = rank
			best = e
	return best

func clear_help(origin: Vector3, body: Vector3) -> bool:
	var key := [origin,body,cfg.has("arm")]
	if not ray_cache.has(key):
		ray_cache[key] = geometry.ray(origin,body).clear and (not cfg.has("arm") or not geometry.kiln_plan_hit(origin,body))
	return ray_cache[key]

func fire(tick: int, live: Array, future_south: bool) -> Array:
	var own_live := [false,false,false]
	for i in SIDES.size():
		var tower := clocks[i]
		var own := target(live[i],origins[i],tick)
		own_live[i] = own != null
		if own != null and eligible_at[i] == -1: eligible_at[i] = tick
		var candidate: Raider
		var remote := []
		var ready := ceili(float(tick*TICK+tower.gap_ms)/TICK)
		var reserve_eta := -1
		var reason := ""
		var remote_origin := Vector3.ZERO
		if i == 0 and own == null and cfg.help and cfg.los != "blocked":
			remote_origin = help_origin()
			candidate = target(live[1],remote_origin,tick,true)
			if candidate != null:
				remote.append({"gate":"east","los":true,"reach":remote_origin.distance_to(candidate.position),"count":live[1].size(),"hp":remaining_hp[1],"first":first_live[1]})
				if cfg.has("eta"):
					reserve_eta = opposed_eta(tick,cfg.eta,false)
					if reserve_eta >= 0 and reserve_eta < ready: reason = "own_eta"
				if cfg.get("guard",false) and (future_south or enemies.any(func(e): return e.side == 0 and e.health > 0.0)):
					reason = "future_south"
		var due := opposed_eta(tick,"scheduled",true) if i == 0 else -1
		var shot := tower.step(tick,own_live[i],due,remote,not reason.is_empty())
		if i == 0 and retain_events and not tower.events.is_empty():
			events.append_array(tower.events)
		tower.events.clear()
		if shot.is_empty():
			if not reason.is_empty() and tower.state.help_gate != "" and tick*TICK >= int(tower.state.next_ms):
				declines += 1
				event({"event":"help_declined","tick":tick,"own_eta_tick":reserve_eta,"next_ready_tick":ready,"reason":reason})
			continue
		var helped: bool = shot.target != "own"
		var enemy := candidate if helped else own
		if helped: help_shots += 1
		else:
			if tower.state.help_gate != "":
				own_during_help += 1
				event({"event":"own_gate_shots_during_help","tick":tick,"count":own_during_help})
			if eligible_at[i] >= 0:
				finish_eligibility(i,tick)
				eligible_at[i] = -2 # Await the end of this continuous eligibility interval.
		var suffix: Array = geometry.fixture.towers[i]
		var id := "%s/%d" % [suffix[1],shot.id]
		var record := {"event":"shot_fired","tick":tick,"tower_id":suffix[0],"clock_id":suffix[1],
			"target_gate":SIDES[enemy.side],"mode":"help" if helped else "own","bolt_id":id,"target_id":enemy.id}
		event(record)
		if cfg.timing == "at_shot":
			credit(id,enemy,tick)
		else:
			flights.append({"id":id,"target":enemy,"position":remote_origin if helped else origins[i],"until":tick+39,"fired":tick})
	for i in SIDES.size():
		if not own_live[i] and eligible_at[i] == -2: eligible_at[i] = -1
	return own_live

func finish_eligibility(tower: int, tick: int) -> void:
	own_delays[tower] = maxi(own_delays[tower],(tick-eligible_at[tower])*TICK)
	eligible_at[tower] = -1

func bolt_damage(enemy: Raider) -> int:
	return int(settings.bolt_damage.value.frontal_shield if enemy.shield else settings.bolt_damage.value.ordinary)

func credit(id: String, enemy: Raider, tick: int) -> void:
	assert(not credited.has(id))
	credited[id] = true
	enemy.health -= bolt_damage(enemy)
	event({"event":"bolt_impact","tick":tick,"bolt_id":id,"gate":SIDES[enemy.side],"target_id":enemy.id})

func advance_flights(tick: int, launches: bool) -> void:
	for index in range(flights.size()-1,-1,-1):
		var bolt := flights[index]
		if (int(bolt.fired)==tick) != launches: continue
		var enemy: Raider = bolt.target
		bolt.position = Vector3(bolt.position).move_toward(enemy.position,float(combat.bolt_speed)*TICK/1000.0)
		var arrived := Vector3(bolt.position).distance_squared_to(enemy.position) < .003
		if arrived and enemy.health > 0.0: credit(bolt.id,enemy,tick)
		if arrived or enemy.health <= 0 or tick >= int(bolt.until): flights.remove_at(index)

func player_step(tick: int, live: Array, seeded: bool) -> void:
	var choices := []
	for i in SIDES.size():
		if live[i].any(func(e): return e.health > 0): choices.append(i)
	if choices.is_empty(): return
	if focus not in choices:
		focus = choices[0]
		for other: int in choices:
			if player.distance_squared_to(gates[other]) < player.distance_squared_to(gates[focus]): focus = other
	player = player.move_toward(gates[focus],float(settings.player.value.movement_m_per_s)*TICK/1000.0)
	if tick*TICK < next_axe or not player.is_equal_approx(gates[focus]): return
	var contact: float = cfg.contact
	if seeded: contact = float(rng.draw() < int(contact*4294967296.0))
	for enemy: Raider in live[focus]:
		if enemy.health <= 0: continue
		enemy.health -= contact*float(settings.player.value.damage_per_contact)
		next_axe = tick*TICK+int(settings.player.value.contact_period_ms)
		break

func gate_attacks(tick: int, live: Array) -> void:
	for i in SIDES.size():
		var slots := 0
		for enemy: Raider in live[i]:
			if enemy.health <= 0.0 or enemy.position.distance_squared_to(gates[i]+Vector3.UP*enemy.height) > 1e-8: continue
			if slots >= int(settings.contact_slots.value): break
			slots += 1
			if enemy.strike_at < 0: enemy.strike_at = tick+enemy.windup_ticks
			if enemy.strike_at != tick: continue
			enemy.strike_at += enemy.cycle_ticks
			remaining_hp[i] -= enemy.damage
			if i == 0: strikes["%d/%d" % [enemy.id,tick]] = tick
			event({"event":"site_strike","tick":tick,"gate":SIDES[i],"hp":remaining_hp[i],"target_id":enemy.id})

func live_remaining() -> bool:
	for e in enemies:
		if e.health > 0.0: return true
	return false

func event(row: Dictionary) -> void:
	if retain_events: events.append(row)

static func south_delta(on: Dictionary, off: Dictionary) -> Dictionary:
	var a: PackedInt32Array = on.south_trace
	var b: PackedInt32Array = off.south_trace
	var tick_delta := 0
	for tick in maxi(a.size(),b.size()):
		tick_delta = mini(tick_delta,a[mini(tick,a.size()-1)]-b[mini(tick,b.size()-1)])
	var strike_delta := 0
	for run in [on,off]:
		for tick: int in run.south_strikes.values():
			strike_delta = mini(strike_delta,a[mini(tick+1,a.size()-1)]-b[mini(tick+1,b.size()-1)])
	return {"floor":int(on.floors.south)-int(off.floors.south),"per_tick":tick_delta,"at_strikes":strike_delta}
