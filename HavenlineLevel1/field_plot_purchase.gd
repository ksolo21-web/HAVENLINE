extends RefCounted
## The account quote uses a public offer ID. The confirmed plot still publishes
## the same camp, construction and campaign receipt as its resource bill.
const Plots := preload("res://field_class_b_plots.gd")
const NOT_CONNECTED := "Gems checkout is not connected yet. You can still build with resources."
const CHECKING := "Checking the Gem price…"
const CONFIRMING := "Confirming the Gem purchase…"
var world
var quote := {}
var message := ""
var selected_offer := ""
var _again := Callable()

func install(host) -> void:
	world = host

func offers() -> Array:
	if not world.field_ready or world.persist_blocked or not world.inventory.campaign: return []
	var level := int(world.inventory.settlement.level)
	return Plots.at_level(level).filter(func(row): return world.inventory.gem_plot_open(row.receipt_id))

func _available(offer_id: String) -> Dictionary:
	var row := Plots.by_id(offer_id)
	return row if not row.is_empty() and offers().has(row) else {}

func request_quote(offer_id := "") -> void:
	quote = {}
	message = ""
	if not offer_id.is_empty(): selected_offer = offer_id
	if selected_offer.is_empty():
		var choices := offers()
		if not choices.is_empty(): selected_offer = choices[0].offer_id
	var plot := _available(selected_offer)
	if plot.is_empty():
		message = "This plot’s Gem option is unavailable."
		return
	var service = world.settlement_loop.completion.backend
	var account: String = service.account_id()
	if account.is_empty():
		message = NOT_CONNECTED
		return
	var reply: Dictionary = service.quote_plot_gems({"account_id": account, "offer_id": selected_offer})
	if reply.get("error") == "transport_unavailable":
		message = NOT_CONNECTED
		return
	if reply.get("error") == "in_flight":
		message = CHECKING
		_when_replied(service, func(): request_quote(selected_offer))
		return
	var gems: Variant = reply.get("gems")
	var priced: bool = (gems is int or gems is float) and is_finite(float(gems)) and gems > 0 and gems == int(gems)
	if (reply.get("status") != "ok" or reply.get("offer_id") != selected_offer
			or not reply.get("quote_id") is String or reply.quote_id.is_empty() or not priced):
		message = "Gem price couldn’t be confirmed."
		return
	quote = {"account_id": account, "offer_id": selected_offer, "quote_id": reply.quote_id, "gems": int(reply.gems)}
	message = "Spend %d Gems on this plot?" % quote.gems

## The gateway client answers asynchronously. Re-run the same request once
## its reply lands; the client returns the stored reply without a second POST.
func _when_replied(service, again: Callable) -> void:
	if not service.has_signal("reply_ready"): return
	if service.is_connected("reply_ready", _on_reply): service.disconnect("reply_ready", _on_reply)
	_again = again
	service.connect("reply_ready", _on_reply, CONNECT_ONE_SHOT)

func _on_reply(_action: String) -> void:
	var again := _again
	_again = Callable()
	if again.is_valid(): again.call()

func confirm() -> bool:
	if quote.is_empty() or not world.settlement_loop.can_transact(): return false
	var offer_id: String = quote.offer_id
	var plot := _available(offer_id)
	if plot.is_empty(): return false
	var service = world.settlement_loop.completion.backend
	if quote.account_id != service.account_id(): return false
	var request := quote.duplicate()
	request.idempotency_key = "plot_gems:%s:%s" % [request.account_id, offer_id]
	var reply: Dictionary = service.confirm_plot_gems(request)
	if reply.get("error") == "transport_unavailable":
		message = NOT_CONNECTED
		return false
	if reply.get("error") == "in_flight":
		message = CONFIRMING
		_when_replied(service, func(): confirm())
		return false
	if reply.get("status") != "ok":
		message = "Gem purchase hasn’t been confirmed. Retry to check its status."
		if reply.get("status") == "rejected":
			message = "Gem purchase was declined. Check the current price."
			quote = {}
		return false
	if (reply.get("offer_id") != offer_id or reply.get("gems") != quote.gems
			or reply.get("idempotency_key") != request.idempotency_key
			or not reply.get("receipt") is String
			or not world.inventory.record_confirmed_gem_plot(plot.receipt_id, reply.receipt)):
		message = "The plot receipt couldn’t be verified."
		return false
	quote = {}
	message = ""
	selected_offer = ""
	return world.settlement_loop.commit_receipt("plot_gems_confirmed", world.actor.global_position, "purchase")
