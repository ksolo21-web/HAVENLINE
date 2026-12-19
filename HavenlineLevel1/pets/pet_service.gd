extends RefCounted
## A single replica, independent of any shop or provider identity.
const KEY := "pets_v1"
const Crew := preload("res://field_crew.gd")
const DOG := "pet_dog"
const OWL := "pet_owl"
static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/pets/w1_pets.json"))
var world
var inventory
var dog
var authority: RefCounted

func _init(book, host = null) -> void:
	inventory = book
	world = host

func state() -> Dictionary:
	var saved = inventory.world_state.get(KEY,{})
	return saved if saved is Dictionary else {}

func owned_pets() -> Array:
	var owned := []
	for id in [DOG,OWL]:
		if is_owned(id): owned.append(id)
	return owned

# A confirmed cache may predate this panel. Use the mission receipt, never
# the player's level alone. Offline exits stay pending until confirmation.
func _cache_owned(id: String) -> bool:
	var level := "3" if id == DOG else "7"
	var local: Dictionary = inventory.world_state.get("missions",{}).get("local",{})
	return (not inventory.world_state.get("pending_level_rewards",{}).has(level)
		and local.get("verified",{}).has(level) and local.get("claims",{}).has("level/" + level))

func is_owned(id: String) -> bool:
	if id not in [DOG, OWL]: return false
	if id == OWL and Crew.ever_owned_owl(inventory.settlement): return true
	var shop: Dictionary = inventory.world_state.get(inventory.STORE_KEY,{})
	return state().get(id,false) == true or shop.get("owned",{}).has(id) or _cache_owned(id)

func active_pet() -> String:
	var shop: Dictionary = inventory.world_state.get(inventory.STORE_KEY,{})
	var fallback: String = OWL if Crew.ever_owned_owl(inventory.settlement) else ""
	var id = state().get("active", shop.get("equipped",{}).get("pet",fallback))
	return id if id is String and is_owned(id) else ""

# Expose earned companions without a second checkout or forged purchase receipt.
func project_store(shop: Dictionary) -> void:
	for id in owned_pets(): shop.owned[id] = true
	var active := active_pet()
	if not active.is_empty(): shop.equipped.pet = active
	elif shop.equipped.get("pet") in [DOG,OWL]: shop.equipped.erase("pet")

# Store transactions and loadout switches are saved by the caller. Update the
# field selection in that same snapshot and switch models only on success.
func accept_store_selection(shop: Dictionary) -> void:
	var selected: String = shop.equipped.get("pet","")
	if selected not in [DOG, OWL]: selected = ""
	if selected == active_pet(): return
	var next := state().duplicate(true)
	next.active = selected
	inventory.world_state[KEY] = next

func grant_pet(id:String, source:String, receipt_id:String) -> bool:
	if id not in [DOG,OWL] or is_owned(id) or receipt_id.is_empty(): return false
	var next := state().duplicate(true)
	if next.get("receipt",{}).has(receipt_id): return false
	if source=="GM_ZERO_COST_CLAIM":
		if not authority or not authority.authorize_and_audit(receipt_id,id,source): return false
	elif source!=("level/3" if id==DOG else "level/7"): return false
	next.get_or_add("receipt",{})[receipt_id] = id
	next[id] = true
	inventory.world_state[KEY] = next
	return true

func confirmed(level:int, grants:Array, receipt:String) -> void:
	for row in grants:
		if row.get("kind")=="pet" and row.get("qty")==1:
			grant_pet(row.get("id",""),"level/"+str(level),receipt)

func equip(id:String) -> bool:
	if not is_owned(id): return false
	return _select(id)

func unequip() -> bool:
	return _select("")

func _select(id:String) -> bool:
	if active_pet()==id: return true
	var next := state().duplicate(true)
	next.active = id
	return _publish(next,true)

func apply_cosmetic(id:String, item:String) -> bool:
	if not is_owned(id): return false
	var next := state().duplicate(true)
	if item.is_empty(): next.erase(id+"_cosmetic")
	else: next[id+"_cosmetic"] = item
	return _publish(next,false)

func clear_cosmetic(id:String) -> bool:
	return apply_cosmetic(id,"")

func _publish(next:Dictionary, switch:bool) -> bool:
	if world and not world.settlement_loop.can_transact(): return false
	inventory.world_state[KEY] = next
	if switch and inventory.world_state.has(inventory.STORE_KEY):
		project_store(inventory.world_state[inventory.STORE_KEY])
	if world:
		world._persist_world()
		world.flush_saves()
		if switch: sync()
		return not world.persist_blocked
	return true

func sync() -> void:
	if not world: return
	var id := active_pet()
	if is_instance_valid(dog):
		dog.recall()
		dog.hide()
		dog.set_physics_process(false)
		dog.queue_free()
		dog = null
	world.owl.select_pet(id==OWL, is_owned(OWL) and not Crew.ever_owned_owl(inventory.settlement))
	if id==DOG:
		dog = load("res://pets/guardian.gd").new()
		world.add_child(dog)
		dog.install(world,self)

func interrupt() -> void:
	if is_instance_valid(dog): dog.recall()
	if world and world.owl and world.owl.pet_grant: world.owl.recall()

func hp() -> int:
	return clampi(int(state().get("dog_hp",catalog.power.hp)),0,catalog.power.hp)

func set_hp(value:int) -> void:
	var next := state()
	next.dog_hp = value
	inventory.world_state[KEY] = next
