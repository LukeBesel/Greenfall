extends GutTest
## F111 · A painted inlet whose last marked tiles are land, and the Skimmer's release into the
## unmarked water beside it. Real Verdance ground (seed 4471, the Wend carved through Bellford),
## the real SphereCrew. Fixture as tests/test_bellford_crew.gd builds it.

const SkimRoute := preload("res://systems/fable/f111/skim_route.gd")

var globe: OrbitPlanet
var town: Bellford
var crew: SphereCrew
var home: int
var river: PackedInt32Array  # water cells in the home region, nearest first
var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


func before_all() -> void:
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	var geo := BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, 4471)
	globe.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	globe.surface = SphereSurface.new(globe.grid.radius_m)
	globe.surface.height_fn = globe.terrain.height
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = p.state.duplicate()
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()
	town.bridge = BellfordBridge.new()
	add_child(town.bridge)
	town.bridge.setup(globe, geo, true)


func after_all() -> void:
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_money = GameState.currencies
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	globe.cells.junk.fill(0.0)
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	crew.hub_cell = home
	crew.depot_cell = home
	crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	crew.set_banks(5, town)
	river = PackedInt32Array()
	for c: int in globe.grid.cells_within(globe.grid.centers[home], crew.region_m() - 1.0, home):
		if globe.cells.state[c] == 5:
			river.append(c)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	GameState._income_log = _income
	SphereCrew.active = _active



class WetCrew extends SphereCrew:
	## The proposed diff, applied in a subclass so the real crew code runs around it.
	func _land_route(from: int, to: int, role: String) -> PackedInt32Array:
		if role == "skim":
			var wet := SkimRoute.wet_path(grid, cells, blocked, from, to)
			if not wet.is_empty():
				return wet
		return super(from, to, role)


func _swap_crew() -> void:
	var c2 := WetCrew.new()
	c2.visuals = false
	add_child_autofree(c2)
	c2.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	c2.hub_cell = home
	c2.depot_cell = home
	c2.hubs = crew.hubs
	c2.set_banks(5, town)
	crew = c2


## The painted inlet: `n` connected water cells starting from the river cell nearest home.
func _inlet(n: int) -> PackedInt32Array:
	var out := PackedInt32Array([river[0]])
	var i := 0
	while out.size() < n and i < out.size():
		for k: int in globe.grid.neighbors(out[i]):
			if out.size() < n and globe.cells.state[k] == 5 and not out.has(k):
				out.append(k)
		i += 1
	return out


