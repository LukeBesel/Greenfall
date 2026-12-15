extends RefCounted
## F007 arena: a real SphereCrew run as far records on a seeded grid, with a hiring
## policy that adds one robot each build interval. The same layout, seed and clock are
## replayed for each policy, so only the choice of robot type differs.
##
## Nothing here is wired into the game. No GameState money is spent: the arena compares
## what the hired crew cashes, not what it costs (both robot types are in the report).

const GRID_LEVEL := 5
const STEP_S := 0.5
const RETRY_S := 5.0

var grid: SphereGrid
var crew: SphereCrew
var sites: Array = []
var t := 0.0
var hires: Array[String] = []
var idle_robot_s := 0.0     # robot-seconds spent idle
var waiting_bale_s := 0.0   # bale-seconds spent loose and unclaimed
var held := 0               # build intervals where the policy chose to buy nothing
var cashed_s := 0.0         # integral of the cashed total over time (earlier income scores higher)
var done_at := -1.0         # when the last dirty hex was clean and the last bale sold
var spend := {"cubes": 0.0, "parts": 0.0}


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


## layout: {hubs: [cell, ...], rings: region rings, dirt: {hub cell: rings of dirty ground},
##          dirt_from: {hub cell: first dirty ring (default 1)}, bales: {hub cell: loose bales at start}}
## The caller adds `crew` to the tree and frees it.
func build(p_grid: SphereGrid, layout: Dictionary, rng_seed: int = 7) -> SphereCrew:
	seed(rng_seed)
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(0.0)
	var hubs: Array = layout.hubs
	for h: int in hubs:
		var from := int((layout.get("dirt_from", {}) as Dictionary).get(h, 1))
		var inner := {}
		for c: int in grid.cells_around(h, from - 1):
			inner[c] = true
		for c: int in grid.cells_around(h, int((layout.dirt as Dictionary).get(h, 0))):
			if not inner.has(c):
				cells.junk[c] = 1.0
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = int(layout.get("rings", 6))
	crew.hub_cell = int(hubs[0])
	crew.depot_cell = int(hubs[0])
	crew.hubs = PackedInt32Array(hubs)
	sites = []
	for h: int in hubs:
		sites.append({"cell": h})
	return crew


## Loose bales near a hub, as a cleaner would have left them (call after the crew is in the tree).
func seed_bales(layout: Dictionary) -> void:
	for h: int in (layout.get("bales", {}) as Dictionary):
		var ring: PackedInt32Array = grid.cells_around(h, 3)
		for i: int in int(layout.bales[h]):
			var c: int = ring[(i * 7 + 3) % ring.size()]
			crew._bale_seq += 1
			crew.bales.append({"id": crew._bale_seq, "cell": c, "dir": grid.centers[c], "value": 10.0, "units": 10.0,
				"claimed": "", "info": SphereBales.bale_info(10.0)})


func dirty_left() -> int:
	var n := 0
	for h: Dictionary in sites:
		for c: int in grid.cells_around(int(h.cell), crew.rings):
			if crew.cells.is_dirty(c):
				n += 1
	return n


func _forks_empty() -> bool:
	for u: Dictionary in crew.units:
		if not (u.carry as Array).is_empty() or float(u.hopper) > 0.0:
			return false
	return true


## Runs `total_s`, starting with `starters` and calling policy.call(self) -> type ("" = hold)
## every `every_s` until `max_hires` robots were added.
func run(total_s: float, every_s: float, max_hires: int, starters: Array, policy: Callable) -> Dictionary:
	for kind: String in starters:
		BotFabricator.spawn_on_globe(crew, sites, kind, 0)
	var next_hire := every_s
	var added := 0
	while t < total_s:
		crew.tick(STEP_S)
		t += STEP_S
		for u: Dictionary in crew.units:
			if str(u.mode) == "idle":
				idle_robot_s += STEP_S
		for b: Dictionary in crew.bales:
			if str(b.get("claimed", "")) == "":
				waiting_bale_s += STEP_S
		cashed_s += crew.cashed * STEP_S
		if done_at < 0.0 and crew.bales.is_empty() and int(t) % 30 == 0 and is_equal_approx(t, floorf(t)) and dirty_left() == 0 and _forks_empty():
			done_at = t
		if t >= next_hire and added < max_hires:
			var kind: String = policy.call(self)
			if kind == "":
				# The line asks again, as the game does each frame: here every RETRY_S.
				if is_equal_approx(next_hire, floorf(next_hire / every_s) * every_s):
					held += 1
				next_hire += RETRY_S + 0.001
				continue
			next_hire = t + every_s
			BotFabricator.spawn_on_globe(crew, sites, kind, 0)
			hires.append(kind)
			added += 1
			var price := BotFabricator.robot_cost(kind, "verdance")
			spend.cubes += float(price.cubes)
			spend.parts += float(price.parts)
	var cleaners := 0
	var drivers := 0
	for u: Dictionary in crew.units:
		if str(u.role) == "haul":
			drivers += 1
		else:
			cleaners += 1
	return {"cashed": crew.cashed, "loose": crew.bales.size(), "dirty": dirty_left(), "cleaners": cleaners, "drivers": drivers,
		"hired": added, "held": held, "avg_cashed": cashed_s / maxf(t, 1.0), "done_at": done_at, "spend": spend.cubes, "idle_robot_s": idle_robot_s, "waiting_bale_s": waiting_bale_s, "order": "".join(hires.map(func(k: String) -> String: return "S" if k == "scoopie" else "H"))}
