extends RefCounted
## [F046] Concave banks for the pickup-order comparison: a real SphereGrid, SphereCells and
## SphereCrew (far records: SphereCrewSim moves them along the routes the game plans), a lake
## painted from a shape in metres round the scale, bales dropped from a seed. One run plays
## the same seed with the game's straight-line order or with ReachQueue and returns what the
## drivers really did: seconds, metres, when each bale reached the scale, time without a route.

const LandCrew := preload("res://tools/fable/f046/land_crew.gd")
const ReachQueue := preload("res://systems/fable/f046/reach_queue.gd")

const HOME: int = 100
const FREQ: int = 64
const STEP_S: float = 0.25
const LIMIT_S: float = 5400.0

## Lakes as boxes in metres (east, south) from the scale: [x0, z0, x1, z1].
## inlet: a long arm of water beside the yard; the far bank is 60 m away and 300 m by road.
## horseshoe: water on three sides of a spit whose mouth faces away from the yard.
## bay: a notch in the bank between the yard and a headland.
## open: no water (the two orders must agree).
const SHAPES: Dictionary = {
	"inlet": [[35, -60, 85, 330]],
	"horseshoe": [[40, -130, 90, 130], [90, -130, 260, -80], [90, 80, 260, 130]],
	"bay": [[-70, 50, 70, 240]],
	"open": [],
}
## Where bales fall (boxes, same metres): both banks of each shape.
const FIELDS: Dictionary = {
	"inlet": [[-120, 0, 30, 320], [90, -40, 200, 320]],
	"horseshoe": [[-120, -150, 35, 150], [95, -75, 250, 75]],
	"bay": [[-200, 40, -75, 250], [75, 40, 200, 250], [-60, 245, 60, 330]],
	"open": [[-150, -150, 150, 150]],
}

var crew: LandCrew
var frame: Basis
var _saved: Array


func build(shape: String, land_order: bool) -> void:
	_saved = [GameState.stats, GameState.upgrades, SphereCrew.active, JunkCube.planet_radius]
	GameState.stats = {}
	var grid := SphereGrid.for_freq(FREQ, GlobeSpec.HEX_M)
	crew = LandCrew.new()
	crew.visuals = false
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	frame = SphereGrid.frame(grid.centers[HOME])
	for c: int in grid.cells_within(grid.centers[HOME], 700.0, HOME):
		var p := metres(grid.centers[c])
		for box: Array in SHAPES[shape]:
			if p.x >= box[0] and p.x <= box[2] and p.y >= box[1] and p.y <= box[3]:
				crew.cells.state[c] = 5
	if land_order:
		crew.reach = ReachQueue.new(crew)


func close() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	SphereCrew.active = _saved[2]
	JunkCube.planet_radius = _saved[3]
	crew.free()


## (east, south) metres from the scale of a direction near it.
func metres(d: Vector3) -> Vector2:
	var l: Vector3 = d * frame  # the frame's inverse: x east, y up, z south
	return Vector2(atan2(l.x, l.y), atan2(l.z, l.y)) * crew.surface.radius


func point(east: float, south: float) -> Vector3:
	var r: float = crew.surface.radius
	return (frame * Vector3(tan(east / r), 1.0, tan(south / r))).normalized()


func add_bale(d: Vector3) -> int:
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "dir": d, "cell": crew.grid.cell_at(d),
		"value": 10.0, "units": 10.0, "claimed": ""})
	return crew._bale_seq


## `n` dry spots in the shape's bale boxes, from a seed (the same list for both orders).
func spots(shape: String, n: int, rng_seed: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var boxes: Array = FIELDS[shape]
	var out: Array[Vector3] = []
	while out.size() < n:
		var box: Array = boxes[rng.randi() % boxes.size()]
		var d := point(rng.randf_range(box[0], box[2]), rng.randf_range(box[1], box[3]))
		var c := crew.grid.cell_at(d)
		if crew.cells.state[c] != 5 and not crew._no_land_way(c) and c != HOME:
			out.append(d)
	return out


## Plays the haul: `every_s` 0 puts every bale down at the start (a pile after a long sweep),
## else one bale appears each `every_s` (cleaners at work). Returns the measurements.
func play(shape: String, land_order: bool, drivers: int, tier: int, n: int, rng_seed: int, every_s: float = 0.0) -> Dictionary:
	build(shape, land_order)
	seed(rng_seed)  # the crew's rescan jitter
	var todo := spots(shape, n, rng_seed)
	var born: Dictionary = {}
	var units: Array[Dictionary] = []
	for i: int in drivers:
		units.append(crew.spawn("haulbug", tier, HOME, HOME, "H%d" % i))
	var t: float = 0.0
	var next: int = 0
	var driven: float = 0.0
	var no_route: float = 0.0
	var hauled: int = 0
	var waits: float = 0.0
	var first: float = -1.0
	var trips: int = 0
	var worst_trip: float = 0.0
	var last: Array[Vector3] = []
	var trip_m: Array[float] = []
	var order: Array[int] = []
	for u: Dictionary in units:
		last.append(crew.unit_dir(u))
		trip_m.append(0.0)
	while t < LIMIT_S and hauled < n:
		while next < n and (every_s <= 0.0 or t >= next * every_s):
			born[add_bale(todo[next])] = t
			next += 1
		crew.run_far(STEP_S, STEP_S)
		t += STEP_S
		var now: int = 0
		for i: int in units.size():
			var u: Dictionary = units[i]
			var d := crew.unit_dir(u)
			var step: float = last[i].angle_to(d) * crew.surface.radius
			driven += step
			trip_m[i] += step
			last[i] = d
			if str(u["idle"]) == "no path":
				no_route += STEP_S
			var got: int = int(u["log"]["hauled"])
			if got > int(u.get("f046_seen", 0)):
				trips += 1
				worst_trip = maxf(worst_trip, trip_m[i])
				trip_m[i] = 0.0
				u["f046_seen"] = got
			var held: int = int(u["bale"])
			if held >= 0 and (order.is_empty() or order.back() != held) and not order.has(held):
				order.append(held)
			now += got
		if now > hauled:
			# Bales are equal here: charge the wait to the oldest ones not yet delivered.
			var ids: Array = born.keys()
			ids.sort()
			for k: int in range(hauled, now):
				waits += t - float(born[ids[k]])
			if first < 0.0:
				first = t
			hauled = now
	var out := {"shape": shape, "land": land_order, "drivers": drivers, "seed": rng_seed, "done": hauled == n,
		"seconds": t, "metres": driven, "first_s": first, "wait_s": waits / maxf(hauled, 1.0), "trips": trips,
		"worst_trip_m": worst_trip, "no_route_s": no_route, "left": crew.bales.size(), "order": order,
		"fields": crew.reach.built if crew.reach else 0, "flooded": crew.reach.flooded if crew.reach else 0,
		"flood_ms": crew.reach.flood_usec / 1000.0 if crew.reach else 0.0, "worst_flood_ms": crew.reach.worst_usec / 1000.0 if crew.reach else 0.0}
	close()
	return out
