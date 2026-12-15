extends RefCounted
## [F051] The leak check. A "world" is {list name: Array of things}. answers() asks every question
## SignalQuery has, from many places and at many zooms, and returns one text. scramble_hidden()
## returns a second world that differs only out of signal: hidden things moved (also to the hexes
## right against the signal's edge), dropped, added, their payload changed, the lists' hidden
## entries shuffled in among the seen ones. If the two texts differ, something leaked.
##
## naive_answers() answers the same questions the way a screen does when it reads the world
## directly; the tests use it to show the check does catch a leak.

const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")
const SignalQuery := preload("res://systems/fable/f051/signal_query.gd")

const ZOOMS_M: Array[float] = [15.0, 45.0, 120.0, 400.0, 1.0e9]
const MERGES_M: Array[float] = [12.0, 60.0]


## Places questions are asked from: every source would be too few, so take seen cells spread over
## the mask, the mask's edge, and places well outside it.
static func probe_dirs(mask: SignalMask, rng: RandomNumberGenerator, n: int = 6) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cells: PackedInt32Array = mask.cells()
	for i: int in n:
		if not cells.is_empty():
			out.append(mask.grid.centers[cells[rng.randi() % cells.size()]])
		out.append(_random_dir(rng))
	for c: int in edge_cells(mask).slice(0, n):
		out.append(mask.grid.centers[c])
	return out


static func _random_dir(rng: RandomNumberGenerator) -> Vector3:
	var z: float = rng.randf_range(-1.0, 1.0)
	var a: float = rng.randf_range(0.0, TAU)
	var r: float = sqrt(maxf(0.0, 1.0 - z * z))
	return Vector3(r * cos(a), z, r * sin(a))


## Hidden cells that touch a seen cell: the closest a hidden thing can stand.
static func edge_cells(mask: SignalMask) -> PackedInt32Array:
	var out := PackedInt32Array()
	var got: Dictionary = {}
	for c: int in mask.cells():
		for j: int in mask.grid.neighbors(c):
			if j >= 0 and not mask.sees_cell(j) and not got.has(j):
				got[j] = true
				out.append(j)
	out.sort()
	return out


## A place out of signal: half the time in a hex against the edge, off its centre.
static func hidden_dir(mask: SignalMask, rng: RandomNumberGenerator, edge: PackedInt32Array) -> Vector3:
	for attempt: int in 200:
		var d: Vector3
		if not edge.is_empty() and rng.randf() < 0.5:
			var c: int = edge[rng.randi() % edge.size()]
			d = (mask.grid.centers[c] + _random_dir(rng) * (0.45 * 10.0 / mask.grid.radius_m) * rng.randf()).normalized()
		else:
			d = _random_dir(rng)
		if not mask.sees_dir(d):
			return d
	return Vector3.ZERO  # The mask covers the planet: nothing can be hidden.


static func scramble_hidden(mask: SignalMask, world: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var q := SignalQuery.new(mask)
	var edge: PackedInt32Array = edge_cells(mask)
	var out: Dictionary = {}
	var names: Array = world.keys()
	names.sort()
	for name: Variant in names:
		var seen_part: Array = []
		var hidden_part: Array = []
		for it: Dictionary in world[name]:
			if q.shows(it):
				seen_part.append(it.duplicate(true))
				continue
			var roll: float = rng.randf()
			if roll < 0.25:
				continue  # dropped
			var moved: Dictionary = it.duplicate(true)
			moved.erase("cell")
			var d: Vector3 = hidden_dir(mask, rng, edge)
			if d == Vector3.ZERO:
				continue
			moved["dir"] = d
			if roll > 0.6:
				moved["value"] = rng.randf() * 1000.0
				moved["mode"] = "scrambled"
			hidden_part.append(moved)
		for k: int in rng.randi_range(0, 6):
			var d2: Vector3 = hidden_dir(mask, rng, edge)
			if d2 != Vector3.ZERO:
				hidden_part.append({"id": "%s:new:%d" % [str(name), k], "dir": d2, "value": rng.randf() * 50.0})
		# Hidden entries go in anywhere; the seen ones keep their order among themselves.
		var merged: Array = seen_part
		for h: Variant in hidden_part:
			merged.insert(rng.randi_range(0, merged.size()), h)
		out[name] = merged
	return out


static func _ask(q: SignalQuery, world: Dictionary, probes: Array[Vector3]) -> Array:
	var rows: Array = []
	var names: Array = world.keys()
	names.sort()
	for name: Variant in names:
		var items: Array = world[name]
		rows.append([name, "seen", q.seen(items), "count", q.count(items)])
		for m: float in MERGES_M:
			rows.append([name, "clusters", m, q.clusters(items, m)])
		for p: Vector3 in probes:
			rows.append([name, "nearest", p, q.nearest(items, p), q.nearest(items, p, 80.0)])
			for z: float in ZOOMS_M:
				rows.append([name, "view", p, z, q.in_view(items, p, z), q.offscreen(items, p, z)])
	return rows


static func answers(mask: SignalMask, world: Dictionary, probes: Array[Vector3]) -> String:
	return var_to_str(_ask(SignalQuery.new(mask), world, probes))


## The same questions put to any gate (the tests pass deliberately leaky ones).
static func answers_with(q: SignalQuery, world: Dictionary, probes: Array[Vector3]) -> String:
	return var_to_str(_ask(q, world, probes))


## The same questions with no mask in the way, as code that loops over the world itself answers.
static func naive_answers(grid: SphereGrid, world: Dictionary, probes: Array[Vector3]) -> String:
	var open := SignalMask.new(grid)
	open.add_source(Vector3.UP, open.whole_planet_m())
	return var_to_str(_ask(SignalQuery.new(open), world, probes))


## A seeded world of loose things over the whole planet, some right at the signal's edge.
static func random_world(mask: SignalMask, rng: RandomNumberGenerator, per_list: int = 40) -> Dictionary:
	var world: Dictionary = {}
	var cells: PackedInt32Array = mask.cells()
	var edge: PackedInt32Array = edge_cells(mask)
	for name: String in ["crews", "targets", "hints"]:
		var items: Array = []
		for i: int in per_list:
			var d: Vector3
			var roll: float = rng.randf()
			if roll < 0.4 and not cells.is_empty():
				d = (mask.grid.centers[cells[rng.randi() % cells.size()]] + _random_dir(rng) * (3.0 / mask.grid.radius_m)).normalized()
			elif roll < 0.7 and not edge.is_empty():
				d = mask.grid.centers[edge[rng.randi() % edge.size()]]
			else:
				d = _random_dir(rng)
			items.append({"id": "%s:%d" % [name, i], "dir": d, "value": float(rng.randi_range(1, 99)), "mode": "work"})
		world[name] = items
	return world
