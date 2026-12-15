extends RefCounted
## F108: painted cleaning groups under paint, erase, cleaning and Continue,
## on a real SphereCrew, against an independent model of what should be
## announced. Events are [kind, cell]:
##   "paint", "erase"   the Command brush (set_zone_cell)
##   "lumi"             the player clears the tile (the crew sees it at its 1 s prune)
##   "robot"            a cleaner finishes the tile (SphereCrew._work, the real path)
##   "reload"           save and load; cell 1 = before the crew's next prune
##                      (inside the second after the last event), 0 = after it

const Ledger := preload("res://systems/fable/f108/completion_ledger.gd")
const GRID_LEVEL := 5
const HUB := 100

var grid: SphereGrid
var crew: SphereCrew
var use_ledger := false
var announced: Array[int] = []
var _worker: Dictionary


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


## The caller adds the returned crew to the tree and frees it.
func build(p_grid: SphereGrid, ledger: bool) -> SphereCrew:
	grid = p_grid
	use_ledger = ledger
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = 10
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.area_finished.connect(func(n: int) -> void: announced.append(n))
	_worker = crew.spawn("scoopie", 0, grid.cells_around(HUB, 6)[-1], HUB, "", "clean")
	_worker["mode"] = "idle"
	return crew


## Applies one event. Returns the sizes announced by it.
func apply(ev: Array) -> Array[int]:
	var before := announced.size()
	var c := int(ev[1])
	match str(ev[0]):
		"paint":
			crew.set_zone_cell("clean", c, true)
		"erase":
			crew.set_zone_cell("clean", c, false)
		"lumi":
			crew.cells.set_junk(c, 0.0)
		"robot":
			if crew.cells.is_dirty(c) and not crew.is_claimed(c):
				_worker = crew.units[0]
				_worker["hopper"] = 0.0
				_worker["job"] = c
				_worker["mode"] = "work"
				crew._claimed[c] = _worker["name"]
				crew._work(_worker, 100000.0)
				if int(_worker["job"]) == c:
					crew._finish_job(_worker)
				_worker.erase("stay_at")
				_worker.erase("sweep_near")
				_worker.erase("sweep_area")
				_worker["mode"] = "idle"
		"reload":
			if c == 0:
				crew.prune_zones()
			var saved: Dictionary = JSON.parse_string(JSON.stringify(Ledger.save(crew) if use_ledger else crew.to_dict()))
			if use_ledger:
				Ledger.load(crew, saved)
			else:
				crew.from_dict(saved)
			_worker = crew.units[0]
	return announced.slice(before)


## The crew's once-a-second prune (what tick() runs).
func prune() -> Array[int]:
	var before := announced.size()
	crew.prune_zones()
	if crew.zones.has("clean") and (crew.zones["clean"] as Dictionary).is_empty():
		crew.clear_zone("clean")
	return announced.slice(before)


# --- The model ------------------------------------------------------------------------------------

## What should be announced by a whole trace: the sizes, in order. A group is
## an edge-connected set of painted tiles; it is announced once, when its
## last tile is clean, if any of its tiles was dirty while painted. Continue
## changes nothing.
static func expected(g: SphereGrid, dirty_at_start: Dictionary, trace: Array) -> Array[int]:
	var dirty := dirty_at_start.duplicate()
	var painted := {}
	var worked := {}
	var out: Array[int] = []
	for i: int in trace.size():
		var ev: Array = trace[i]
		var c := int(ev[1])
		match str(ev[0]):
			"paint":
				if not painted.has(c):
					painted[c] = true
					if dirty.has(c):
						worked[c] = true
			"erase":
				painted.erase(c)
				worked.erase(c)
			"lumi", "robot":
				dirty.erase(c)
		# The crew settles at its prune: after every event except just before
		# a reload that comes inside the same second.
		var next_is_early_reload: bool = i + 1 < trace.size() and str(trace[i + 1][0]) == "reload" and int(trace[i + 1][1]) == 1
		if next_is_early_reload:
			continue
		var seen := {}
		var sizes: Array[int] = []
		for cell: int in painted.keys():
			if seen.has(cell):
				continue
			var group: Array[int] = [cell]
			seen[cell] = true
			var j := 0
			while j < group.size():
				for nb: int in g.neighbors(group[j]):
					if painted.has(nb) and not seen.has(nb):
						seen[nb] = true
						group.append(nb)
				j += 1
			var done := true
			var real := false
			for m: int in group:
				if dirty.has(m):
					done = false
				if worked.has(m):
					real = true
			if done:
				for m: int in group:
					painted.erase(m)
					worked.erase(m)
				if real:
					sizes.append(group.size())
		sizes.sort()
		out.append_array(sizes)
	return out


## Runs a trace on the crew: the sizes announced, in order (sorted within a step).
func run(trace: Array) -> Array[int]:
	var out: Array[int] = []
	for i: int in trace.size():
		var got := apply(trace[i])
		var early: bool = i + 1 < trace.size() and str(trace[i + 1][0]) == "reload" and int(trace[i + 1][1]) == 1
		if not early:
			got.append_array(prune())
		got.sort()
		out.append_array(got)
	return out


static func random_trace(g: SphereGrid, rng: RandomNumberGenerator, length: int, reloads: bool) -> Array:
	var area := g.cells_around(HUB, 2)
	var trace: Array = []
	for i: int in length:
		var roll := rng.randf()
		var c: int = area[rng.randi_range(0, area.size() - 1)]
		if roll < 0.42:
			trace.append(["paint", c])
		elif roll < 0.52:
			trace.append(["erase", c])
		elif roll < 0.70:
			trace.append(["lumi", c])
		elif roll < 0.88 or not reloads:
			trace.append(["robot", c])
		else:
			trace.append(["reload", rng.randi_range(0, 1)])
	return trace


## Shortest sub-trace that still differs (one event removed at a time).
static func minimize(trace: Array, differs: Callable) -> Array:
	var cur := trace.duplicate()
	var changed := true
	while changed:
		changed = false
		var i := 0
		while i < cur.size():
			var cut := cur.duplicate()
			cut.remove_at(i)
			if differs.call(cut):
				cur = cut
				changed = true
			else:
				i += 1
	return cur
