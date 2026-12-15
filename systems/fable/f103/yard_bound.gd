extends SphereFleet
## F103 candidate, not wired. A Bay sells and releases only while Lumi stands in that Bay's yard.
##
## Today the order is tied to its Bay (the key in bay_orders) and the robot joins that Bay's yard,
## but "is there room" is asked of the yard Lumi stands in. The two agree as long as the Bay
## screen can only be used at the Bay. This guard makes that a rule of the fleet, not of the screen.


func bay_hub(key: String) -> int:
	if crew == null:
		return -1
	if key == BotBay.HOME:
		return crew.hub_cell
	var i := int(key)
	return crew.hubs[i] if i >= 0 and i < crew.hubs.size() else -1


func at_bay_yard(bay: BotBay) -> bool:
	return bay != null and crew != null and here_hub() == bay_hub(bay.key)


func start_order(bay: BotBay, rid: String) -> bool:
	return at_bay_yard(bay) and super(bay, rid)


func release_order(bay: BotBay, rid: String) -> bool:
	return at_bay_yard(bay) and super(bay, rid)
