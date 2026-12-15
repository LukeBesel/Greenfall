extends RefCounted
## F176 probe: a real crew (far records) on a seeded all-dirty grid, with every job change
## recorded. Modelled on tools/fable/f021/dispatch_probe.gd, but builds the policy crew.

const Policies := preload("res://systems/fable/f176/order_policies.gd")
const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
const RINGS := 14

var grid: SphereGrid
var crew: SphereCrew
var t := 0.0
var jobs: Array[Dictionary] = []   # {t, name, cell, painted}
var finished: Array[int] = []
var metres := 0.0
var _last := {}
var _at := {}


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


func build(p_grid: SphereGrid, policy: String, budget: int, rng_seed: int) -> SphereCrew:
	seed(rng_seed)
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	crew = Policies.new()
	crew.set("policy", policy)
	crew.set("local_budget", budget)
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
		var z: Dictionary = crew.zones.get("clean", {})
		for u: Dictionary in crew.units:
			var job := int(u["job"])
			if job >= 0 and int(_last.get(u["name"], -1)) != job:
				jobs.append({"t": t, "name": str(u["name"]), "cell": job, "painted": z.has(job)})
			_last[u["name"]] = job
			var dir: Vector3 = crew.unit_dir(u)
			if _at.has(u["name"]):
				metres += (_at[u["name"]] as Vector3).angle_to(dir) * grid.radius_m
			_at[u["name"]] = dir
		if until.is_valid() and until.call():
			return


func open_in(area: Dictionary) -> int:
	var n := 0
	for c: int in area:
		if crew.cells.is_dirty(c):
			n += 1
	return n


func dirty_any(cells: Array) -> bool:
	for c: int in cells:
		if crew.cells.is_dirty(c):
			return true
	return false
