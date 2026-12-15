extends RefCounted
## F019: says why the Bot Fabricator will not pay for the next robot and which actions the player
## can take to clear it. Reads the real rules (BotFabricator.reserve, robot_cost, protected funds,
## Homeward drive price) and changes nothing. No action here grants currency.

const Fab := preload("res://robots/fabricator/bot_fabricator.gd")

const A_UNPROTECT := "turn protected funds off"
const A_PROTECT := "turn protected funds on"
const A_EARN := "keep cleaning"
const A_BUY_DRIVE := "buy the Mk V drive (the reserve drops back)"
const A_PAUSE := "pause the line"


static func _have(id: String) -> float:
	return GameState.get_currency(id).to_float()


## {blocked, why, price, reserve, short: {id: amount}, actions: [String]} for the next robot.
static func diagnose(fab: Node, type_id: String) -> Dictionary:
	var price: Dictionary = Fab.robot_cost(type_id, fab.planet_id)
	var keep: Dictionary = fab.reserve()
	var out := {"blocked": false, "why": "", "price": price, "reserve": keep, "short": {}, "actions": []}
	var short_price := {}
	var short_keep := {}
	for id: String in price:
		var need: float = float(price[id])
		if _have(id) < need:
			short_price[id] = need - _have(id)
		var need_keep: float = need + float(keep.get(id, 0.0))
		if _have(id) < need_keep:
			short_keep[id] = need_keep - _have(id)
	if not short_price.is_empty():
		out.blocked = true
		out.why = "price"
		out.short = short_price
		out.actions = [A_EARN]
	elif fab.protected_funds() and not short_keep.is_empty():
		out.blocked = true
		out.why = "drive reserve" if fab.drive_reserve_active() else "reserve"
		out.short = short_keep
		out.actions = [A_UNPROTECT, A_EARN]
		if fab.drive_reserve_active():
			out.actions.append(A_BUY_DRIVE)
	return out


## What one more unprotected robot does to a required bill: {affordable_before, affordable_after,
## short_after: {id: amount}, actions}. The line "uses surplus funds" only when protection is on.
static func bill_after_robot(fab: Node, type_id: String, bill: Dictionary) -> Dictionary:
	var price: Dictionary = Fab.robot_cost(type_id, fab.planet_id)
	var out := {"affordable_before": GameState.can_afford_all(bill), "affordable_after": true, "short_after": {}, "actions": []}
	for id: String in bill:
		var left: float = _have(id) - float(price.get(id, 0.0))
		if left < float(bill[id]):
			out.affordable_after = false
			out.short_after[id] = float(bill[id]) - left
	if out.affordable_before and not out.affordable_after and not fab.protected_funds():
		out.actions = [A_PROTECT, A_PAUSE]
	return out
