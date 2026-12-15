extends RefCounted
## F191 prototype: what the automatic line must keep in the wallet, per base.
##
## The game's rule (BotFabricator.reserve_for) keeps one fixed sum on Verdance, raised to the
## Depot price or the orbital drive price while those are due. It does not look at the next
## base: the price of waking it grows with every base (Hub.far_cost) and passes the fixed sum.
## Two candidate rules. reserve()/may_start() keep the larger of the game's reserve and the next
## wake at all times: measured WORSE than the game (it starves the chain that earns the wake).
## may_start_latched() is the one proposed.
##
## Nothing here is called by the game. docs/fable/F191.md has the proposed diff.


## What to keep with `woken` far bases already restored (-1: no further base to wake).
static func reserve(fab: BotFabricator, woken: int) -> Dictionary:
	var keep: Dictionary = fab.reserve()
	if woken >= 0:
		var wake: Dictionary = Hub.far_cost(woken)
		for key: String in wake:
			keep[key] = maxf(float(keep.get(key, 0.0)), float(wake[key]))
	return keep


## What the wallet must hold before the line may start `type_id`.
static func required(fab: BotFabricator, type_id: String, woken: int) -> Dictionary:
	var bill := BotFabricator.robot_cost(type_id, fab.planet_id)
	if fab.protected_funds():
		var keep := reserve(fab, woken)
		for key: String in keep:
			bill[key] = float(bill.get(key, 0.0)) + float(keep[key])
	return bill


## The finite-production half: a new order needs a free slot counting the one on the table.
static func slot_free(fab: BotFabricator) -> bool:
	var st := BotFabricator.state(fab.planet_id)
	return fab.fleet_size() + int(str(st.get("cur", "")) != "") < fab.cap


static func may_start(fab: BotFabricator, type_id: String, woken: int) -> bool:
	return slot_free(fab) and GameState.can_afford_all(required(fab, type_id, woken))


## The latch: the line spends freely until the next wake is affordable, and from then on an
## automatic start may not take it away again. Reaching the wake is never delayed (robots are
## cheap next to a wake and each one earns), and what the player was shown stays true.
static func may_start_latched(fab: BotFabricator, type_id: String, woken: int) -> bool:
	if not slot_free(fab) or not GameState.can_afford_all(fab._required(type_id)):
		return false
	if woken < 0 or not fab.protected_funds():
		return true
	var wake: Dictionary = Hub.far_cost(woken)
	if not GameState.can_afford_all(wake):
		return true
	var after := BotFabricator.robot_cost(type_id, fab.planet_id)
	for key: String in wake:
		after[key] = float(after.get(key, 0.0)) + float(wake[key])
	return GameState.can_afford_all(after)