func _ring(of: PackedInt32Array, water: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in of:
		for k: int in globe.grid.neighbors(c):
			if (globe.cells.state[k] == 5) == water and not of.has(k) and not out.has(k):
				out.append(k)
	return out


func _dirty(list: PackedInt32Array) -> int:
	var n := 0
	for c: int in list:
		n += 1 if crew.water_dirty(c) else 0
	return n


## Runs the real tick and returns what happened: when the paint emptied, when the last painted
## water came clean, the first job taken after that, dry cells the boat sat on between jobs.
func _play(painted_water: PackedInt32Array, beside: PackedInt32Array, u: Dictionary, limit_s: float = 2400.0) -> Dictionary:
	var out := {"paint_gone": -1.0, "inlet_clean": -1.0, "next_job": -1, "next_job_t": -1.0, "all_clean": -1.0,
		"dry_ticks": 0, "go_ticks": 0, "dry_cells": {}, "land_left_1s": -1, "jobs": []}
	var t := 0.0
	var dt := 0.25
	var wet := false
	var last_job := -1
	while t < limit_s:
		crew.tick(dt)
		t += dt
		var here := crew.unit_cell(u)
		if globe.cells.state[here] == 5:
			wet = true
		if int(u["job"]) != last_job and int(u["job"]) >= 0:
			last_job = int(u["job"])
			(out["jobs"] as Array).append(last_job)
		if wet and str(u["mode"]) == "go":
			out["go_ticks"] = int(out["go_ticks"]) + 1
			if globe.cells.state[here] != 5:
				out["dry_ticks"] = int(out["dry_ticks"]) + 1
				out["dry_cells"][here] = true
		if int(out["land_left_1s"]) < 0 and t >= 1.25:
			var land := 0
			for c: int in crew.zones.get("skim", {}):
				land += 1 if globe.cells.state[c] != 5 else 0
			out["land_left_1s"] = land
		if float(out["inlet_clean"]) < 0.0 and _dirty(painted_water) == 0:
			out["inlet_clean"] = t
		if float(out["paint_gone"]) < 0.0 and not crew.zones.has("skim"):
			out["paint_gone"] = t
		if float(out["inlet_clean"]) >= 0.0 and int(out["next_job"]) < 0 and int(u["job"]) >= 0 and not painted_water.has(int(u["job"])):
			out["next_job"] = int(u["job"])
			out["next_job_t"] = t
		if _dirty(painted_water) + _dirty(beside) == 0:
			out["all_clean"] = t
			break
	return out


func _setup_inlet(paint_land: bool, paint_water: bool = true) -> Dictionary:
	var water := _inlet(5)
	var land := _ring(water, false)
	var beside := _ring(water, true)
	for c: int in water:
		globe.cells.set_junk(c, 1.0)
	for c: int in beside:
		globe.cells.set_junk(c, 1.0)
	if paint_water:
		for c: int in water:
			crew.set_zone_cell("skim", c, true)
	if paint_land:
		for c: int in land:
			crew.set_zone_cell("skim", c, true)
	return {"water": water, "land": land, "beside": beside}


func test_land_paint_never_holds_the_order_open() -> void:
	var s := _setup_inlet(true)
	assert_gt((s["land"] as PackedInt32Array).size(), 0, "the stroke runs up the bank")
	assert_gt((s["beside"] as PackedInt32Array).size(), 0, "unmarked water lies beside it")
	var u := crew.spawn("skimmer", 0, home, home)
	var r := _play(s["water"], s["beside"], u)
	print("[f111] land+water paint: ", r)
	assert_eq(int(r["land_left_1s"]), 0, "dry paint is dropped at the first zone check")
	assert_gt(float(r["inlet_clean"]), 0.0, "the painted water came clean")
	assert_lt(float(r["paint_gone"]) - float(r["inlet_clean"]), 1.26, "the order closes within one zone check of its last water tile")
	assert_true((s["beside"] as PackedInt32Array).has(int(r["next_job"])), "the next job is the unmarked water beside the inlet")
	assert_lt(float(r["next_job_t"]) - float(r["inlet_clean"]), 2.0, "no wait between the order and the release")
	assert_gt(float(r["all_clean"]), 0.0, "and that water comes clean too")
	assert_false(bool(u.get("called", false)), "the boat is no longer called by a finished order")


func test_only_land_painted_is_no_order_at_all() -> void:
	var s := _setup_inlet(true, false)
	var u := crew.spawn("skimmer", 0, home, home)
	var r := _play(s["water"], s["beside"], u)
	print("[f111] land-only paint: ", r)
	assert_lt(float(r["paint_gone"]), 1.26, "a stroke on dry ground alone clears at the first zone check")
	assert_gt(float(r["all_clean"]), 0.0, "the boat works the water anyway")


func test_painted_water_is_served_before_unmarked_water() -> void:
	var s := _setup_inlet(false)
	var u := crew.spawn("skimmer", 0, home, home)
	var r := _play(s["water"], s["beside"], u)
	var jobs: Array = r["jobs"]
	var first_other := jobs.size()
	for i: int in jobs.size():
		if not (s["water"] as PackedInt32Array).has(int(jobs[i])):
			first_other = i
			break
	for i: int in range(first_other, jobs.size()):
		assert_false((s["water"] as PackedInt32Array).has(int(jobs[i])), "no painted tile is left for after the release")
	assert_gte(first_other, 1, "painted water first")


## How many dry cells a boat's route crosses between two cells of the same water. The game's
## route against the water-first one, on every river in reach of home.
func test_route_between_two_wet_cells_stays_wet() -> void:
	var g := globe.grid
	var rng := RandomNumberGenerator.new()
	rng.seed = 111
	var pairs := 0
	var game_dry_routes := 0
	var game_dry_cells := 0
	var worst := 0
	var wet_dry_routes := 0
	var game_m := 0.0
	var wet_m := 0.0
	var t_game := 0
	var t_wet := 0
	var main: PackedInt32Array = _body(river[0])
	for i: int in 300:
		var a := main[rng.randi_range(0, main.size() - 1)]
		var b := main[rng.randi_range(0, main.size() - 1)]
		if a == b:
			continue
		pairs += 1
		var t0 := Time.get_ticks_usec()
		var pg := crew.route(a, b, "skim")
		t_game += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		var pw := SkimRoute.wet_path(g, globe.cells, crew.blocked, a, b)
		t_wet += Time.get_ticks_usec() - t0
		assert_false(pw.is_empty(), "water-first route %d -> %d" % [a, b])
		var dg := SkimRoute.dry_cells(globe.cells, pg)
		game_dry_routes += 1 if dg > 0 else 0
		game_dry_cells += dg
		worst = maxi(worst, dg)
		wet_dry_routes += 1 if SkimRoute.dry_cells(globe.cells, pw) > 0 else 0
		game_m += SkimRoute.length_m(g, pg)
		wet_m += SkimRoute.length_m(g, pw)
	print("[f111] same-water routes: %d pairs; game: %d cross dry ground (%d dry cells, worst %d); water-first: %d; length game %.0f m, water-first %.0f m (+%.1f%%); time game %.2f ms, water-first %.2f ms per route" % [
		pairs, game_dry_routes, game_dry_cells, worst, wet_dry_routes, game_m, wet_m, (wet_m / game_m - 1.0) * 100.0, t_game / 1000.0 / pairs, t_wet / 1000.0 / pairs])
	assert_eq(wet_dry_routes, 0, "connected water is crossed on water")
	gut.p("game routes over dry ground: %d of %d" % [game_dry_routes, pairs])


func _body(start: int) -> PackedInt32Array:
	var body := PackedInt32Array([start])
	var seen := {start: true}
	var i := 0
	while i < body.size():
		for n: int in globe.grid.neighbors(body[i]):
			if not seen.has(n) and globe.cells.state[n] == 5 and river.has(n):
				seen[n] = true
				body.append(n)
		i += 1
	return body


## The whole river dirty, one boat, the real tick: seconds spent on dry ground between jobs.
func _sweep(label: String) -> Dictionary:
	var main := _body(river[0])
	for c: int in main:
		globe.cells.set_junk(c, 1.0)
	var u := crew.spawn("skimmer", 0, home, home)
	var r := _play(main, PackedInt32Array(), u, 6000.0)
	print("[f111] sweep %s: clean at %.0f s, go ticks %d, dry ticks %d (%.1f s), dry cells %d, bales %d" % [
		label, float(r["all_clean"]), int(r["go_ticks"]), int(r["dry_ticks"]), int(r["dry_ticks"]) * 0.25, (r["dry_cells"] as Dictionary).size(), int(u["log"]["bales"])])
	return r


func test_full_river_sweep_game_against_water_first() -> void:
	var a := _sweep("game")
	globe.cells.junk.fill(0.0)
	_swap_crew()
	var b := _sweep("water-first")
	assert_gt(float(a["all_clean"]), 0.0)
	assert_gt(float(b["all_clean"]), 0.0)
	assert_eq(int(b["dry_ticks"]), 0, "with the water-first route the boat never leaves the water between jobs")
	assert_lt(float(b["all_clean"]), float(a["all_clean"]) * 1.10, "and the sweep takes no more than a tenth longer")
