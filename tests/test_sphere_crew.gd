extends GutTest
## [orbC] Phase C: robots on the round planet (robots/sphere/), far crews, per-hub work maths
## (core/sphere_work.gd, core/crew_rate.gd) and Command-view picking.

var _g5: SphereGrid
var _t5: SphereTerrain


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func _world(junk: bool = true) -> Dictionary:
	var cells := SphereCells.new(_g5.cell_count())
	if not junk:
		cells.junk.fill(0.0)
		cells.state.fill(1)
		cells.refresh_all()
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g5.centers[100])
	crew.focus = lumi
	return {"cells": cells, "surface": surface, "crew": crew, "lumi": lumi}


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1) -> void:
	var n: int = int(seconds / dt)
	for i: int in n:
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)


# --- Movement profiles ----------------------------------------------------------------------

func test_every_type_moves_like_its_profile() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	for t: String in ["scoopie", "haulbug", "skimmer", "multibot"]:  # [v13goals] no Seedling or Drip
		var u: Dictionary = crew.spawn(t, 0, _g5.cells_around(100, 1)[1])
		var b: SphereBot = u["bot"]
		assert_not_null(b, "%s spawns near Lumi as a real SphereBot" % t)
		assert_almost_eq(b.speed, Economy.robot_stat(t, "speed", 0), 0.001, "%s keeps the flat game's speed" % t)
		assert_eq(b.turn_rate, float(SphereRobotKinds.profile(t)["turn"]))
	var hb: float = float(SphereRobotKinds.profile("haulbug")["turn"])
	assert_lt(hb, float(SphereRobotKinds.profile("scoopie")["turn"]), "the wheeled hauler turns wider")


func test_bot_reaches_a_cell_on_the_graph() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	var to: int = _g5.cells_around(100, 3)[30]
	var p: PackedInt32Array = crew.route(100, to)
	assert_gt(p.size(), 2)
	assert_eq(p[0], 100)
	assert_eq(p[p.size() - 1], to)
	crew._go(u, p)
	u["mode"] = "go"
	_run(crew, 40.0)
	assert_lt(crew.unit_dir(u).angle_to(_g5.centers[to]) * _g5.radius_m, SphereCrew.ARRIVE_M, "arrived at the cell")


func test_astar_grid_avoids_water() -> void:
	var w: Dictionary = _world()
	var cells: SphereCells = w["cells"]
	var crew: SphereCrew = w["crew"]
	var ring: PackedInt32Array = _g5.cells_around(200, 1)
	for i: int in range(1, ring.size()):
		cells.set_state(ring[i], 5)  # a lake round cell 200 (except the goal)
	var to: int = ring[1]
	cells.set_state(to, 0)
	var p: PackedInt32Array = crew.route(_g5.cells_around(200, 3)[25], to)
	assert_gt(p.size(), 0)
	for i: int in range(0, p.size() - 1):
		assert_ne(cells.state[p[i]], 5, "no wading through the lake")


# --- Jobs by cell id ----------------------------------------------------------------------

func test_scoopies_clean_cells_and_haulbug_cashes() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var c0: float = GameState.get_currency("cubes").to_float()
	for i: int in 3:
		crew.spawn("scoopie", 0, _g5.cells_around(100, 1)[i + 1])
	crew.spawn("haulbug", 0, 100)
	var dirty0: int = 0
	for c: int in _g5.cells_around(100, crew.rings):
		dirty0 += 1 if cells.is_dirty(c) else 0
	_run(crew, 600.0, 0.2)
	assert_gt(crew.cells_cleaned(), 3, "three Scoopies clean a few hexes in 10 min")
	assert_gt(crew.cashed, 0.0, "the Haul Bug brought bales to the depot")
	assert_gt(GameState.get_currency("cubes").to_float(), c0)
	assert_eq(crew.stuck_count(), 0, "no stuck robots")
	for u: Dictionary in crew.robots():
		assert_true(u["bot"] != null, "all near Lumi stay real")


func test_claims_are_exclusive_and_respect_zones() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var a: int = crew.claim_dirty(100, 100, -1, "clean", "a")
	var b: int = crew.claim_dirty(100, 100, -1, "clean", "b")
	assert_ne(a, b)
	crew.release(a)
	var zc: int = _g5.cells_around(100, 2)[15]
	crew.set_zone_cell("clean", zc, true)
	assert_eq(crew.claim_dirty(100, 100, -1, "clean", "c"), zc, "a painted zone is worked first")
	# [v6crew] Cleaners go on around the hub once the zone is taken; planters keep to theirs.
	assert_gt(crew.claim_dirty(100, 100, -1, "clean", "d"), -1, "then the rest of the region: no idle robot while work is in reach")
	crew.cells.set_junk(zc + 1, 0.0)
	crew.cells.set_state(zc + 1, 1)
	crew.cells.set_junk(zc + 2, 0.0)
	crew.cells.set_state(zc + 2, 1)
	crew.set_zone_cell("plant", zc + 1, true)
	assert_eq(crew.claim_dirty(100, 100, -1, "plant", "e"), zc + 1, "a planter plants its zone")
	assert_eq(crew.claim_dirty(100, 100, -1, "plant", "f"), -1, "and only its zone")


