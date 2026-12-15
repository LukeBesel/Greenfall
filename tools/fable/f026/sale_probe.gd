extends RefCounted
## F026 probe. Drives a real SphereCrew as far records on a seeded grid and
## keeps a trace of every target a robot takes: the bale a driver goes for,
## the hex a cleaner claims, each sale, and who a painted order calls. The
## measures below answer one question: does a robot leave unfinished work for
## an equal job and then come back?

const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
const RINGS := 10

var grid: SphereGrid
var crew: SphereCrew
var t := 0.0
## {t, name, kind, cell, id}. kind: bale (a driver heads for one), load (it is
## on the forks), sale, job (a cleaner claims a hex), leave (it lets go of a
## hex that is still dirty), call / dismiss (a painted order).
var events: Array[Dictionary] = []
var metres := {}
var born := {}  # bale id -> when it was pressed
var taken_at := {}  # bale id -> when a driver loaded it
var _last := {}


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


## The caller adds the returned crew to the tree and frees it.
func build(p_grid: SphereGrid, rng_seed: int = 26, dirty: bool = false) -> SphereCrew:
	seed(rng_seed)
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0 if dirty else 1)
	cells.junk.fill(1.0 if dirty else 0.0)
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	return crew


## The cell `steps` hexes from the hub, leaving by its neighbour `side`.
func cell_out(side: int, steps: int) -> int:
	var c := HUB
	var away := grid.centers[grid.neighbors(HUB)[side % grid.neighbors(HUB).size()]]
	for i: int in steps:
		var best := c
		var far := -INF
		for nb: int in grid.neighbors(c):
			var gain := grid.distance_m(nb, HUB) - 0.35 * grid.centers[nb].angle_to(away) * grid.radius_m
			if gain > far:
				far = gain
				best = nb
		c = best
	return c


## A pressed bale at `cell`, as SphereCrew._drop_bale records one.
func add_bale(cell: int, value: float = 10.0) -> int:
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "cell": cell, "dir": grid.centers[cell], "value": value, "units": 10.0,
		"claimed": "", "info": SphereBales.bale_info(10.0)})
	return crew._bale_seq


func step(seconds: float, each: Callable = Callable()) -> void:
	var left := seconds
	while left > 0.0:
		if each.is_valid():
			each.call()
		var before := {}
		for u: Dictionary in crew.units:
			before[u["name"]] = crew.unit_dir(u)
		crew.tick(STEP_S)
		t += STEP_S
		left -= STEP_S
		_record(before)


func _note(u: Dictionary, kind: String, cell: int, id: int = -1) -> void:
	events.append({"t": t, "name": str(u["name"]), "kind": kind, "cell": cell, "id": id})


func _record(before: Dictionary) -> void:
	var lying := {}
	for o: Dictionary in crew.bales:
		lying[int(o["id"])] = true
		if not born.has(int(o["id"])):
			born[int(o["id"])] = t
	for id: int in born:
		if not lying.has(id) and not taken_at.has(id):
			taken_at[id] = t
	for u: Dictionary in crew.units:
		var name := str(u["name"])
		metres[name] = float(metres.get(name, 0.0)) + (before[name] as Vector3).angle_to(crew.unit_dir(u)) * grid.radius_m
		var was: Dictionary = _last.get(name, {"job": -1, "bale": -1, "carry": 0, "hauled": 0.0, "called": false})
		var job := int(u["job"])
		if job != int(was["job"]):
			if int(was["job"]) >= 0 and crew.cells.is_dirty(int(was["job"])):
				_note(u, "leave", int(was["job"]))
			if job >= 0:
				_note(u, "job", job)
		var bale := int(u["bale"])
		if bale >= 0 and bale != int(was["bale"]):
			var bi := crew._bale_index(bale)
			_note(u, "bale", int(crew.bales[bi]["cell"]) if bi >= 0 else -1, bale)
		var carry := (u["carry"] as Array).size()
		if carry > int(was["carry"]):
			_note(u, "load", crew.unit_cell(u), int(was["bale"]))
		if float(u["log"]["hauled"]) > float(was["hauled"]):
			_note(u, "sale", crew.unit_cell(u))
		var called := crew.is_called(u)
		if called != bool(was["called"]):
			_note(u, "call" if called else "dismiss", crew.unit_cell(u))
		_last[name] = {"job": job, "bale": bale, "carry": carry, "hauled": float(u["log"]["hauled"]), "called": called}


