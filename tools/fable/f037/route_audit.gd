extends RefCounted
## [F037] Drives real crew records along real routes on a Bellford built from any planet seed
## (so the yard sits near a pole, on steep ground, beside a tight river bend) and audits where
## they actually go, tick by tick:
##   wet      a position over a water hex that is not on the bridge deck
##   bank     the trip changed bank more often than it should (once for a crossing, never
##            for a trip on one bank), or changed bank anywhere but on the deck
##   jump     a tick moved farther than speed x dt (a straight line through the planet is
##            shorter than the arc and shows as a jump on the surface)
##   short    the road estimate (BellfordRoute.distance_m) is longer than the trip driven
##   lost     a route was promised (non-empty) and the robot never arrived
## and the lanes themselves (lane_faults): each end on its own bank, both on the deck, the two
## lanes on opposite sides of the centre line and always the same side for the same direction.

const Fixture := preload("res://systems/fable/f036/bank_fixture.gd")

const DT := 0.25

var fx: Fixture
var parent: Node


func _init(p_fx: Fixture, p_parent: Node) -> void:
	fx = p_fx
	parent = p_parent


func west_side(d: Vector3) -> bool:
	return BellfordRiver.west(fx.town.geo, BellfordRiver.to_site(fx.town.geo, d))


func lane_faults(crew: SphereCrew) -> Array[String]:
	var out: Array[String] = []
	var route := crew.crossing
	var bridge := fx.town.bridge
	var radius := fx.globe.grid.radius_m
	var sides := {}
	for end: int in [route.east_end, route.west_end]:
		var lane: Array = route.lanes[end]
		var eastward := end == route.east_end
		var entry: Vector3 = lane[0]
		var exit: Vector3 = lane[1]
		if west_side(entry) != eastward or west_side(exit) == eastward:
			out.append("lane to %s: ends on the wrong banks" % ("east" if eastward else "west"))
		var z0 := bridge.to_local(entry * radius).z
		var z1 := bridge.to_local(exit * radius).z
		if absf(z0) > bridge.width * 0.5 or absf(z1) > bridge.width * 0.5 or signf(z0) != signf(z1):
			out.append("lane to %s: off the deck or crossing the centre line (z %.2f, %.2f)" % ["east" if eastward else "west", z0, z1])
		sides[eastward] = signf(z0)
		var last_h := -INF
		for k: int in 41:
			var d := entry.slerp(exit, float(k) / 40.0).normalized()
			if k > 0 and k < 40 and not route.on_deck(d):
				out.append("lane to %s: point %d of 40 is not on the deck" % ["east" if eastward else "west", k])
				break
			var h := route.ground(d).length()
			if last_h > -INF and absf(h - last_h) > 0.8:
				out.append("lane to %s: the deck steps %.2f m at point %d" % ["east" if eastward else "west", h - last_h, k])
				break
			last_h = h
	if sides[true] == sides[false]:
		out.append("both lanes on the same side of the centre line")
	# Driving east the lane is on the +z side of the bridge's own frame: the same hand on every planet.
	out.append("hand %d" % int(sides[true]))
	return out


## Drives one far record from `a` to `b`. {} when the crew gives no route.
func drive(crew: SphereCrew, a: int, b: int, type_id: String = "haulbug") -> Dictionary:
	var grid := fx.globe.grid
	var cells := fx.globe.cells
	var u := crew.spawn(type_id, 0, a, fx.home)
	var faults: Array[String] = []
	var out := {"faults": faults, "routed": false}
	if crew._route_to(u, b, "to_depot"):
		out.routed = true
		var rec: Dictionary = u["rec"]
		var speed := float(rec.get("speed", 3.2))
		var prev: Vector3 = rec["dir"]
		var side := west_side(prev)
		var changes := 0
		var driven := 0.0
		var estimate := crew.crossing.distance_m(a, grid.centers[a], b, grid.centers[b])
		var ticks := 0
		while rec["goal"] != Vector3.ZERO and ticks < 8000:
			ticks += 1
			SphereCrewSim.advance(rec, DT, crew.surface.radius)
			var d: Vector3 = rec["dir"]
			var step := prev.angle_to(d) * crew.surface.radius
			driven += step
			if step > speed * DT + 0.02 or absf(d.length() - 1.0) > 0.0001:
				_note(faults, "jump %.2f m in one tick at %.0f m" % [step, driven])
			var deck := crew.crossing.on_deck(d)
			if cells.state[grid.cell_at(d)] == 5 and not deck:
				_note(faults, "wet at %.0f m of the trip %d -> %d" % [driven, a, b])
			var now := west_side(d)
			if now != side:
				changes += 1
				side = now
				if not deck:
					_note(faults, "bank changed off the deck at %.0f m of the trip %d -> %d" % [driven, a, b])
			prev = d
		var want := int(crew.crossing.crosses(a, b))
		if changes != want:
			_note(faults, "bank changed %d times, expected %d, trip %d -> %d" % [changes, want, a, b])
		if rec["goal"] != Vector3.ZERO or grid.cell_at(prev) != crew.land_cell(b):
			_note(faults, "lost: ended at hex %d, not %d" % [grid.cell_at(prev), b])
		if estimate > driven + grid.distance_m(a, b) * 0.02 + 20.0:
			_note(faults, "short: estimate %.0f m, driven %.0f m, trip %d -> %d" % [estimate, driven, a, b])
		out.driven = driven
		out.estimate = estimate
		out.straight = grid.centers[a].angle_to(grid.centers[b]) * crew.surface.radius
	crew.units.erase(u)
	return out


## Trips of one seed: `n` crossings each way and `n` on each bank, the same-bank ones chosen far
## apart along the river so the straight line between them runs over the bend's water.
func trips(seed_value: int, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var west := fx.bank_cells(false)
	var east := fx.bank_cells(true)
	var out: Array = []
	for i: int in n:
		out.append([west[rng.randi() % west.size()], east[rng.randi() % east.size()]])
		out.append([east[rng.randi() % east.size()], west[rng.randi() % west.size()]])
	for bank: Array[int] in [west, east]:
		var by_t := bank.duplicate()
		var geo: Dictionary = fx.town.geo
		by_t.sort_custom(func(a: int, b: int) -> bool:
			return BellfordRiver.to_site(geo, fx.globe.grid.centers[a]).dot(geo["T"]) < BellfordRiver.to_site(geo, fx.globe.grid.centers[b]).dot(geo["T"]))
		var edge := maxi(1, by_t.size() / 6)
		for i: int in n:
			out.append([by_t[rng.randi() % edge], by_t[by_t.size() - 1 - rng.randi() % edge]])
	return out


func _note(faults: Array[String], line: String) -> void:
	var kind_of := line.get_slice(" ", 0)
	for f: String in faults:
		if f.begins_with(kind_of):
			return
	faults.append(line)
