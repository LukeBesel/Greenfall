extends GutTest
## [g11] The crew, track G11 (docs/HELPERS.md): faults of the 100-minute soak of 8 Dec and how a
## Scoopie works its hex.
## - an upgraded Haul Bug (19 m/s) circled its bale for good;
## - a stalled Haul Bug took the same bale again at once;
## - a Haul Bug at the conveyor put all its bales in a column over the hopper (up to 8 m in the air);
## - a bale on land across the water (an island): "no path" for every Haul Bug that picked it;
## - Scoopies took whichever piece was nearest (zig-zag); they mow the hex in lanes now.

var _g5: SphereGrid
var _t5: SphereTerrain
var _world_state: Dictionary


class FakeWorld extends Node3D:
	var _cubes_root: Node3D
	var depot: Node3D = null

	func add_cube(c: JunkCube) -> void:
		_cubes_root.add_child(c)


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_world_state = GameState.world.duplicate(true)


func after_each() -> void:
	GameState.world = _world_state


func _crew_world(junk: bool = false) -> Dictionary:
	var cells := SphereCells.new(_g5.cell_count())
	if not junk:
		cells.junk.fill(0.0)
		cells.state.fill(1)
		cells.refresh_all()
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var w := FakeWorld.new()
	add_child_autofree(w)
	w._cubes_root = Node3D.new()
	w.add_child(w._cubes_root)
	var crew := SphereCrew.new()
	w.add_child(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.world = w
	crew.add_cube_fn = Callable(w, "add_cube")
	crew.set_process(false)
	crew.bale_view.set_process(false)
	var lumi := Node3D.new()
	w.add_child(lumi)
	lumi.global_position = surface.ground(_g5.centers[100])
	crew.focus = lumi
	return {"cells": cells, "surface": surface, "crew": crew, "lumi": lumi, "w": w}


func _run(crew: SphereCrew, seconds: float, dt: float = 1.0 / 30.0) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).set_process(false)
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)


func _bale(crew: SphereCrew, cell: int, value: float = 50.0) -> Dictionary:
	crew._bale_seq += 1
	var b: Dictionary = {"id": crew._bale_seq, "cell": cell, "dir": _g5.centers[cell], "value": value, "units": 12.0, "claimed": "",
		"info": SphereBales.bale_info(12.0)}
	crew.bales.append(b)
	return b


# --- A fast robot gets there ---------------------------------------------------------------------

func test_a_fast_robot_reaches_a_point_beside_it() -> void:
	var w: Dictionary = _crew_world()
	var surface: SphereSurface = w["surface"]
	for spd: float in [3.6, 19.1, 60.0]:
		for d_m: float in [4.0, 12.0, 40.0]:
			var b := SphereBot.new()
			add_child_autofree(b)
			b.set_process(false)
			var d: Vector3 = _g5.centers[100]
			var side: Vector3 = SphereMath.any_perpendicular(d)
			b.setup(surface, d, side)  # the goal lies square off its nose
			b.speed = spd
			b.turn_rate = 2.4  # a Haul Bug
			b.stop_m = 0.5
			var goal: Vector3 = SphereMath.advance(d, side.rotated(d, PI * 0.5), d_m / surface.radius)[0]
			b.go_to_point(surface.ground(goal))
			var t: float = 0.0
			while b.has_goal() and t < 25.0:
				b.step(1.0 / 60.0)
				t += 1.0 / 60.0
			assert_false(b.has_goal(), "at %.1f m/s a point %.0f m off is reached (still %.1f m away after 25 s)" % [spd, d_m, b.dir.angle_to(goal) * surface.radius])


func test_an_upgraded_haul_bug_fetches_and_sells() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	for k: int in 4:
		_bale(crew, _g5.cells_around(100, 2)[7 + k * 3])
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	var b: SphereBot = u["bot"]
	assert_not_null(b)
	b.speed = 19.1  # Drive Motors and Mk tiers (data/robots.json): what the soak's Haul Bugs drove
	_run(crew, 90.0, 1.0 / 60.0)
	assert_eq(crew.bales.size(), 0, "all four bales fetched")
	assert_true((u["carry"] as Array).is_empty(), "none left on its back (%s)" % crew.status_text(u))
	assert_almost_eq(crew.cashed, 200.0 * Hub.trade_mult(), 0.01, "and sold")
	assert_eq(float(u["log"]["unstuck"]), 0.0, "without a stall")


