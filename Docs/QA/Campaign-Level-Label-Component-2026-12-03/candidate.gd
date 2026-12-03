extends SceneTree
class HUD extends Control:
	class Supply extends Control:
		func measure() -> void: pass
	var chapter := true
	var level_continue := Button.new()
	var chapter_detail := Label.new()
	var operation := ProgressBar.new()
	var stock_row := Control.new()
	var shown_balances: Array[int] = []
	var shown_level := -1
	var recent_pickups := []
	var display_goods := {}
	var outputs := {}
	func _ready() -> void:
		for node in [level_continue,chapter_detail,operation,stock_row]:
			add_child(node)
		level_continue.text = "Preview Level 2  ›"
		for kind in ["cash","planks","blocks","meals"]:
			var cell := Supply.new()
			stock_row.add_child(cell)
			display_goods[kind]=cell
			var label := Label.new()
			cell.add_child(label)
			outputs[kind]=label
	func reflow() -> void: pass
	func settlement_status(journal: Dictionary, activity: float) -> void :
		if not chapter: return
		var totals: Array[int] = [int(journal.pocket_cash), int(journal.hand_products.planks), 
			int(journal.hand_products.blocks), int(journal.held_meal)]
		operation.value = activity
		if shown_balances == totals and shown_level == int(journal.level) and operation.visible == (activity > 0):
			return
		shown_balances = totals
		shown_level = int(journal.level)
		var heading: = "Camp  ·  Level %d" % shown_level
		var quantity: = {"cash": totals[0], "planks": totals[1], "blocks": totals[2], "meals": totals[3]}
		if recent_pickups.is_empty():
			chapter_detail.text = heading
			chapter_detail.accessibility_name = heading
		stock_row.visible = totals.max() > 0
		for kind: String in quantity:
			var amount: int = quantity[kind]
			var cell: Supply = display_goods[kind]
			cell.visible = amount > 0
			outputs[kind].text = str(amount)
			cell.accessibility_name = "%s %d" % [kind.capitalize(), amount]
			cell.measure()
		operation.visible = activity > 0
		reflow()
class Loop:
	var world
	var ready_value := true
	func ready() -> bool: return ready_value
	func sync() -> void:
		var journal: Dictionary = world.inventory.settlement
		world.opening_hud.level_continue.visible = ready() and not world.persist_blocked
		var follow := "Continue to Level %d" % (int(journal.level)+1)
		world.opening_hud.level_continue.text = follow
		world.opening_hud.level_continue.accessibility_name = follow
		world.opening_hud.settlement_status(journal,0)
		world.opening_hud.reflow()
var failed := 0
var count := 0
func _initialize() -> void: call_deferred("run")
func check(ok:bool, label:String) -> void:
	count+=1
	if not ok: failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func run() -> void:
	var fixed := "candidate" in OS.get_cmdline_user_args()
	for level in [1,3,7,10]:
		var panel := HUD.new()
		root.add_child(panel)
		var loop := Loop.new()
		loop.world = {"opening_hud":panel,"inventory":{"settlement":{"level":level,"pocket_cash":0,"held_meal":0,"hand_products":{"planks":0,"blocks":0}}},"persist_blocked":false}
		loop.sync()
		var heading := "Camp  ·  Level %d" % (level if fixed else 1)
		var follow := "Continue to Level %d" % (level+1) if fixed else "Preview Level 2  ›"
		check(panel.chapter_detail.text==heading and panel.chapter_detail.accessibility_name==heading,"heading on fresh HUD at level %d"%level)
		check(panel.level_continue.visible and panel.level_continue.text==follow,"continue on fresh HUD at level %d"%level)
		if fixed: check(panel.level_continue.accessibility_name==follow,"explicit assistive Continue label at level %d"%level)
		loop.world.persist_blocked=true
		loop.sync()
		check(not panel.level_continue.visible and loop.world.inventory.settlement.level==level,"save refusal hides button without changing shown ledger")
		panel.free()
	print("RESULT ",count-failed,"/",count)
	quit(int(failed>0))
