extends RefCounted
## O050 rig: one town's crew for the same stretch of play, three ways, with an independent ledger.
##   live  - Lumi stands in the yard: SphereBot bodies step, SphereCrew.tick thinks (the town loaded)
##   far   - Lumi is on the other side of the planet: the same crew as far records (town unloaded,
##           planet still loaded: a local hop to another yard)
##   away  - Lumi is on another planet: the crew is saved (SphereCrew.to_dict, JSON round trip),
##           SphereWork.catch_up works its hubs exactly as OrbitCrews.catch_up builds them, and the
##           crew is restored (SphereCrew.from_dict) on landing, the order of SliceOrbit._load
##           (restore_crew, then RemoteProgress.arrive).
## Everything that moves junk, robots or money is the game's own code. The harness only places the
## focus (Lumi), paints the order, and keeps its own books:
##   - cell ledger: every region cell's junk before/after (which cells, not only how many)
##   - unit ledger: units taken from the ground = hoppers + bales lying + forks + sold
##   - travel ledger: metres each robot moved (sum of great-circle steps between samples)
##   - assignment ledger: each robot's hub, role, job, whether its painted order called it

const HOME := 100

var host: Node
var crew: SphereCrew
var focus: Node3D
var grid: SphereGrid
var terrain: SphereTerrain
var surface: SphereSurface
var region: PackedInt32Array
var order_cells: PackedInt32Array
var start_junk: PackedFloat32Array
var start_units := 0.0
var travel: Dictionary = {}  # robot name -> metres
var _last_dir: Dictionary = {}
var work_s: Dictionary = {}  # robot name -> seconds in mode "work"
var order_s: Dictionary = {}  # robot name -> seconds working a painted cell
var t := 0.0


func _init(p_host: Node, p_grid: SphereGrid, p_terrain: SphereTerrain, p_seed: int, fleet: Array, order_ring: int = 3, order_n: int = 6) -> void:
	host = p_host
	grid = p_grid
	terrain = p_terrain
	seed(p_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var cells := SphereCells.new(grid.cell_count())
	# Clean planet except the town's region, so the ledger sees every unit the crew can touch.
	cells.state.fill(1)
	cells.junk.fill(0.0)
	surface = SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	JunkCube.planet_radius = grid.radius_m
	crew = SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	region = crew.filter_land(HOME, SphereWork.region(grid, cells, HOME, crew.rings))
	# Seeded junk on every region cell (lakes stay lakes).
	for c: int in region:
		cells.state[c] = 0
		cells.set_junk(c, rng.randf_range(0.4, 1.0))
	cells.refresh_all()
	focus = Node3D.new()
	host.add_child(focus)
	crew.focus = focus
	away()
	for f: Array in fleet:
		crew.spawn(str(f[0]), int(f[1]), HOME, HOME)
	# The painted order: `order_n` dirty land cells on one side of the region at ring `order_ring`
	# (an edge-connected patch: the overlay's work order), worked first by every called cleaner.
	order_cells = PackedInt32Array()
	var ring: PackedInt32Array = grid.cells_around(HOME, order_ring)
	var inner: PackedInt32Array = grid.cells_around(HOME, order_ring - 1)
	var outer: Array[int] = []
	if order_n <= 0:
		ring = PackedInt32Array()
	for c: int in ring:
		if not inner.has(c) and region.has(c) and cells.is_dirty(c):
			outer.append(c)
	# Walk the ring as a connected chain from its first cell.
	var chain: Array[int] = []
	if not outer.is_empty():
		chain.append(outer[0])
	while not chain.is_empty() and chain.size() < order_n:
		var added := false
		for c: int in outer:
			if chain.has(c):
				continue
			if grid.neighbors(chain[-1]).has(c):
				chain.append(c)
				added = true
				break
		if not added:
			break
	for c: int in chain:
		order_cells.append(c)
	start_junk = PackedFloat32Array()
	for c: int in region:
		start_junk.append(cells.junk[c])
	start_units = on_ground()
	for u: Dictionary in crew.units:
		travel[u["name"]] = 0.0
		work_s[u["name"]] = 0.0
		order_s[u["name"]] = 0.0
		_last_dir[u["name"]] = crew.unit_dir(u)


func paint_order() -> void:
	for c: int in order_cells:
		crew.set_zone_cell("clean", c, true)


func close() -> void:
	crew.free()
	focus.free()


func beside() -> void:
	focus.global_position = surface.ground(grid.centers[HOME])


func away() -> void:
	focus.global_position = surface.ground(-grid.centers[HOME])


## Play `seconds` with the town loaded and Lumi in it (bodies) or elsewhere on the planet (records).
func play(seconds: float, live: bool, dt: float) -> void:
	if live:
		beside()
	else:
		away()
	for n: int in roundi(seconds / dt):
		for u: Dictionary in crew.units:
			if u["bot"] != null:
				(u["bot"] as SphereBot).set_process(false)
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)
		t += dt
		_sample(dt)


