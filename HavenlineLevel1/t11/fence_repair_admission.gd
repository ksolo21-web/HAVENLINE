extends RefCounted
## Proposed player-side admission for the two breachable east fence panels.
## Caller must acquire the native save boundary after admission and recheck
## before committing. This helper never changes balances, HP or collisions.
const RepairProjection := preload("res://t11/partial_repair_projection.gd")
const EAST_PANELS := ["fence-east-north", "fence-east-south"]

static func evaluate(world, sites, checkpoint:Dictionary, confirmed:Dictionary) -> Dictionary:
	var site:Variant=confirmed.get("site")
	if site not in EAST_PANELS or not is_instance_valid(world):
		return {"status":"unavailable"}
	if not world.camp_active or world.field_env.perimeter_stage<3 or world.persist_blocked or world.reset_time>0.:
		return {"status":"unavailable"}
	if world._transfer_in_flight() or world.save_scheduler.busy():
		return {"status":"busy"}
	var revision:String=world.field_save.revision
	if not checkpoint.get("carried") is Dictionary or checkpoint.carried!=world.inventory.carried:
		return {"status":"stale_checkpoint"}
	var world_state:Variant=checkpoint.get("world")
	if not world_state is Dictionary: return {"status":"stale_checkpoint"}
	var pack:Variant=world_state.get("pack")
	if not pack is Dictionary or pack.get("raid")!=sites.director.snapshot():
		return {"status":"stale_checkpoint"}
	var quote:=RepairProjection.intent(checkpoint,revision,site)
	if quote.is_empty(): return {"status":"unavailable"}
	if confirmed!=quote: return {"status":"stale"}
	var prepared:=RepairProjection.prepare(checkpoint,revision,confirmed)
	if prepared.status!="ready": return prepared
	if not sites._nearby_repair_valid(site,quote.bill):
		return {"status":"unsafe_or_out_of_reach"}
	return {"status":"ready"}
