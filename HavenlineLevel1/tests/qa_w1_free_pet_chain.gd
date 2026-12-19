extends "res://tests/qa_w1_l01_to_l10_chain.gd"
## Run all unchanged offline exit, debit, timer and restart checks with
## synthetic confirmation of just the two free caches between levels.
func play(stage:String) -> void:
	if not is_instance_valid(game): enter_field()
	if stage=="partial" and level in [4,8]:
		var previous := level-1
		var pending: Dictionary = game.inventory.world_state[game.settlement_loop.completion.PENDING_REWARDS]
		var grants: Array = json_at("res://tests/data/w1_level_complete_grants.json").levels[str(previous)].grants
		game.pets.confirmed(previous,grants,pending[str(previous)].exit_receipt_hash)
		require(game.pets.equip("pet_dog" if previous==3 else "pet_owl"),"equip confirmed cache")
	var current := level+1 if stage=="verify" else level
	var expected := "" if current<=3 else ("pet_dog" if current<=7 else "pet_owl")
	if stage=="verify" and level in [3,7]:
		expected = "" if level==3 else "pet_dog"
	require(game.pets.active_pet()==expected,"active companion at restart")
	await super.play(stage)