# --- A stalled Haul Bug leaves that bale for a while ----------------------------------------------

func test_a_stalled_haul_bug_takes_another_bale() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var near: Dictionary = _bale(crew, _g5.cells_around(100, 1)[1])
	var far: Dictionary = _bale(crew, _g5.cells_around(100, 3)[30])
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	assert_true(crew._find_haul(u, 100))
	assert_eq(int(u["bale"]), int(near["id"]), "the nearest first")
	u["stall_best"] = -INF
	crew._check_stall(u, SphereCrew.STALL_S + 1.0)  # it could not get there
	assert_eq(int(u["bale"]), -1)
	assert_eq(str(near["claimed"]), "")
	assert_true(crew._find_haul(u, 100))
	assert_eq(int(u["bale"]), int(far["id"]), "the other bale next, not the same one again")
	crew._drop_job(u)
	crew._t += SphereCrew.SKIP_S + 1.0
	assert_true(crew._find_haul(u, 100))
	assert_eq(int(u["bale"]), int(near["id"]), "later it tries again")


# --- The conveyor: one bale at a time, never loose --------------------------------------------------

func test_haul_bug_unloads_onto_the_belt_one_by_one() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var surface: SphereSurface = w["surface"]
	var world: FakeWorld = w["w"]
	var up: Vector3 = _g5.centers[100]
	var st := Stations.new()
	world.add_child(st)
	st.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, SphereMath.any_perpendicular(up)), surface.ground(up))
	st._spawn_conveyor()
	var hp: Vector3 = st.conveyor._g(st.conveyor.hopper_pos())
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	var b: SphereBot = u["bot"]
	# Beyond the hopper, seen from the scale: the hopper is the nearer drop.
	b.dir = surface.up_at(hp + (hp - surface.ground(up)).normalized() * 9.0)
	b._apply_transform(0.0)
	u["carry"] = [10.0, 10.0, 10.0, 10.0]
	crew.set_process(true)
	var rode: Dictionary = {}
	var worst_loose: int = 0
	var top: float = 0.0
	var most_at_once: int = 0
	var saw_unload: bool = false
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000 and (not (u["carry"] as Array).is_empty() or str(u["mode"]) == "unload" or st.conveyor._pending != null):
		await get_tree().physics_frame
		saw_unload = saw_unload or str(u["mode"]) == "unload"
		var loose: int = 0
		var live: int = 0
		for n: Node in get_tree().get_nodes_in_group("junk_cube"):
			var c: JunkCube = n as JunkCube
			if c == null or c.is_queued_for_deletion():
				continue
			live += 1
			if c.claimed or c.carried or c.get_parent() == st.conveyor:
				rode[c.get_instance_id()] = true
			if not c.claimed and not c.carried and c.global_position.distance_to(hp) < 3.0:
				loose += 1
			top = maxf(top, (c.global_position - hp).dot(up))
		worst_loose = maxi(worst_loose, loose)
		most_at_once = maxi(most_at_once, live - rode.size())
	crew.set_process(false)
	assert_true(saw_unload, "it stood by the hopper and unloaded")
	assert_true((u["carry"] as Array).is_empty(), "all four bales off its back (mode %s, %d left)" % [u["mode"], (u["carry"] as Array).size()])
	assert_eq(rode.size(), 4, "each one rode the belt")
	assert_eq(worst_loose, 0, "none lay loose by the hopper")
	assert_eq(most_at_once, 0, "none was put down before the belt took it")
	assert_lt(top, 2.2, "none hung in the air (top %.1f m over the hopper)" % top)
	assert_eq(crew.bales.size(), 0, "and none came back as a lying bale")


