extends RefCounted
## The quote comes from the account service. The resource and Gems paths
## publish the same world unlock, with separate receipts for the tender.
const Catalog := preload("res://field_camp_catalog.gd")
var world
var quote := {}
var message := ""

func install(host) -> void:
	world = host

func offer() -> String:
	if not world.field_ready or world.persist_blocked or not world.inventory.campaign: return ""
	var id: String = Catalog.PLOT_RECEIPTS.get(int(world.inventory.settlement.level), "")
	return id if world.inventory.offer_open(id) else ""

func request_quote() -> void:
	quote = {}
	var id := offer()
	if id.is_empty(): return
	var service = world.settlement_loop.completion.backend
	var account: String = service.account_id()
	var reply: Dictionary = service.quote_plot_gems({"account_id": account, "offer_id": id})
	if reply.get("status") != "ok" or account.is_empty() or reply.get("offer_id") != id \
			or not reply.get("quote_id") is String or reply.quote_id.is_empty() \
			or not reply.get("gems") is int or reply.gems <= 0:
		message = "Gem price couldn’t be confirmed."
		return
	quote = {"account_id": account, "offer_id": id, "quote_id": reply.quote_id, "gems": reply.gems}
	message = "Spend %d Gems on this plot?" % quote.gems

func confirm() -> bool:
	var id := offer()
	if quote.is_empty() or quote.offer_id != id or not world.settlement_loop.can_transact(): return false
	var service = world.settlement_loop.completion.backend
	if quote.account_id != service.account_id(): return false
	var request := quote.duplicate()
	request.idempotency_key = "plot_gems:%s:%s" % [request.account_id, id]
	var reply: Dictionary = service.confirm_plot_gems(request)
	if reply.get("status") != "ok":
		message = "Gem purchase hasn’t been confirmed. Retry to check its status."
		if reply.get("status") == "rejected":
			message = "Gem purchase was declined. Check the current price."
			quote = {}
		return false
	if reply.get("offer_id") != id or reply.get("gems") != quote.gems \
			or reply.get("idempotency_key") != request.idempotency_key or not reply.get("receipt") is String \
			or not world.inventory.record_confirmed_gem_plot(id, reply.receipt):
		message = "The plot receipt couldn’t be verified."
		return false
	quote = {}
	message = ""
	return world.settlement_loop.commit_receipt("plot_gems_confirmed", world.actor.global_position)
