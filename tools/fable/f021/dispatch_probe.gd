extends RefCounted
## F021 probe. Drives a real SphereCrew as far records over a seeded all-dirty
## grid and records every job change, so a test or a report can ask where each
## cleaner went after a painted patch. No game state is replaced or mocked.

const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
## Rings of the hub's region. A far island sits FAR_RINGS out, inside it.
const RINGS := 10
const FAR_RINGS := 8

var grid: SphereGrid
var crew: SphereCrew
var t := 0.0
## {t, name, cell, painted}: one row for each job a cleaner takes.
var jobs: Array[Dictionary] = []
var finished: Array[int] = []
var _last := {}


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


## The caller adds the returned crew to the tree and frees it.
func build(p_grid: SphereGrid, rng_seed: int = 21) -> SphereCrew:
	seed(rng_seed)
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.area_finished.connect(func(n: int) -> void: finished.append(n))
	return crew


func paint(cells: Array) -> void:
	for c: int in cells:
		crew.set_zone_cell("clean", c, true)


## Cells within `rings` of any cell of `patch`.
func around(patch: Array, rings: int = 2) -> Dictionary:
	var out := {}
	for c: int in patch:
		for n: int in grid.cells_around(c, rings):
			out[n] = true
	return out


func step(seconds: float, until: Callable = Callable()) -> void:
	var left := seconds
	while left > 0.0:
		crew.tick(STEP_S)
		t += STEP_S
		left -= STEP_S
		_record()
		if until.is_valid() and until.call():
			return


func _record() -> void:
	var z: Dictionary = crew.zones.get("clean", {})
	for u: Dictionary in crew.units:
		var job := int(u["job"])
		if job >= 0 and int(_last.get(u["name"], -1)) != job:
			jobs.append({"t": t, "name": str(u["name"]), "cell": job, "painted": z.has(job)})
		_last[u["name"]] = job


func jobs_of(unit_name: String, from_t: float = 0.0) -> Array[int]:
	var out: Array[int] = []
	for j: Dictionary in jobs:
		if str(j["name"]) == unit_name and float(j["t"]) >= from_t:
			out.append(int(j["cell"]))
	return out


## Work left that a cleaner may take inside `area`.
func open_in(area: Dictionary) -> int:
	var n := 0
	for c: int in area:
		if crew.cells.is_dirty(c):
			n += 1
	return n


## Dirty cells of `area` no cleaner holds: work a free cleaner could take now.
func free_in(area: Dictionary) -> int:
	var n := 0
	for c: int in area:
		if crew.cells.is_dirty(c) and not crew.is_claimed(c):
			n += 1
	return n


## Jobs taken outside `area` while it still held free work, after `from_t`.
## Each is a trip away from unfinished local ground.
func strays(area: Dictionary, from_t: float, dirty_log: Array) -> int:
	var n := 0
	for j: Dictionary in jobs:
		if float(j["t"]) < from_t or area.has(int(j["cell"])):
			continue
		for row: Array in dirty_log:
			if float(row[0]) >= float(j["t"]):
				if int(row[1]) > 0:
					n += 1
				break
	return n
