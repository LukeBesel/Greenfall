extends SphereFleet
## F101 candidate, not wired. A paid Bot Bay order holds its berth from payment to release.
##
## Today the berth is only checked: once at payment (can_build) and again at release (join_crew).
## Anything that joins the yard's crew in between takes it and the order is refunded after the
## player has waited the full minute. Here the order itself counts as a crew member of its yard
## for every other buyer, and its own release never asks for room a second time.
##
## Workers that arrive without a purchase at this yard (a Fabricator delivery, a shipped worker,
## an arrival kit) do not ask the crew cap today and still do not; the held robot then joins one
## past the cap, the same way those arrivals already can.

var _releasing := ""


## The yard a Bay's order belongs to.
func bay_hub(key: String) -> int:
	if crew == null:
		return -1
	if key == BotBay.HOME:
		return crew.hub_cell
	var i := int(key)
	return crew.hubs[i] if i >= 0 and i < crew.hubs.size() else -1


## Paid orders of one job waiting at the yard Lumi stands at.
func held(role_id: String) -> int:
	var here := here_hub()
	var n := 0
	var orders := bay_orders()
	for key: String in orders:
		if key != _releasing and (here < 0 or bay_hub(key) == here) \
				and crew_of_type(str((orders[key] as Dictionary).get("type", ""))) == role_id:
			n += 1
	return n


func crew_size(role_id: String) -> int:
	return super(role_id) + held(role_id)


func release_order(bay: BotBay, rid: String) -> bool:
	var orders := bay_orders()
	var order: Dictionary = orders.get(bay.key, {})
	if not crew or bay.world != world or order.get("type") != rid or float(order.left) > 0.0:
		return false
	_releasing = bay.key
	var role := join_crew(rid)
	_releasing = ""
	if role == "":
		role = crew_of_type(rid)  # held since payment
	orders.erase(bay.key)
	return _roll_out(rid, bay.build_point(), role) != null
