extends RefCounted
## F035 probe: what visible robots do on the Wend bridge when loaded Haul Bugs coming
## home meet cleaners going out. It reads every near robot each step in the bridge's
## own frame (x along the deck, z across it) and keeps the worst cases:
##   - head-on: two robots driving opposite ways, closer than their bodies allow,
##   - rail: a body edge past the railing line,
##   - cycling: a robot that reverses along the deck more than once in a crossing,
##   - wrong lane: a robot on the other direction's half of the deck.
## Nothing here is wired into the game.

const NEAR_X_M := 2.5   # along-deck window in which two robots count as passing

var bridge: BellfordBridge
var crew: SphereCrew
var rail_z: float
var lane_z: float
var steps := 0
var min_gap_m := INF          # smallest body-to-body gap between opposing robots while passing
var head_on_steps := 0        # steps with opposing bodies overlapping
var min_rail_m := INF         # smallest body-to-rail clearance on the deck
var rail_steps := 0           # steps with a body past the rail line
var wrong_lane_steps := 0
var same_way_events := 0
var same_way_overlap_steps := 0   # a faster robot inside a slower one's body, same direction
var max_lane_drift_m := 0.0       # farthest from its lane centre on the span
var passes := 0               # opposing pairs that passed each other on the deck
var crossings := {}           # name -> completed deck crossings
var reversals := {}           # name -> direction flips while on the deck
var worst_reversals := 0
var deck_s := {}              # name -> seconds on the deck
var events: Array[String] = []
var _last_x := {}
var _dir := {}
var _on := {}
var _flips := {}
var _passing := {}


func _init(p_bridge: BellfordBridge, p_crew: SphereCrew) -> void:
	bridge = p_bridge
	crew = p_crew
	rail_z = bridge.width * 0.5 - 0.15
	lane_z = minf(1.1, bridge.width * 0.17)


func _body(u: Dictionary) -> float:
	return float(SphereRobotKinds.profile(str(u.type)).body)


## Call after each crew step of `delta` seconds.
func sample(clock: float, delta: float) -> void:
	steps += 1
	var on_deck: Array[Dictionary] = []
	for u: Dictionary in crew.units:
		if u.bot == null:
			continue
		var bot: SphereBot = u.bot
		var p := bridge.to_local(bot.global_position)
		var id := str(u.name)
		var inside := p.x > 0.0 and p.x < bridge.length and absf(p.z) < bridge.width * 0.5 + 1.0
		if not inside:
			if _on.get(id, false):
				crossings[id] = int(crossings.get(id, 0)) + 1
				worst_reversals = maxi(worst_reversals, int(_flips.get(id, 0)))
				if int(_flips.get(id, 0)) > 0:
					reversals[id] = int(reversals.get(id, 0)) + int(_flips[id])
			_on[id] = false
			_flips[id] = 0
			_last_x.erase(id)
			_dir.erase(id)
			continue
		_on[id] = true
		deck_s[id] = float(deck_s.get(id, 0.0)) + delta
		var dx := p.x - float(_last_x.get(id, p.x))
		_last_x[id] = p.x
		if absf(dx) > 0.02 * delta:
			var d := signf(dx)
			if _dir.has(id) and float(_dir[id]) != d:
				_flips[id] = int(_flips.get(id, 0)) + 1
				events.append("%.1f s %s reversed on the deck at x=%.1f z=%.2f" % [clock, id, p.x, p.z])
			_dir[id] = d
		var body := _body(u)
		var rail := rail_z - absf(p.z) - body
		min_rail_m = minf(min_rail_m, rail)
		if rail < 0.0:
			rail_steps += 1
			if rail_steps <= 5:
				events.append("%.1f s %s body past the rail by %.2f m at x=%.1f" % [clock, id, -rail, p.x])
		# Eastbound keeps the +z half, westbound the -z half (BellfordRoute.lanes).
		if _dir.has(id) and p.x > 3.0 and p.x < bridge.length - 3.0 and signf(p.z) != float(_dir[id]) and absf(p.z) > body:
			wrong_lane_steps += 1
		if _dir.has(id) and p.x > 5.0 and p.x < bridge.length - 5.0:
			max_lane_drift_m = maxf(max_lane_drift_m, absf(p.z - float(_dir[id]) * lane_z))
		on_deck.append({"id": id, "p": p, "body": body, "dir": float(_dir.get(id, 0.0))})
	for i: int in on_deck.size():
		for j: int in range(i + 1, on_deck.size()):
			var a := on_deck[i]
			var b := on_deck[j]
			var pa: Vector3 = a.p
			var pb: Vector3 = b.p
			if float(a.dir) != 0.0 and float(a.dir) == float(b.dir):
				if Vector2(pa.x - pb.x, pa.z - pb.z).length() < (float(a.body) + float(b.body)) * 0.5:
					same_way_overlap_steps += 1
					if same_way_events < 8:
						same_way_events += 1
						events.append("%.1f s %s inside %s going the same way at x=%.1f z=%.1f / x=%.1f z=%.1f" % [clock, a.id, b.id, pa.x, pa.z, pb.x, pb.z])
				continue
			if float(a.dir) == 0.0 or float(b.dir) == 0.0:
				continue
			if absf(pa.x - pb.x) > NEAR_X_M:
				_passing.erase(str(a.id) + "|" + str(b.id))
				continue
			var key := str(a.id) + "|" + str(b.id)
			if not _passing.has(key):
				_passing[key] = true
				passes += 1
			var gap := Vector2(pa.x - pb.x, pa.z - pb.z).length() - float(a.body) - float(b.body)
			min_gap_m = minf(min_gap_m, gap)
			if gap < 0.0:
				head_on_steps += 1
				if head_on_steps <= 5:
					events.append("%.1f s %s and %s overlap by %.2f m at x=%.1f" % [clock, a.id, b.id, -gap, pa.x])


func line() -> String:
	var crossed := 0
	for id: String in crossings:
		crossed += int(crossings[id])
	return "crossings %d, opposing passes %d, closest pass %.2f m, overlap steps %d, rail clearance %.2f m, past-rail steps %d, wrong-lane steps %d, most reversals in one crossing %d, same-way overlap steps %d, lane drift %.2f m" % [
		crossed, passes, min_gap_m, head_on_steps, min_rail_m, rail_steps, wrong_lane_steps, worst_reversals, same_way_overlap_steps, max_lane_drift_m]