func test_order_sends_a_robot_to_a_cell() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var u: Dictionary = crew.spawn("scoopie", 0, 100)
	var target: int = _g5.cells_around(100, 2)[12]
	crew.order(u, target)
	assert_eq(int(u["job"]), target)
	_run(crew, 25.0)
	assert_eq(str(u["mode"]), "work")


# --- Far crews ------------------------------------------------------------------------------

func test_demote_far_and_promote_near_with_hysteresis() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var lumi: Node3D = w["lumi"]
	var surface: SphereSurface = w["surface"]
	var u: Dictionary = crew.spawn("scoopie", 0, 100)
	assert_true(crew.is_near(u))
	var d0: Vector3 = _g5.centers[100]
	var side: Vector3 = SphereMath.any_perpendicular(d0)
	lumi.global_position = surface.ground(SphereMath.advance(d0, side, 290.0 / _g5.radius_m)[0])
	crew.tick(0.3)
	assert_true(crew.is_near(u), "290 m: still inside the demote radius")
	lumi.global_position = surface.ground(SphereMath.advance(d0, side, 340.0 / _g5.radius_m)[0])
	crew.tick(0.3)
	assert_false(crew.is_near(u), "340 m: demoted to a record")
	assert_eq(crew.near_count(), 0)
	lumi.global_position = surface.ground(SphereMath.advance(d0, side, 290.0 / _g5.radius_m)[0])
	crew.tick(0.3)
	assert_false(crew.is_near(u), "290 m on the way back: hysteresis keeps it a record")
	lumi.global_position = surface.ground(d0)
	crew.tick(0.3)
	assert_true(crew.is_near(u), "promoted back")
	assert_lt(crew.unit_dir(u).angle_to(d0) * _g5.radius_m, 20.0, "streams back in where it was")


func test_far_crew_works_at_the_online_rate() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	crew.focus = null  # everything far
	var u: Dictionary = crew.spawn("scoopie", 0, 100)
	assert_false(crew.is_near(u))
	var secs: float = 1800.0
	crew.run_far(secs, 1.0)
	var expect: float = CrewRate.unit_rate("scoopie", 0) * secs
	var got: float = float(u["log"]["junk"])
	assert_gt(got, expect * 0.85, "far work = CrewRate.unit_rate minus a little travel")
	assert_lt(got, expect * 1.001)


func test_far_cleaning_changes_the_far_shell() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var shell := SphereShell.new(_g5, cells, _t5, 3)
	var far_hub: int = 3000
	crew.focus = w["lumi"]
	assert_gt(_g5.distance_m(100, far_hub), 600.0)
	var big: int = shell.owner_of(far_hub)
	var before: float = shell._img_a.get_pixel(big % SphereShell.TEX_W, big / SphereShell.TEX_W).r
	for i: int in 3:
		crew.spawn("scoopie", 0, far_hub, far_hub)
	assert_eq(crew.near_count(), 0)
	crew.run_far(900.0, 1.0)
	shell.update(1.0)
	var after: float = shell._img_a.get_pixel(big % SphereShell.TEX_W, big / SphereShell.TEX_W).r
	assert_lt(after, before - 0.05, "the big hex over the far crew lost junk (%.2f -> %.2f)" % [before, after])


func test_save_round_trip_by_direction() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	crew.spawn("scoopie", 0, 100)
	var u2: Dictionary = crew.spawn("haulbug", 0, 3000)
	u2["carry"] = [4.0]
	_run(crew, 5.0)
	var d: Dictionary = crew.to_dict()
	var dirs: Array[Vector3] = []
	for u: Dictionary in crew.robots():
		dirs.append(crew.unit_dir(u))
	var back: Dictionary = JSON.parse_string(JSON.stringify(d))
	crew.from_dict(back)
	assert_eq(crew.robots().size(), 2)
	for i: int in 2:
		assert_lt(crew.unit_dir(crew.robots()[i]).angle_to(dirs[i]) * _g5.radius_m, 0.01)
	assert_eq((crew.robots()[1]["carry"] as Array).size(), 1)


