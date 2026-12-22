extends RefCounted
## F178 probe: a real crew (far records) on a seeded all-dirty grid with a pond and an
## island in it, and a painted stroke that runs from the shore across the water onto the
## island. Records completions, failed routes, the open-order flag and search time.

const Rule := preload("res://systems/fable/f178/island_rule.gd")
const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
const RINGS := 14

var grid: SphereGrid
var crew: SphereCrew
var t := 0.0
var finished: Array = []      # [t, tiles]
var no_path := 0              # times a robot was sent to a tile and found no route
var island: Array[int] = []
var water: Array[int] = []
var shore: Array[int] = []    # painted mainland tiles
var stroke: Array[int] = []   # everything painted
var _idle := {}


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


func build(p_grid: SphereGrid, rule: String, rng_seed: int) -> SphereCrew:
	seed(rng_seed)
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	crew = Rule.new()
	crew.set("rule", rule)
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.area_finished.connect(func(n: int) -> void: finished.append([t, n]))
	return crew


## An island of `size` dirty tiles `out` rings from the base, with water all round it.
func add_island(out: int, size: int, pick: int = -1) -> void:
	var ring := grid.cells_around(HUB, out)
	var first: int = ring[pick] if pick != -1 else ring[-1]
	island = [first]
	var i := 0
	while island.size() < size:
		for nb: int in grid.neighbors(island[i]):
			if island.size() < size and not nb in island and nb != HUB:
				island.append(nb)
		i += 1
	water = []
	for c: int in island:
		for nb: int in grid.neighbors(c):
			if not nb in island and not nb in water:
				water.append(nb)
	for w: int in water:
		crew.cells.set_junk(w, 0.0)
		crew.cells.set_state(w, 5)


## Paint `n` shore tiles beside the pond, one water tile, and `on_island` island tiles: one
## edge-connected stroke.
func paint_across(n: int, on_island: int = 1) -> void:
	var bridge := -1
	for w: int in water:
		if island[0] in grid.neighbors(w):
			for nb: int in grid.neighbors(w):
				if not nb in water and not nb in island:
					bridge = w
			if bridge >= 0:
				break
	shore = []
	for nb: int in grid.neighbors(bridge):
		if not nb in water and not nb in island and shore.size() < n:
			shore.append(nb)
	var i := 0
	while shore.size() < n:
		for nb: int in grid.neighbors(shore[i]):
			if not nb in water and not nb in island and not nb in shore and shore.size() < n:
				shore.append(nb)
		i += 1
	stroke.assign(shore)
	stroke.append(bridge)
	stroke.append_array(island.slice(0, on_island))
	for c: int in stroke:
		crew.set_zone_cell("clean", c, true)


## A way onto the island appears (in the game: a repaired bridge). The painted water tile
## becomes clean land and the crew forgets its road map, as it does on a bridge repair.
func connect_island() -> void:
	crew.cells.set_state(stroke[shore.size()], 1)
	crew._forget_roads(HUB)


## Reachable unfinished painted work that has lost its paint (must stay 0).
func dropped_work(painted: Array) -> int:
	var z: Dictionary = crew.zones.get("clean", {})
	var n := 0
	for c: int in painted:
		if crew.cells.is_dirty(c) and not z.has(c) and crew.haul_land(HUB, c).has(c):
			n += 1
	return n


func step(seconds: float, until: Callable = Callable()) -> void:
	var left := seconds
	while left > 0.0:
		crew.tick(STEP_S)
		t += STEP_S
		left -= STEP_S
		for u: Dictionary in crew.units:
			var idle := str(u["idle"])
			if idle == "no path" and str(_idle.get(u["name"], "")) != "no path":
				no_path += 1
			_idle[u["name"]] = idle
		if until.is_valid() and until.call():
			return


func dirty_in(list: Array) -> int:
	var n := 0
	for c: int in list:
		if crew.cells.is_dirty(c):
			n += 1
	return n


func paint_left() -> int:
	return (crew.zones.get("clean", {}) as Dictionary).size()


func open_order() -> bool:
	return crew._open_paint(crew.zone_for("clean", HUB))
