extends SceneTree
const Enemy := preload("res://field_enemy.gd")
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition: failures.append(label)

func run() -> void:
	var player := Node3D.new()
	root.add_child(player)
	var pilferer := Enemy.new()
	pilferer.set_pressure_type("pilferer")
	root.add_child(pilferer)
	pilferer.configure(player)
	if not pilferer.sack_empty or not pilferer.sack_loaded:
		check(false, "Both sacks are attached to the pilferer")
	else:
		check(pilferer.sack_empty.visible and not pilferer.sack_loaded.visible, "Spawns empty")
		pilferer.grab_loot()
		check(pilferer.animator.current_animation == "Grab" and is_equal_approx(pilferer.timer, 1.60), "Grab animation plays once")
		pilferer.finish_grab(false)
		check(pilferer.sack_empty.visible and not pilferer.sack_loaded.visible, "Foiled grab stays empty")
		pilferer.grab_loot()
		pilferer.finish_grab(true)
		check(not pilferer.sack_empty.visible and pilferer.sack_loaded.visible, "Successful outcome shows loaded sack")
		check(pilferer.animator.current_animation == "Run" and is_equal_approx(pilferer.animator.speed_scale, .85), "Loaded flee runs at 0.85")
		pilferer.receive_hit(pilferer.hp)
		check(pilferer.sack_empty.visible and not pilferer.sack_loaded.visible and pilferer.animator.current_animation == "Death",
			"Death clears loaded art and plays the authored fall")
	print("PILFERER_SACKS ", JSON.stringify({"failures": failures}))
	pilferer.free()
	player.free()
	quit(int(not failures.is_empty()))