func test_far_from_lumi_the_bales_are_sold_not_put_on_the_belt() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var surface: SphereSurface = w["surface"]
	var world: FakeWorld = w["w"]
	var up: Vector3 = _g5.centers[100]
	var st := Stations.new()
	world.add_child(st)
	st.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, SphereMath.any_perpendicular(up)), surface.ground(up))
	st._spawn_conveyor()
	var hp: Vector3 = st.conveyor._g(st.conveyor.hopper_pos())
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	var b: SphereBot = u["bot"]
	b.dir = surface.up_at(hp + (hp - surface.ground(up)).normalized() * 9.0)
	b._apply_transform(0.0)
	u["carry"] = [10.0, 10.0, 10.0]
	# Lumi 100 m off: no ground collider at the yard, nobody watching.
	(w["lumi"] as Node3D).global_position = surface.ground(SphereMath.advance(up, SphereMath.any_perpendicular(up), 100.0 / surface.radius)[0])
	_run(crew, 30.0)
	assert_true((u["carry"] as Array).is_empty())
	assert_almost_eq(crew.cashed, 30.0 * Hub.trade_mult(), 0.01, "sold as at the scale")
	assert_eq(get_tree().get_nodes_in_group("junk_cube").size(), 0, "no bale put into the world")


# --- Bales across the water ------------------------------------------------------------------------

## An island: `mid` stays land, `rings` rings of lake round it.
func _island(cells: SphereCells, mid: int, rings: int) -> void:
	for c: int in _g5.cells_around(mid, rings):
		if c != mid:
			cells.state[c] = 5


func test_a_bale_on_an_island_by_the_shore_is_fetched_and_the_haul_bug_comes_back() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var ring5: PackedInt32Array = _g5.cells_around(100, 5)
	var mid: int = ring5[ring5.size() - 1]
	_island(cells, mid, 1)
	assert_false(crew.haul_land(100).has(mid), "the island is not the hub's land")
	assert_gt(crew.haul_cell(mid, 100), -1, "its shore is a hex away")
	_bale(crew, mid)
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	_run(crew, 240.0)
	assert_eq(crew.bales.size(), 0, "fetched")
	assert_gt(crew.cashed, 0.0, "and sold (the Haul Bug came back off the island; it is %s)" % crew.status_text(u))
	assert_ne(str(u["idle"]), "no path")


func test_a_bale_far_across_the_water_is_nobodys_and_no_robot_bale_lands_there() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var world: FakeWorld = w["w"]
	var surface: SphereSurface = w["surface"]
	var ring7: PackedInt32Array = _g5.cells_around(100, 7)
	var mid: int = ring7[ring7.size() - 1]
	_island(cells, mid, 3)
	assert_eq(crew.haul_cell(mid, 100), -1, "three hexes of lake: no Haul Bug drives there")
	# Lumi's bale pressed there (Hover Jets) stays his.
	(w["lumi"] as Node3D).global_position = surface.ground(_g5.centers[mid])
	var c := JunkCube.create(BigNum.from_float(40.0), SphereBales.bale_info(10.0))
	world._cubes_root.add_child(c)
	c.freeze = true
	c.global_position = surface.ground(_g5.centers[mid]) + _g5.centers[mid] * 0.3
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	assert_eq(crew.bale_view.adopt_loose(30.0), 0, "not adopted")
	assert_eq(crew.bales.size(), 0)
	# A record from an older save lying there is skipped, not driven at.
	var b: Dictionary = _bale(crew, mid)
	assert_false(crew._find_haul(u, 100), "nothing to fetch")
	assert_eq(str(u["idle"]), "no bales")
	assert_eq(str(b["claimed"]), "")
	# A robot's own bale is put where the Haul Bugs can get it.
	var at: Vector3 = crew.haul_spot(_g5.centers[mid], 100)
	assert_true(crew.haul_land(100).has(_g5.cell_at(at)), "a robot's bale goes onto the hub's land")
	assert_eq(crew.haul_spot(_g5.centers[100], 100), _g5.centers[100], "on the hub's land it stays where it was made")
	# Loading such a save moves the bale to the nearest shore the Haul Bugs can drive to.
	var saved: Dictionary = crew.to_dict()
	crew.from_dict(saved)
	assert_eq(crew.bales.size(), 1)
	assert_true(crew.haul_land(100).has(int(crew.bales[0]["cell"])), "an old save's bale across the water is on reachable land after loading")