# --- Fleet work by numbers (CrewRate, SphereWork.catch_up: play time on another planet) ----

func test_fleet_work_is_the_per_robot_rate() -> void:
	var r: Dictionary = CrewRate.fleet_work([{"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}], 3600.0)
	var units: float = Economy.robot_stat("scoopie", "scoop_rate", 0) * 0.35 * 0.9 * 3600.0
	assert_almost_eq(float(r["units"]), units, 0.001)
	assert_almost_eq(float(r["cubes"]), units * CrewRate.AVG_VALUE_PER_UNIT * Economy.robot_stat("scoopie", "efficiency", 0), 0.001)
	assert_almost_eq(float(CrewRate.fleet_work([{"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}], 3600.0, INF, 0.25)["units"]), units * 0.25, 0.001, "pace scales it")
	assert_eq(float(CrewRate.fleet_work([{"type": "scoopie", "tier": 0}], -500.0)["units"]), 0.0, "time never runs backwards")
	var lone: Dictionary = CrewRate.fleet_work([{"type": "scoopie", "tier": 0}], 3600.0)
	assert_eq(float(lone["cubes"]), 0.0)
	assert_gt(float(lone["waiting_value"]), 0.0, "with no hauler the bales wait at the base")


func test_two_hours_of_catch_up_match_the_fleet_rate_within_10_percent() -> void:
	var g7: SphereGrid = SphereGrid.for_hex_size(7, 10.0)
	var cells := SphereCells.new(g7.cell_count())
	var fleet: Array = [{"type": "scoopie", "tier": 0}, {"type": "scoopie", "tier": 0}, {"type": "scoopie", "tier": 0},
		{"type": "haulbug", "tier": 0}, {"type": "haulbug", "tier": 0}]
	var flat: Dictionary = CrewRate.fleet_work(fleet, 7200.0, 1e9, 0.5)
	var orbit: Dictionary = SphereWork.catch_up(g7, cells, null, [{"cell": 500, "robots": fleet}], 7200.0, "verdance", 0.5)
	var fc: float = float(flat["cubes"])
	assert_gt(fc, 0.0)
	assert_lt(absf(float(orbit["cubes"]) - fc) / fc, 0.10, "orbit %.0f vs flat %.0f cubes" % [float(orbit["cubes"]), fc])
	var cleaned: int = 0
	for c: int in SphereWork.region(g7, cells, 500):
		cleaned += 0 if cells.is_dirty(c) else 1
	assert_almost_eq(float(cleaned), float(flat["units"]) / SphereWork.UNITS_PER_CELL, 1.5, "the units became cleaned cells")
	# Nearest the hub first: the hub cell itself is clean.
	assert_false(cells.is_dirty(500))


func test_catch_up_capped_by_region_junk() -> void:
	var cells := SphereCells.new(_g5.cell_count())
	var fleet: Array = [{"type": "scoopie", "tier": 3}, {"type": "haulbug", "tier": 0}]
	var reg: PackedInt32Array = SphereWork.region(_g5, cells, 100, 2)
	var r: Dictionary = SphereWork.catch_up(_g5, cells, null, [{"cell": 100, "robots": fleet, "rings": 2}], 8.0 * 3600.0)
	assert_almost_eq(float(r["units"]), reg.size() * SphereWork.UNITS_PER_CELL, 0.01)
	var again: Dictionary = SphereWork.catch_up(_g5, cells, null, [{"cell": 100, "robots": fleet, "rings": 2}], 8.0 * 3600.0)
	assert_eq(float(again["cubes"]), 0.0, "a clean region pays nothing")


func test_region_scales_with_planet_size() -> void:
	assert_eq(SphereWork.region_rings(163842, 10), 16, "Verdance")
	# Every planet's hub region keeps the same share of its hub's ground (planets.json globe).
	var ref: float = (1.0 + 3.0 * 16.0 * 17.0) / (163842.0 / 10.0)
	for id: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var sp: Dictionary = GlobeSpec.of(id)
		var n: int = GlobeSpec.cells_for(int(sp["frequency"]))
		var hubs: int = SphereWork.hub_count(id)
		assert_eq(hubs, int(sp["hub_count"]))
		var r: int = SphereWork.region_rings(n, hubs)
		var share: float = (1.0 + 3.0 * r * (r + 1)) / (float(n) / hubs)
		assert_almost_eq(share / ref, 1.0, 0.15, "%s: %d rings" % [id, r])


# --- Command view -----------------------------------------------------------------------

func test_command_pick_returns_the_cell_under_the_cursor() -> void:
	var w: Dictionary = _world()
	var surface: SphereSurface = w["surface"]
	var cell: int = 2500
	var d: Vector3 = _g5.centers[cell]
	var o: Vector3 = surface.ground(d) + d * 120.0
	assert_eq(_g5.cell_at(SphereCommand.ray_dir(o, -d, surface)), cell, "straight down")
	var off: Vector3 = SphereMath.any_perpendicular(d)
	var slant: Vector3 = (surface.ground(d) - (o + off * 60.0)).normalized()
	assert_eq(_g5.cell_at(SphereCommand.ray_dir(o + off * 60.0, slant, surface)), cell, "slanted ray hits the same hex")
	assert_eq(SphereCommand.ray_dir(o, d, surface), Vector3.ZERO, "looking at the sky picks nothing")


func test_distant_scoopie_counts_final_piece_but_excludes_lumi_and_swept_crumbs() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var field := SphereField.new(_g5, _t5, crew.cells, 7)
	crew.field = field
	var c: int = _g5.cells_around(100, 1)[3]
	field.materialize(c)
	var pieces := field.pieces_in(c)
	field.hex_total[c] = 1.0
	field.hex_left[c] = 1.0
	field.clean_threshold = 0.95
	for i: int in pieces.size():
		field.piece_vol[pieces[i]] = 0.03 / (pieces.size() - 3)
	field.piece_vol[pieces[0]] = 0.03
	field.piece_vol[pieces[1]] = 0.10
	field.piece_vol[pieces[2]] = 0.84
	crew.max_near = 0
	var u: Dictionary = crew.spawn("scoopie", 0, c)
	u["job"] = c
	u["mode"] = "work"
	var units: float = crew.units_per(c)
	crew._work(u, 1.0)
	assert_eq(field.piece_alive[pieces[0]], 0)
	field.remove_piece(pieces[1])  # Lumi takes a piece during the job.
	for tick: int in 2000:
		if field.hex_clean[c] == 1:
			break
		crew._work(u, 0.1)
	assert_eq(field.hex_clean[c], 1)
	assert_almost_eq(float(u["log"]["junk"]), 0.87 * units, 0.001)
	crew._work(u, 0.1)
	assert_almost_eq(float(u["log"]["junk"]), 0.87 * units, 0.001)


func test_materialized_cell_takes_a_full_cell_of_work() -> void:
	# Pieces are removed whole; the crew's work target keeps the account, so a cell's worth of
	# junk goes into the hopper before the cell is clean (big pieces must not lose junk).
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var field := SphereField.new(_g5, _t5, cells, 7)
	crew.field = field
	var c: int = _g5.cells_around(100, 1)[3]
	field.materialize(c)
	assert_eq(field.pieces_in(c).size(), SphereField.DRAW_PIECES)
	var u: Dictionary = crew.spawn("scoopie", 0, c)
	crew.order(u, c)
	var at_clean: Array = [-1.0]
	crew.cell_cleaned.connect(func(cc: int) -> void:
		if cc == c:
			at_clean[0] = float(u["log"]["junk"]))
	_run(crew, 200.0, 0.1)
	assert_false(cells.is_dirty(c), "cleaned")
	var got: float = at_clean[0]
	assert_gt(got, SphereWork.UNITS_PER_CELL * 0.93, "about a full cell baled (%.1f)" % got)
	assert_lt(got, SphereWork.UNITS_PER_CELL * 1.01)
	var alive: int = 0
	for pid: int in field.pieces_in(c):
		alive += field.piece_alive[pid]
	assert_lte(alive, 1, "the pieces are gone too")


# --- [orbC] polish: buildings, piece-by-piece work, 3D bales ---------------------------------

func _box_site(w: Dictionary, at_cell: int) -> Node3D:
	var surface: SphereSurface = w["surface"]
	var d: Vector3 = _g5.centers[at_cell]
	var root := Node3D.new()
	root.set("size_m", 90.0)
	add_child_autofree(root)
	root.global_transform = Transform3D(SphereMath.basis_from_up_fwd(d, SphereMath.any_perpendicular(d)), surface.ground(d))
	var sb := StaticBody3D.new()
	root.add_child(sb)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(8.0, 4.0, 4.0)
	cs.shape = bx
	cs.position = Vector3(0, 2.0, 0)
	sb.add_child(cs)
	return root


func test_site_colliders_become_obstacles_and_blocked_cells() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var c: int = _g5.cells_around(100, 2)[10]
	var site: Node3D = _box_site(w, c)
	var circ: Array = SphereObstacles.circles(site, crew.surface)
	assert_gt(circ.size(), 2, "an 8 x 4 m box is tiled")
	for ob: Array in circ:
		assert_lt((ob[0] as Vector3).angle_to(_g5.centers[c]) * _g5.radius_m, 4.5, "on the box")
		assert_lt(float(ob[1]), 2.5, "a tight fit")
	crew.set_obstacles("s", circ)
	assert_true(crew.blocked.has(c), "routes avoid the cell under the building")
	var p: PackedInt32Array = crew.route(_g5.cells_around(100, 4)[50], _g5.cells_around(c, 2)[12])
	assert_false(p.slice(1, p.size() - 1).has(c), "no route through it")
	crew.tick(3.0)  # the swarm gets the circles
	var stand: Vector3 = crew._approach(crew.surface.ground(_g5.centers[c]), crew.surface.ground(_g5.centers[100]))
	assert_false(crew._inside_building(crew.surface.up_at(stand)), "scoops a piece under a wall from outside")


## The real far-yard sign and pole layers between two permanent street props.
func _sign_site(crew: SphereCrew, level: int) -> SitePrefab:
	var p: SitePrefab = add_child_autofree(SitePrefab.new())
	p.planet_id = "verdance"
	p.global_transform = Transform3D(SphereGrid.frame(_g5.centers[100]), crew.focus.global_position)
	p.content = Node3D.new()
	p.content.name = "Content"
	p.add_child(p.content)
	PropColliders.add_cyl(PropColliders.body(p.content, "West"), Vector3(-18, 0, 0), 0.4, 2.0)
	var town := VerdanceSite.new()
	p.content.add_child(town)
	var d := StreetDressing.new()
	town.dressing = d
	town.add_child(d)
	d.layout = CityLayout.new(4471, CityLayout.PITCH)
	d.district = "Fairground"
	d.start_base = false
	d._cur = d
	if level == 1:
		await d._begin("Ruin")
		d._build_name_sign(true)
	await d._begin("Salvage")
	d._build_name_sign(false)
	await d._begin("Yard")
	d._build_poles()
	d.set_level(level, false)
	d._built = true
	PropColliders.add_cyl(PropColliders.body(p.content, "East"), Vector3(18, 0, 0), 0.4, 2.0)
	return p


func test_crew_clears_the_fallen_sign_during_a_live_yard_wake() -> void:
	var crew: SphereCrew = _world(false).crew
	var crews: OrbitCrews = autofree(OrbitCrews.new())
	crews.crew = crew
	var fresh := await _sign_site(crew, 2)
	var p := await _sign_site(crew, 1)
	var d := (p.content.get_child(1) as VerdanceSite).dressing
	var board := crew.surface.up_at(p.to_global(Vector3(d._sign_x, 0, d._sign_z)))
	var pole := crew.surface.up_at(p.to_global(d._pole_tops()[2] * Vector3(1, 0, 1)))
	crews._on_site_rebuilt(1, p)
	crew._refresh_swarm_obstacles(0.0)
	assert_true(crew._inside_building(board), "the broken board hangs down across the opening")
	assert_false(crew._inside_building(pole), "the hidden yard does not block a route")
	var asleep := crew._walls_at(100)
	d.set_level(2, true)
	crew._refresh_swarm_obstacles(0.0)
	assert_false(crew._inside_building(board), "clear before the old board finishes fading")
	assert_true(crew._inside_building(pole), "the new pole is solid even as the art rises")
	assert_not_same(crew._walls_at(100), asleep)
	assert_eq(crew._walls_at(100).obstacles, SphereObstacles.circles(fresh, crew.surface))
	var awake := crew._walls_at(100)
	d.set_level(2, true)
	assert_same(crew._walls_at(100), awake, "no repeated invalidation at the same level")


func test_far_yard_purchases_block_the_crew_while_both_machines_are_rising() -> void:
	var saved := [GameState.orbit, GameState.flags, GameState.stats, GameState.currencies]
	GameState.orbit = {"schema": 1}
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.from_float(1000.0), "parts": BigNum.from_float(200.0)}
	var crew: SphereCrew = _world(false).crew
	var yard := FarYard.new()
	add_child_autofree(yard)
	yard.set_process(false)
	yard.so = autofree(SliceOrbit.new())
	yard.so.crews = autofree(OrbitCrews.new())
	yard.so.crews.crew = crew
	yard.sm = autofree(SiteManager.new())
	var up := _g5.centers[crew.hub_cell]
	yard.global_transform = Transform3D(SphereGrid.frame(up), crew.surface.ground(up))
	yard._roots[1] = yard
	var spots: Array[Vector3] = []
	for id: String in ["bench", "locker"]:
		var holder := Node3D.new()
		yard.add_child(holder)
		var sp: Array = FarYard.SPOTS[id]
		holder.transform = Transform3D(Basis(Vector3.UP, sp[1]), sp[0])
		yard._stand(1, id, holder)
		spots.append(crew.surface.up_at(holder.global_position))
	yard._block(1)
	crew._refresh_swarm_obstacles(0.0)
	assert_false(crew._inside_building(spots[0]), "unbuilt marks leave the yard open")
	assert_true(yard.build(1, "bench"))
	crew._refresh_swarm_obstacles(0.0)
	assert_true(crew._inside_building(spots[0]))
	assert_false(crew._inside_building(spots[1]))
	assert_false(crew._inside_building(spots[1], 0.35, crew._walls_at(crew.hub_cell)))
	# A second purchase in the same frame must keep the first obstacle.
	assert_true(yard.build(1, "locker", true))
	crew._refresh_swarm_obstacles(0.0)
	for d in spots:
		assert_true(crew._inside_building(d), "nearby robots steer around each machine")
		assert_true(crew._inside_building(d, 0.35, crew._walls_at(crew.hub_cell)), "offscreen deliveries do too")
	GameState.orbit = saved[0]
	GameState.flags = saved[1]
	GameState.stats = saved[2]
	GameState.currencies = saved[3]


func test_near_robot_drives_to_each_piece() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var field := SphereField.new(_g5, _t5, cells, 7)
	crew.field = field
	var c: int = _g5.cells_around(100, 1)[2]
	field.materialize(c)
	var u: Dictionary = crew.spawn("scoopie", 0, c)
	crew.order(u, c)
	var took_near: int = 0
	var took: int = 0
	var alive: Dictionary = {}
	for pid: int in field.pieces_in(c):
		alive[pid] = true
	for i: int in 600:
		(u["bot"] as SphereBot).step(0.1)
		crew.tick(0.1)
		for pid: int in alive.keys():
			if field.piece_alive[pid] == 0:
				alive.erase(pid)
				took += 1
				if (u["bot"] as SphereBot).global_position.distance_to(field.piece_pos[pid]) < 2.0:
					took_near += 1
	assert_gt(took, 10)
	assert_gt(float(took_near) / took, 0.8, "pieces go where the robot is (%d of %d)" % [took_near, took])


func test_command_overlay_clusters_hundreds() -> void:
	var pts: Array = []
	for i: int in 300:
		pts.append({"pos": Vector2(400 + (i % 20) * 3.0, 300 + (i / 20) * 3.0), "role": "clean" if i % 4 else "haul", "state": 0})
	pts.append({"pos": Vector2(900, 100), "role": "plant", "state": 2})
	var cl: Array = CommandOverlay.cluster(pts, CommandOverlay.CLUSTER_PX)
	assert_lt(cl.size(), 12, "300 crowded robots read as a few clusters (%d)" % cl.size())
	var total: int = 0
	var lone: Dictionary = {}
	for c: Dictionary in cl:
		total += int(c["n"])
		if int(c["n"]) == 1:
			lone = c
	assert_eq(total, 301, "every robot is in one mark")
	assert_eq(int(lone.get("worst", -1)), 2, "a lone stuck robot keeps its warning")


func test_command_pan_moves_away_from_lumi_and_back() -> void:
	var w: Dictionary = _world()
	var cam := SphereCam.new()
	cam.surface = w["surface"]
	cam.target = w["lumi"]
	add_child_autofree(cam)
	cam.reset_frame(SphereMath.any_perpendicular(_g5.centers[100]))
	cam.view = "command"
	cam.command_height = 100.0
	for i: int in 30:
		cam.pan_command(Vector2(0, -1), 0.1)
	var moved: float = cam.command_focus.angle_to(_g5.centers[100]) * _g5.radius_m
	assert_almost_eq(moved, 100.0 * 1.2 * 3.0, 5.0, "panned forward at 1.2 x height per second")
	cam.update_camera(0.0)
	var below: Vector3 = (w["surface"] as SphereSurface).up_at(cam.camera.global_position)
	assert_lt(below.angle_to(cam.command_focus) * _g5.radius_m, 60.0, "the camera is over the panned spot")
	cam.view = "follow"
	cam.update_camera(0.0)
	assert_eq(cam.command_focus, Vector3.ZERO, "leaving Command recentres on Lumi")


func test_skimmers_clean_lakes_and_bale_on_the_shore() -> void:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var lake: PackedInt32Array = _g5.cells_around(_g5.cells_around(100, 2)[14], 1)
	for c: int in lake:
		cells.set_state(c, 5)
		cells.set_junk(c, 1.0)
	var u: Dictionary = crew.spawn("skimmer", 0, 100)
	_run(crew, 400.0, 0.2)
	var cleaned: int = 0
	for c: int in lake:
		cleaned += 1 if not crew.water_dirty(c) else 0
	assert_gt(cleaned, 1, "the skimmer cleared lake hexes")
	assert_gt(float(u["log"]["junk"]), SphereWork.UNITS_PER_WATER_CELL, "it netted floaters")
	for b: Dictionary in crew.bales:
		assert_ne(cells.state[_g5.cell_at(b["dir"])], 5, "bales sit on the shore, not in the lake")
	assert_eq(crew.stuck_count(), 0)


func test_catch_up_skimmers_work_the_lakes() -> void:
	var cells := SphereCells.new(_g5.cell_count())
	var lake: PackedInt32Array = _g5.cells_around(_g5.cells_around(100, 2)[14], 1)
	for c: int in lake:
		cells.set_state(c, 5)
		cells.set_junk(c, 1.0)
	var land0: float = SphereWork.units_left(cells, SphereWork.region(_g5, cells, 100, 4))
	var fleet: Array = [{"type": "skimmer", "tier": 0}, {"type": "haulbug", "tier": 0}]
	var r: Dictionary = SphereWork.catch_up(_g5, cells, null, [{"cell": 100, "robots": fleet, "rings": 4}], 3600.0)
	assert_gt(float(r["cubes"]), 0.0)
	assert_almost_eq(SphereWork.units_left(cells, SphereWork.region(_g5, cells, 100, 4)), land0, 0.01, "land untouched")
	assert_lt(SphereWork.units_left(cells, SphereWork.region_water(_g5, cells, 100, 4)), lake.size() * SphereWork.UNITS_PER_WATER_CELL, "lakes cleaner")


func test_robot_cleaned_count_matches_a_reload() -> void:
	# [orbC] The live ledger count must equal what a reload recounts from SphereCells (orbD soak:
	# 90 live vs 92 after reload). Near piece work and far numbers work, many cells.
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var field := SphereField.new(_g5, _t5, cells, 7)
	crew.field = field
	var cleaned_signals: Array = [0]
	crew.cell_cleaned.connect(func(_c: int) -> void: cleaned_signals[0] = int(cleaned_signals[0]) + 1)
	var start: int = field.cleaned_count
	for c: int in _g5.cells_around(100, 2):
		field.materialize(c)  # Lumi's near ring: real pieces
	for c: int in _g5.cells_around(3000, 3):
		field.materialize(c)  # a far crew's own ring: real pieces, worked as numbers (the soak's case)
	for i: int in 3:
		crew.spawn("scoopie", 0, _g5.cells_around(100, 1)[i + 1])
	for i: int in 3:
		crew.spawn("scoopie", 0, _g5.cells_around(3000, 1)[i + 1], 3000)  # far: numbers only
	_run(crew, 900.0, 0.2)
	var reloaded := SphereField.new(_g5, _t5, cells, 7)
	assert_gt(field.cleaned_count - start, 4, "the crews cleaned hexes")
	assert_eq(field.cleaned_count, reloaded.cleaned_count, "live count = count after a reload")
	assert_eq(int(cleaned_signals[0]), field.cleaned_count - start, "every clean went through cell_cleaned (the player's on_hex_clean flow)")


## [v10pace] Robot bales reach the bin: three Scoopies and one Haul Bug, near Lumi and far from
## him (Lumi at another base). Measured with a Haul Bug carrying 2: 263 pressed vs 59 cashed by
## bot minute 55 in play.
func _pressed_vs_cashed(far: bool, secs: float) -> Array:
	var w: Dictionary = _world()
	var crew: SphereCrew = w["crew"]
	if far:
		crew.focus = null
	for i: int in 3:
		crew.spawn("scoopie", 0, _g5.cells_around(100, 1)[i + 1])
	crew.spawn("haulbug", 0, 100)
	if far:
		crew.run_far(secs, 1.0)
	else:
		_run(crew, secs, 0.2)
	var pressed: float = 0.0
	var hauled: float = 0.0
	for u: Dictionary in crew.robots():
		pressed += float(u["log"]["bales"])
		hauled += float(u["log"]["hauled"])
	gut.p("[v10pace] %s %.0f s: pressed %.0f, sold %.0f, waiting %d" % ["far" if far else "near", secs, pressed, hauled, crew.bales.size()])
	return [pressed, hauled]


func test_robot_bales_are_sold_near_and_far() -> void:
	for far: bool in [false, true]:
		var r: Array = _pressed_vs_cashed(far, 1200.0)
		assert_gt(float(r[0]), 5.0, "the Scoopies press bales (%s)" % ("far" if far else "near"))
		assert_gt(float(r[1]), float(r[0]) * 0.7, "the Haul Bug sells most of them (%s): %s" % ["far" if far else "near", str(r)])


## [v14qa] From about 68 bot minutes the home Haul Bugs stood "no path" for good: bales pressed over
## a lake lay on lake cells, and a Haul Bug that drove up to one stood on a lake cell itself. A haul
## route now ends and starts at the nearest shore, and the bale is fetched and sold.
func test_haulbug_fetches_a_bale_lying_on_a_lake_cell() -> void:
	var w: Dictionary = _world(false)
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var lake: int = _g5.cells_around(100, 3)[_g5.cells_around(100, 3).size() - 1]
	for c: int in _g5.cells_around(lake, 1):
		cells.state[c] = 5
	assert_eq(cells.state[lake], 5)
	assert_false(crew.route(100, lake, "haul").is_empty(), "a route to a bale on the lake (to its shore)")
	assert_false(crew.route(lake, 100, "haul").is_empty(), "a route from a Haul Bug standing on the lake")
	assert_true(crew.route(100, lake, "skim").size() > 0, "skimmers still route on the water")
	crew.focus = null
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "cell": lake, "dir": _g5.centers[lake], "value": 50.0, "units": 12.0, "claimed": "", "info": SphereBales.bale_info(12.0), "raw": 50.0})
	crew.spawn("haulbug", 0, 100)
	var c0: float = crew.cashed
	crew.run_far(600.0, 1.0)
	assert_eq(crew.bales.size(), 0, "the bale on the lake was fetched")
	assert_gt(crew.cashed, c0, "and sold")


func test_scoopie_settles_whole_piece_overhang_once_without_crediting_player_pickups() -> void:
	var w := _world()
	var crew: SphereCrew = w.crew
	var c := _g5.cells_around(100, 1)[3]
	var u := crew.spawn("scoopie", 0, c)
	# Crew had credited 20%, removed 25%. Lumi picked up another 10%.
	crew._left[c] = [0.80, 0.75]
	crew.cells.set_junk(c, 0.65)
	crew._settle_pieces(u, c)
	var expected := crew.units_per(c) * 0.05
	assert_almost_eq(float(u.hopper), expected, 0.0001)
	assert_almost_eq(float(u.log.junk), expected, 0.0001)
	assert_false(crew._left.has(c))
	crew._settle_pieces(u, c)
	assert_almost_eq(float(u.hopper), expected, 0.0001)
	# O046: paid 40%, removed only 35%: the 5% still lying is already in the
	# hopper, and the near sweep pays it again when it takes the piece.
	crew._left[c] = [0.60, 0.65]
	crew._settle_pieces(u, c)
	assert_almost_eq(float(u.hopper), 0.0, 0.0001, "the prepaid 5% goes back")


func test_a_paused_film_cannot_collect_a_delivery() -> void:
	var keep := [GameState.currencies, GameState.stats, GameState._income_log, GameState._crew_sales]
	GameState.currencies = {}
	GameState.stats = GameState.stats.duplicate(true)
	GameState._income_log = []
	GameState._crew_sales = []
	var crew: SphereCrew = _world()["crew"]
	var driver: Dictionary = crew.spawn("haulbug", 0, 100)
	assert_not_null(driver["bot"], "a near Haul Bug, at the scale")
	crew._stop(driver)
	driver["mode"] = "to_depot"
	driver["carry"].append(17.0)
	var sales: Array[float] = []
	crew.bale_cashed.connect(func(value: float) -> void: sales.append(value))
	var wallet := GameState.get_currency("cubes").to_float()
	var pause := StoryPause.new()
	add_child_autofree(pause)
	pause.set_paused(true)
	for frame: int in 4:
		crew._process(0.0)
	pause.set_paused(false)
	assert_eq(driver["carry"], [17.0])
	assert_eq(sales.size(), 0)
	assert_eq(crew.cashed, 0.0)
	assert_eq(GameState.get_currency("cubes").to_float(), wallet)
	crew._process(0.05)
	crew._process(0.05)
	assert_true(driver["carry"].is_empty())
	assert_eq(sales.size(), 1, "one handover when play resumes")
	assert_gt(crew.cashed, 0.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), wallet + crew.cashed, 0.001)
	assert_false(GameState._crew_sales.is_empty())
	GameState.currencies = keep[0]
	GameState.stats = keep[1]
	GameState._income_log = keep[2]
	GameState._crew_sales = keep[3]
