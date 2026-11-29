extends RefCounted
## This QA-only test controller is never loaded by the shipped scene.
const Contract = preload("res://qa_t11_single/synthetic_contract.gd")
const SITE := Vector3(-3.5,0,2.325)
const ARRIVAL := Vector2(-3.5,4.53893)
const RADIUS := .52
const DWELL_TICKS := 36
var adapter
var field
var eligible_ticks := 0
var trips := 0
var commits := 0
var reason := "unarmed"
var armed := false

func setup(world, sandbox_adapter, authorized: bool) -> void:
	field=world
	adapter=sandbox_adapter
	armed=authorized

func sample() -> void:
	if not armed or field.persist_blocked:
		return
	if not adapter.live.qa_single_completed.is_empty():
		reason="complete"
		return
	var xz := Vector2(field.actor.global_position.x,field.actor.global_position.z)
	if xz.distance_to(ARRIVAL)>RADIUS:
		eligible_ticks=0
		reason="outside exterior arrival"
		return
	if not field.opening_hud.camp_dock.tab.is_empty() or field.camp_layout.active or field.snow_truck.mounted:
		eligible_ticks=0
		reason="native HUD owns input"
		return
	if field.touch_id>=0 or Vector2(field.actor.velocity.x,field.actor.velocity.z).length()>.12:
		eligible_ticks=0
		reason="moving or touch held"
		return
	for kind: String in Contract.COST:
		if adapter.live.stored[kind]<Contract.COST[kind]:
			eligible_ticks=0
			reason="stored shortage"
			return
	eligible_ticks+=1
	reason="dwell"
	if eligible_ticks<DWELL_TICKS:
		return
	trips+=1
	var result:Dictionary=adapter.submit(Contract.expected_receipt())
	if result.status=="committed":
		# Keep native scene consumers pointed at the book they already own, and
		# expose the validated draft only after the native journal commits it.
		var previous = field.inventory
		if not previous.restore(adapter.live.snapshot()):
			reason="invariant: candidate not restorable"
			return
		adapter.live=previous
		field.last_good=field.field_save.committed_state.duplicate(true)
		commits+=1
		reason="durable completion"
	else:
		reason=result.status
	eligible_ticks=0