# --- A Scoopie mows its hex in lanes ---------------------------------------------------------------

func test_scoopie_mows_its_hex_lane_by_lane() -> void:
	var w: Dictionary = _crew_world(true)
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var field := SphereField.new(_g5, _t5, cells, 7)
	crew.field = field
	var c: int = _g5.cells_around(100, 1)[2]
	field.materialize(c)
	var n_pieces: int = field.pieces_in(c).size()
	var u: Dictionary = crew.spawn("scoopie", 0, c)
	var b: SphereBot = u["bot"]
	crew.order(u, c)
	var alive: Dictionary = {}
	for pid: int in field.pieces_in(c):
		alive[pid] = true
	var lanes: Array[int] = []
	var took_near: int = 0
	var turned: float = 0.0
	var drove: float = 0.0
	var flips: int = 0
	var last_w: float = 0.0
	var flip_t: float = INF
	var h: Vector3 = b.heading
	var dt: float = 1.0 / 30.0
	var t: float = 0.0
	var full_speed: float = b.speed
	while not alive.is_empty() and t < 900.0:
		b.set_process(false)
		b.step(dt)
		crew.tick(dt)
		t += dt
		var wv: float = h.signed_angle_to(b.heading, b.dir) / dt
		h = b.heading
		turned += absf(wv) * dt if b.moving_speed > 0.2 else 0.0
		drove += b.moving_speed * dt
		flip_t += dt
		if absf(wv) > 1.2 and b.moving_speed > 0.5:  # CrewProbe's steering reversal
			if signf(wv) != signf(last_w) and flip_t < 0.5:
				flips += 1
			last_w = wv
			flip_t = 0.0
		for pid: int in alive.keys():
			if field.piece_alive[pid] == 0:
				alive.erase(pid)
				var sw: Dictionary = u.get("sweep", {})
				assert_eq(int(sw.get("c", -1)), c, "the hex has its lanes")
				lanes.append(SphereCrew.lane_of(crew._hex_xy(c, field.piece_pos[pid]).y * float(sw["sy"])))
				if b.global_position.distance_to(field.piece_pos[pid]) < 2.2:
					took_near += 1
	assert_true(alive.is_empty(), "the whole hex is cleaned (%d of %d pieces left after %.0f s)" % [alive.size(), n_pieces, t])
	var back: int = 0
	for i: int in range(1, lanes.size()):
		if lanes[i] < lanes[i - 1]:
			back += 1
	assert_eq(back, 0, "lane after lane, never back to an earlier one")
	assert_gt(lanes[-1] - lanes[0], 4, "across the whole hex (%d lanes)" % (lanes[-1] - lanes[0] + 1))
	assert_gt(float(took_near) / n_pieces, 0.9, "each piece is taken from beside it (%d of %d)" % [took_near, n_pieces])
	var deg100: float = rad_to_deg(turned) / maxf(drove, 1.0) * 100.0
	assert_lt(deg100, 3000.0, "it drives lanes, not a zig-zag (%.0f degrees of turning per 100 m; nearest-piece order: about 8000)" % deg100)
	assert_lt(float(flips) / (t / 60.0), 4.0, "few steering reversals (%.1f a minute; nearest-piece order: 13)" % (float(flips) / (t / 60.0)))
	# The pace holds: a hex takes what its junk takes at the robot's scoop rate, plus the way.
	var bare: float = SphereWork.UNITS_PER_CELL / CrewRate.unit_rate("scoopie", 0)
	assert_lt(t, bare * 1.25, "no slower than before (%.0f s for a hex, %.0f s at the bare rate)" % [t, bare])
	crew.tick(dt)
	assert_almost_eq(b.speed, full_speed, 0.001, "off the lane it drives at its own speed again")
