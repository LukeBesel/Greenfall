extends RefCounted
## F177 fuzz: random direct orders, paint, erasing, call counts, hires, transfers, Lumi cleaning
## a tile and time passing, on a real crew (far records). After every step:
##   D1 a direct order is still the robot's job, unless its tile is clean, the robot got a newer
##      explicit command, or the tile is on the crew's own stall list
##   D2 every claim has exactly one robot on it and every robot on a job holds its claim
##   D3 no two robots hold the same tile

const Arbiter := preload("res://systems/fable/f177/order_arbiter.gd")
const HUB := 100
const RINGS := 10
const STEP_S := 0.25

var grid: SphereGrid
var crew: SphereCrew
var seen := {}
var trail: Array[String] = []
var _orders := {}   # robot name -> tile


func build(p_grid: SphereGrid, arbitrate: bool, rng_seed: int) -> SphereCrew:
	seed(rng_seed)
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	crew = Arbiter.new()
	crew.set("arbitrate", arbitrate)
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	return crew


func _note(op: String) -> void:
	seen[op] = int(seen.get(op, 0)) + 1
	trail.append(op)


## Returns "" when clean, else the first fault and the steps before it.
func run(rng_seed: int, steps: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var region: Array = Array(grid.cells_around(HUB, RINGS - 2))
	for i: int in 3:
		crew.spawn("scoopie", 0, region[rng.randi_range(0, 18)], HUB)
	for i: int in steps:
		var u: Dictionary = crew.units[rng.randi_range(0, crew.units.size() - 1)]
		var cell: int = region[rng.randi_range(0, region.size() - 1)]
		match rng.randi_range(0, 9):
			0, 1, 2:
				var had := int(u.job)
				crew.order(u, cell)
				if int(u.job) == cell and had != cell:
					_orders[str(u.name)] = cell
					# A tile taken from another robot ends that robot's own order (D1 allows it:
					# only possible when its order was not direct, so nothing is tracked for it).
					_note("order")
				else:
					_note("order refused")
			3:
				for c: int in grid.cells_around(cell, 1):
					crew.set_zone_cell("clean", c, true)
				_note("paint")
			4:
				crew.set_zone_cell("clean", cell, false)
				for c: int in crew.zones.get("clean", {}).keys().slice(0, 2):
					crew.set_zone_cell("clean", c, false)
				_note("erase")
			5:
				crew.set_zone_count("clean", rng.randi_range(0, 3), HUB)
				_note("count")
			6:
				if crew.units.size() < 7:
					crew.spawn("scoopie", 0, region[rng.randi_range(0, 18)], HUB)
					_note("hire")
			7:
				if rng.randf() < 0.3:
					crew.transfer(u, HUB)
					_orders.erase(str(u.name))
					_note("transfer")
			8:
				if crew.cells.is_dirty(cell):
					crew.cells.set_junk(cell, 0.0)
					crew.cells.set_state(cell, 1)
					_note("lumi")
		var span := rng.randf_range(0.5, 40.0)
		while span > 0.0:
			crew.tick(STEP_S)
			span -= STEP_S
		var fault := _check()
		if fault != "":
			return "%s at step %d after: %s" % [fault, i, " ".join(trail.slice(maxi(0, trail.size() - 10)))]
	return ""


func _check() -> String:
	var by_name := {}
	for u: Dictionary in crew.units:
		by_name[str(u.name)] = u
	for who: String in _orders.keys():
		var cell := int(_orders[who])
		var u: Dictionary = by_name[who]
		if int(u.job) == cell:
			continue
		if not crew.cells.is_dirty(cell) or float(crew._skip.get(cell, -1.0)) >= crew._t:
			_orders.erase(who)  # finished, or the crew gave the tile up after a stall
			continue
		return "D1 %s lost its direct order to tile %d (now on %d, %s)" % [who, cell, int(u.job), str(u.mode)]
	var held := {}
	for u: Dictionary in crew.units:
		var job := int(u.job)
		if job < 0:
			continue
		if held.has(job):
			return "D3 tile %d held by %s and %s" % [job, str(held[job]), str(u.name)]
		held[job] = str(u.name)
		if str(crew._claimed.get(job, "")) != str(u.name):
			return "D2 %s works tile %d without its claim (claim: %s)" % [str(u.name), job, str(crew._claimed.get(job, ""))]
	for c: int in crew._claimed:
		if not held.has(c):
			return "D2 tile %d is claimed by %s, who is not on it" % [c, str(crew._claimed[c])]
	return ""
