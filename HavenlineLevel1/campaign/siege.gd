extends RefCounted
## Optional counterplay. No timers, inventory costs or live raid credits.
const ACTIONS := ["Brace","Dodge","Intercept"]
static var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign/encounters.json"))
var index := -1
var step := 0
var guard := 0
var note := ""
var response := "idle"

func begin(level: int, choice: int) -> bool:
	if choice < 0 or choice >= rules.encounters.size() or rules.encounters[choice][0] > level:
		return false
	index = choice
	step = 0
	guard = int(rules.guard)
	note = ""
	response = "idle"
	return true

func boss() -> bool:
	return index >= 0 and int(rules.encounters[index][0]) % 10 == 0 and rules.encounters[index][1] != "Ice Brute"

func move() -> Array:
	if index < 0 or guard <= 0 or won(): return []
	return rules.moves[rules.encounters[index][2][step]]

func won() -> bool:
	return index >= 0 and step == rules.encounters[index][2].size()

func counter(inventory, action: String) -> bool:
	var attack := move()
	if attack.is_empty() or action not in ACTIONS: return false
	if inventory.settlement.level < rules.encounters[index][0]: return false
	if attack[1] == action:
		response = "hit"
		step += 1
		note = "%s stopped." % attack[0]
	else:
		response = "strike"
		guard -= 1
		note = "%s broke your guard. Try %s." % [attack[0],attack[1]]
	if won():
		var journal := preload("res://campaign/records.gd").edit(inventory)
		var victories: Dictionary = journal.get_or_add("victories",{})
		victories[rules.encounters[index][1]] = true
		if boss():
			inventory.mission_book().grant_reward("siege",{"kind":"profile_badge","qty":1,"label":"Mark of Honor"},"frame")
	return true
