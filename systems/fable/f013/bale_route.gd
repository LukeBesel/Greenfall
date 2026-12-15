extends RefCounted
## F013. Lumi's fetch route over waiting bales, and the static benchmark:
## a fixed set of bales, nothing pressing more, cleared by hand (computed)
## or by one Haul Bug (the game's own SphereCrew on a bare grid).

const HOME := 100


## Indices of up to `cap` stops, each the nearest to the one before.
static func nearest_first(from: Vector3, stops: Array[Vector3], cap: int, skip: Dictionary = {}) -> Array[int]:
	var order: Array[int] = []
	var at := from
	while order.size() < cap:
		var best := -1
		var best_a := INF
		for i: int in stops.size():
			if skip.has(i) or i in order:
				continue
			var a := at.angle_to(stops[i])
			if a < best_a:
				best_a = a
				best = i
		if best < 0:
			break
		order.append(best)
		at = stops[best]
	return order


## Metres along the ground: from, the stops in order, and back to from.
static func loop_m(from: Vector3, stops: Array[Vector3], order: Array[int], radius_m: float) -> float:
	var at := from
	var total := 0.0
	for i: int in order:
		total += at.angle_to(stops[i]) * radius_m
		at = stops[i]
	return total + at.angle_to(from) * radius_m


## By hand: stacks of `cap`, nearest first, `speed` m/s and `sale_s` per bale.
static func by_hand(drops: Array, scale: Vector2, cap: int, speed: float, sale_s: float) -> Dictionary:
	var left: Array[Vector2] = []
	for d: Dictionary in drops:
		left.append(Vector2(d["x"], d["z"]))
	var seconds := 0.0
	var metres := 0.0
	var trips := 0
	while not left.is_empty():
		var at := scale
		for k: int in cap:
			if left.is_empty():
				break
			var best := 0
			for i: int in left.size():
				if left[i].distance_to(at) < left[best].distance_to(at):
					best = i
			metres += left[best].distance_to(at)
			at = left[best]
			left.remove_at(best)
			seconds += sale_s
		metres += at.distance_to(scale)
		trips += 1
	seconds += metres / speed
	return {"seconds": seconds, "metres": metres, "trips": trips}


## One Haul Bug on a bare grid with the same bales and nothing else. The
## caller owns GameState: this sells through SphereCrew.cash.
static func by_driver(host: Node, drops: Array, scale: Vector2, limit_s: float = 3600.0) -> Dictionary:
	var grid := SphereGrid.for_hex_size(5, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var crew := SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	var home := grid.centers[HOME]
	var frame := SphereGrid.frame(home)
	var spot := func(p: Vector2) -> Vector3: return (home + (frame.x * p.x + frame.z * p.y) / grid.radius_m).normalized()
	crew.depot_points[HOME] = spot.call(scale)
	var bug := crew.spawn("haulbug", 0, HOME, HOME, "", "", spot.call(scale))
	var id := 0
	var value := 0.0
	for d: Dictionary in drops:
		id += 1
		var at: Vector3 = spot.call(Vector2(d["x"], d["z"]))
		crew.bales.append({"id": id, "cell": grid.cell_at(at), "dir": at, "claimed": "", "value": float(d["value"])})
		value += float(d["value"])
	var seconds := 0.0
	var trips := 0
	var loaded := false
	while seconds < limit_s and (not crew.bales.is_empty() or not (bug["carry"] as Array).is_empty()):
		crew.run_far(1.0, 0.25)
		seconds += 1.0
		var has := not (bug["carry"] as Array).is_empty()
		if loaded and not has:
			trips += 1
		loaded = has
	var out := {"seconds": seconds, "trips": trips, "sold": crew.cashed, "value": value * Hub.trade_mult(),
		"left": crew.bales.size(), "hauled": float(bug["log"].get("hauled", 0.0))}
	crew.queue_free()
	return out
