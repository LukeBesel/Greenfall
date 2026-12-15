extends RefCounted
## [F147] A line-up for the Wend Bridge that does not have to be hit.
##
## Bellford.crossing_target sends Lumi to one point 3 m outside the ramp and only turns him onto
## the deck once he stands within 2 m of the axis. At boost (18.4 m/s, 8.5 m to stop) he runs
## through that point, the arrow swings right round, and he hunts for it.
##
## aim() replaces that point, and only that point, with a point on the bridge axis ahead of Lumi
## (toward the deck), further ahead the faster he moves. Walking a moving point on a line pulls
## him onto the line without a spot to overshoot. The point is held back so that the straight
## line to it always enters the mouth at least 1.5 m inside the rails.
##
## Not wired into the game. Proposed call site in docs/fable/F147.md.

const LEAD_MIN_M := 4.0
const LEAD_S := 0.6
const RAIL_MARGIN_M := 1.5
const SPEED_MARGIN_S := 0.06
const DECEL := 20.0  # data/patch.json move.decel
const APPROACH_M := 3.0  # Bellford.crossing_target's line-up, metres outside the entry


## The game's line-up point for a crossing toward `east` (world).
static func approach(town: Bellford, east: bool) -> Vector3:
	var span: Dictionary = town.geo["bridge"]
	var normal: Vector2 = town.geo["N"]
	var direction := 1.0 if east else -1.0
	var entry := float(span.a if east else span.b)
	return town.world_at(normal * (entry - direction * APPROACH_M))


## `game_aim`: what the game's bearing returned. Anything but the line-up point is passed through.
static func aim(town: Bellford, pos: Vector3, east: bool, speed: float, game_aim: Vector3) -> Vector3:
	if game_aim.distance_to(approach(town, east)) > 0.75:
		return game_aim
	var bridge := town.bridge
	var local := bridge.to_local(pos)
	# Metres outside the mouth along the axis (negative on the deck), and off the axis.
	var out := -local.x if east else local.x - bridge.length
	var lat := local.z
	# At speed his path bends wide of the straight line: ask for more room.
	var lim := maxf(0.6, bridge.width * 0.5 - RAIL_MARGIN_M - speed * SPEED_MARGIN_S)
	if out <= 1.0 and absf(lat) > bridge.width * 0.5 - 0.6:
		return game_aim  # beside the rail: the game backs him out along it first
	# From far off, head for the axis one stopping distance outside the game's spot (the same
	# diagonal the game draws). Within the lead, the point runs ahead of him onto the deck.
	var stop := speed * speed / (2.0 * DECEL)
	var to := minf(out - maxf(LEAD_MIN_M, speed * LEAD_S), APPROACH_M + stop)
	if out <= 0.0:
		pass  # between the rails already: keep going along the deck
	elif absf(lat) > lim and to < 0.0:
		# Straight line from (out, lat) to (to, 0) must pass the mouth inside the rails.
		to = maxf(to, -lim * out / (absf(lat) - lim))
	var x := -to if east else bridge.length + to
	var on_axis := bridge.to_global(Vector3(x, 0.0, 0.0))
	return town.so.globe.terrain.ground(on_axis.normalized()) if to > 0.0 else on_axis
