extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Profile = preload("res://opening_save.gd")
const Workshop = preload("res://tests/qa_workshop_profile.gd")
var field
var checks := {}

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_l02_repair_tutorial.gd"):
		run.call_deferred()

func expect(label: String, ok: bool) -> void:
	checks[label] = ok
	if not ok: push_error(label)

func buy(id: String) -> bool:
	if not Workshop.fund_legacy(field.inventory,[id]): return false
	field._finish_purchase(id)
	field.tutorial.refresh()
	return field.inventory.complete(id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not Profile.new().configure(args) or not Workshop.install_earned_start(args,2):
		quit(2)
		return
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	var tutorial = field.tutorial
	field.access.values.captions = true
	# Visit each real pad in the campaign's prerequisite order, including
	# the second works receipt when the drill needs it.
	tutorial.refresh()
	var before: Dictionary = field.inventory.snapshot().duplicate(true)
	field.plot_purchase.request_quote("east_wing")
	expect("Disconnected Gems checkout keeps the resource path and every balance",
		field.plot_purchase.message == field.plot_purchase.NOT_CONNECTED
		and field.plot_purchase.quote.is_empty() and not field.plot_purchase.confirm()
		and field.inventory.snapshot() == before and field.inventory.offer_open("L2_project_1"))
	expect("L2 begins with the works order", tutorial.active_step == "L2_project_1")
	expect("The works order leads to the drill", buy("L2_project_1") and tutorial.active_step == "quarry_drill")
	if field.inventory.offer_open("L2_project_2"):
		expect("The second works receipt keeps ordinary tender", buy("L2_project_2"))
	expect("The drill leads to the watchtower", buy("quarry_drill") and tutorial.active_step == "watchtower")
	expect("No damage lets the tutorial move on after the watchtower", buy("watchtower") and tutorial.active_step == "L2_serve")
	var raids = field.encounters.raids
	var sites = raids.sites
	raids.clock.begin_attack()
	expect("The southern gate can take a real damage receipt", raids.clock.damage("gate-south",1))
	raids.clock.end_attack(false,2400.0)
	field.actor.global_position = sites.repair_position("gate-south")
	sites.update_notice(0.0)
	tutorial.refresh()
	expect("The next repair tip highlights the living repair pad", is_instance_valid(sites.repair_pad)
		and tutorial.active_step == "repair" and tutorial.target == sites.repair_pad
		and tutorial.caption == "Repair damaged buildings. Repairs cost wood and stone by damage.")
	tutorial.finish()
	tutorial.refresh()
	expect("Skipping the tutorial hides repair tips", tutorial.finished() and tutorial.active_step.is_empty())
	field.inventory.world_state.erase(tutorial.FINISHED_KEY)
	field.inventory.settlement.level = 3
	tutorial.refresh()
	expect("The repair tip remains hidden at L3",tutorial.active_step.is_empty())
	print("L2_REPAIR_TUTORIAL ",JSON.stringify(checks))
	await Session.drain_field_audio(self,field)
	quit(int(checks.values().has(false)))
