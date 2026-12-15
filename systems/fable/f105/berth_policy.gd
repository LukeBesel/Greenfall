extends RefCounted
## F105. Who gets the last crew slot while a finished Bot Bay robot waits for
## its release: that robot, or the automatic builder's next worker.
##
## The policy never releases a robot by itself except in AUTO, which exists
## only as the yardstick ("unconditional auto-release"). In every other mode
## the robot leaves the Bay when the player presses Release, and not before.
##
## AS_IS   The game today. No berth is kept. The line fills the slot and the
##         release then refunds the order.
## AUTO    The robot rolls out the moment it is ready. No consent.
## HOLD    The berth is kept until release. The line sleeps when its next
##         worker would take it. Nothing wakes the line but the player.
## LEASE   HOLD, but the line is woken once the robot has stood ready and
##         unattended for `lease_s`. After that the berth is gone (AS_IS).
## TOKEN   The berth is a token, not a slot. The line never sleeps. The
##         release always rolls the paid robot out, if need be one over the
##         limit (at most one per Bay, because a Bay holds one order).

enum Mode { AS_IS, AUTO, HOLD, LEASE, TOKEN }

var mode: Mode = Mode.AS_IS
var lease_s: float = 120.0
var _ready_for := {}  # bay key -> seconds its order has stood ready


static func label(m: Mode) -> String:
	return ["as is", "auto-release", "hold", "lease", "token"][m]


## Call once per step, after the fleet advanced its orders.
func observe(fleet: SphereFleet, delta: float) -> void:
	var orders := fleet.bay_orders()
	for key: String in _ready_for.keys():
		if not orders.has(key):
			_ready_for.erase(key)
	for key: String in orders:
		if float(orders[key].left) <= 0.0:
			_ready_for[key] = float(_ready_for.get(key, 0.0)) + delta


## Berths kept right now (paid orders count from payment, ready or not).
func held(fleet: SphereFleet) -> int:
	if mode == Mode.HOLD:
		return fleet.bay_orders().size()
	if mode != Mode.LEASE:
		return 0
	var n := 0
	for key: String in fleet.bay_orders():
		if float(_ready_for.get(key, 0.0)) < lease_s:
			n += 1
	return n


## False while the line's next worker would take a kept berth. `local_free` is
## the open hiring slots in the yard that worker would join, `fleet_size` and
## `cap` are the line's own count and limit.
func line_may_run(fleet: SphereFleet, fleet_size: int, cap: int, local_free: int) -> bool:
	var keep := held(fleet)
	if keep == 0:
		return true
	if fleet_size < cap and fleet_size + keep >= cap:
		return false  # the planet's last places
	return not (local_free >= 1 and local_free <= keep)  # the yard's last places


## The player pressed Release. Returns "released", "refunded" or "" (not ready).
func release(fleet: SphereFleet, bay: BotBay, rid: String) -> String:
	var order: Dictionary = fleet.bay_orders().get(bay.key, {})
	if order.get("type") != rid or float(order.left) > 0.0:
		return ""
	var before := fleet.robot_total()
	if mode == Mode.TOKEN and fleet.join_crew(rid) == "":
		# The game's own roll-out, with the crew a new robot of this type joins.
		fleet.bay_orders().erase(bay.key)
		fleet._roll_out(rid, bay.build_point(), Fleet.crew_of_type(rid))
	elif not fleet.release_order(bay, rid):
		return ""
	return "released" if fleet.robot_total() > before else "refunded"


## Who waits for whom. An edge "a waits for b" as [a, b]. A cycle is a deadlock
## once the player is away and counts on the line (the usual reason to be away).
func waits(line_blocked: bool, order_ready: bool, player_away: bool) -> Array:
	var edges: Array = []
	if order_ready and mode != Mode.AUTO:
		edges.append(["robot", "player"])  # consent: only the player releases
	if line_blocked:
		edges.append(["line", "robot"])  # the berth
	if player_away:
		edges.append(["player", "line"])  # away until the crew has done its work
	return edges


static func has_cycle(edges: Array) -> bool:
	var next := {}
	for e: Array in edges:
		next[e[0]] = e[1]
	for start: String in next:
		var at: String = start
		for i: int in next.size() + 1:
			if not next.has(at):
				break
			at = next[at]
			if at == start:
				return true
	return false