func count(kind: String, unit_name: String = "") -> int:
	var n := 0
	for e: Dictionary in events:
		if str(e["kind"]) == kind and (unit_name == "" or str(e["name"]) == unit_name):
			n += 1
	return n


## The cells of one kind of event for a robot, in order.
func cells_of(kind: String, unit_name: String) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in events:
		if str(e["kind"]) == kind and str(e["name"]) == unit_name:
			out.append(int(e["cell"]))
	return out


## A driver that aims at one bale and then at another without having loaded
## the first. Each is a changed mind on the road.
func retargets(unit_name: String = "") -> int:
	var n := 0
	var open := {}
	for e: Dictionary in events:
		if unit_name != "" and str(e["name"]) != unit_name:
			continue
		var who := str(e["name"])
		match str(e["kind"]):
			"bale":
				if open.has(who) and int(open[who]) != int(e["id"]):
					n += 1
				open[who] = int(e["id"])
			"load", "sale":
				open.erase(who)
	return n


## Within one load: the driver picks up at hex X, drives to another hex, and
## comes back to X before selling. Each is one swing between equal piles.
func ping_pongs(unit_name: String = "") -> int:
	var n := 0
	var trail := {}
	for e: Dictionary in events:
		if unit_name != "" and str(e["name"]) != unit_name:
			continue
		var who := str(e["name"])
		if str(e["kind"]) == "sale":
			trail.erase(who)
		elif str(e["kind"]) == "bale":
			var seq: Array = trail.get(who, [])
			if seq.size() >= 2 and int(seq.back()) != int(e["cell"]) and seq.has(int(e["cell"])):
				n += 1
			if seq.is_empty() or int(seq.back()) != int(e["cell"]):
				seq.append(int(e["cell"]))
			trail[who] = seq
	return n


## Loads that visited more than one pile farther apart than `apart_m`.
func crossings(apart_m: float, unit_name: String = "") -> int:
	var n := 0
	var last := {}
	for e: Dictionary in events:
		if unit_name != "" and str(e["name"]) != unit_name:
			continue
		var who := str(e["name"])
		if str(e["kind"]) == "sale":
			last.erase(who)
		elif str(e["kind"]) == "bale":
			if last.has(who) and grid.distance_m(int(last[who]), int(e["cell"])) > apart_m:
				n += 1
			last[who] = int(e["cell"])
	return n


## Longest time a bale lay before a driver loaded it (bales still lying count
## up to now).
func longest_wait() -> float:
	var worst := 0.0
	for id: int in born:
		worst = maxf(worst, float(taken_at.get(id, t)) - float(born[id]))
	return worst


func sold() -> int:
	var n := 0
	for u: Dictionary in crew.units:
		n += int(u["log"]["hauled"])
	return n


func haul_metres() -> float:
	var m := 0.0
	for u: Dictionary in crew.units:
		if str(u["role"]) == "haul":
			m += float(metres.get(str(u["name"]), 0.0))
	return m


## A cleaner that lets go of a hex that is still dirty and comes back to it
## after working somewhere else.
func returns(unit_name: String = "") -> int:
	var n := 0
	var left := {}
	for e: Dictionary in events:
		if unit_name != "" and str(e["name"]) != unit_name:
			continue
		var who := str(e["name"])
		if str(e["kind"]) == "leave":
			if not left.has(who):
				left[who] = {}
			left[who][int(e["cell"])] = true
		elif str(e["kind"]) == "job" and left.has(who) and (left[who] as Dictionary).has(int(e["cell"])):
			n += 1
	return n


func total_metres() -> float:
	var m := 0.0
	for k: String in metres:
		m += float(metres[k])
	return m