func _sample(dt: float) -> void:
	for u: Dictionary in crew.units:
		var n: String = u["name"]
		var d: Vector3 = crew.unit_dir(u)
		travel[n] = float(travel.get(n, 0.0)) + (_last_dir[n] as Vector3).angle_to(d) * surface.radius
		_last_dir[n] = d
		if str(u["mode"]) == "work":
			work_s[n] = float(work_s.get(n, 0.0)) + dt
			if order_cells.has(int(u["job"])):
				order_s[n] = float(order_s.get(n, 0.0)) + dt


## Lumi spends `seconds` of play on another planet: the save as the game writes it, catch_up as
## OrbitCrews.catch_up calls it (pace 1: the measured gap is the model's, not remote_factor's),
## then the crew restored from that save. Returns catch_up's result.
func away_trip(seconds: float, pace: float = 1.0) -> Dictionary:
	away()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	# SliceOrbit's landing order: restore_crew (from_dict) first, then RemoteProgress.arrive.
	crew.from_dict(saved)
	# The real OrbitCrews.catch_up on a bare OrbitPlanet (no junk view, no site manager, no world).
	var globe := OrbitPlanet.new()
	globe.grid = grid
	globe.cells = crew.cells
	var oc := OrbitCrews.new()
	oc.setup(globe)
	oc.crew = crew
	var res: Dictionary = oc.catch_up(seconds, pace)
	oc.free()
	globe.free()
	t += seconds
	for u: Dictionary in crew.units:
		_last_dir[u["name"]] = crew.unit_dir(u)
	return res


func on_ground() -> float:
	var s := 0.0
	for c: int in region:
		s += crew.cells.junk[c] * SphereWork.UNITS_PER_CELL
	return s


func cleaned_cells() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i: int in region.size():
		var c: int = region[i]
		if start_junk[i] > SphereCells.CLEAN_LEFT and not crew.cells.is_dirty(c):
			out.append(c)
	return out


func order_left() -> int:
	var n := 0
	for c: int in order_cells:
		if crew.cells.is_dirty(c):
			n += 1
	return n


## Mean ring (hex distance from the hub) of the cells cleaned: where the work actually went.
## Share of cells two runs both cleaned (Jaccard): same count is not same work.
static func overlap(a: PackedInt32Array, b: PackedInt32Array) -> float:
	var sa: Dictionary = {}
	for c: int in a:
		sa[c] = true
	var both := 0
	for c: int in b:
		if sa.has(c):
			both += 1
	var union: int = a.size() + b.size() - both
	return float(both) / union if union > 0 else 1.0


func mean_ring(list: PackedInt32Array) -> float:
	if list.is_empty():
		return 0.0
	var s := 0.0
	for c: int in list:
		s += grid.distance_m(HOME, c)
	return s / list.size() / 17.3


func held() -> Dictionary:
	var unit_value := CrewRate.units_value([{"type": "scoopie", "tier": 0}], 1.0)
	var hopper := 0.0
	var forks := 0.0
	for u: Dictionary in crew.units:
		hopper += float(u["hopper"])
		for v: float in u["carry"]:
			forks += v / unit_value
	var lying := 0.0
	for b: Dictionary in crew.bales:
		lying += float(b["value"]) / unit_value
	return {"hopper": hopper, "lying": lying, "forks": forks, "sold": crew.cashed / Hub.trade_mult() / unit_value}


func assignments() -> Array:
	var out: Array = []
	for u: Dictionary in crew.units:
		out.append({"name": u["name"], "hub": int(u["hub"]), "role": str(u["role"]), "job": int(u["job"]),
			"called": crew.is_called(u), "cell": crew.unit_cell(u), "ring": grid.distance_m(HOME, crew.unit_cell(u)) / 17.3})
	return out


func summary() -> Dictionary:
	var cl := cleaned_cells()
	var h := held()
	var tr_sum := 0.0
	var w_sum := 0.0
	var o_sum := 0.0
	for n: Variant in travel:
		tr_sum += float(travel[n])
	for n: Variant in work_s:
		w_sum += float(work_s[n])
		o_sum += float(order_s[n])
	return {"t": t, "taken": start_units - on_ground(), "cells": cl.size(), "mean_ring": mean_ring(cl),
		"order_left": order_left(), "order_n": order_cells.size(), "hopper": h["hopper"], "lying": h["lying"],
		"forks": h["forks"], "sold": h["sold"], "cashed": crew.cashed, "travel_m": tr_sum, "work_s": w_sum, "order_work_s": o_sum}
