extends GutTest
## [g11] The crew, track G11 (docs/archive/HELPERS.md): faults of the 100-minute soak of 8 Dec and how a
## Scoopie works its hex. (The conveyor column and the far-island bales are fixed and tested by the
## bugs track: tests/test_qa_bugs*.gd; these stay as checks of what the player sees.)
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
	_bale(crew, mid)
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	_run(crew, 240.0)
	assert_eq(crew.bales.size(), 0, "fetched")
	assert_gt(crew.cashed, 0.0, "and sold (the Haul Bug came back off the island; it is %s)" % crew.status_text(u))
	assert_ne(str(u["idle"]), "no path")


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
		var gone: Array[int] = []  # the last crumbs go together as the hex turns clean: no order among them
		for pid: int in alive.keys():
			if field.piece_alive[pid] == 0:
				alive.erase(pid)
				var sw: Dictionary = u.get("sweep", {})
				assert_eq(int(sw.get("c", -1)), c, "the hex has its lanes")
				gone.append(SphereCrew.lane_of(crew._hex_xy(c, field.piece_pos[pid]).y * float(sw["sy"])))
				if b.global_position.distance_to(field.piece_pos[pid]) < 2.2:
					took_near += 1
		gone.sort()
		lanes.append_array(gone)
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


# --- A bale on land the scale is not joined to ------------------------------------------------------

func test_a_bale_on_another_shore_is_left_without_a_search() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	# A patch of land (seven hexes) with two rings of lake round it, 8 hexes from the base.
	var ring8: PackedInt32Array = _g5.cells_around(100, 8)
	var mid: int = ring8[ring8.size() - 1]
	var patch: Dictionary = {}
	for c: int in _g5.cells_around(mid, 1):
		patch[c] = true
	for c: int in _g5.cells_around(mid, 3):
		if not patch.has(c):
			cells.state[c] = 5
	assert_false(crew.haul_land(100).has(mid), "the patch is not joined to the base's land")
	assert_true(crew.haul_land(100).has(_g5.cells_around(100, 2)[9]), "the ground round the base is")
	assert_true(crew.route(100, mid, "haul").is_empty(), "and no route leads there")
	var far: Dictionary = _bale(crew, mid)
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	assert_false(crew._find_haul(u, 100), "nothing to fetch")
	assert_eq(str(u["idle"]), "no bales", "it is not 'no path': the bale was never tried")
	assert_eq(str(far["claimed"]), "")
	assert_false(crew._skip.has(mid), "no failed search was made")
	var near: Dictionary = _bale(crew, _g5.cells_around(100, 1)[1])
	assert_true(crew._find_haul(u, 100))
	assert_eq(int(u["bale"]), int(near["id"]), "a bale on its own land is fetched as ever")


# --- Pockets: a route out of walled-in ground costs no failed search ----------------------------------

func test_pockets_say_when_no_strict_route_exists() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var ring6: PackedInt32Array = _g5.cells_around(100, 6)
	var mid: int = ring6[ring6.size() - 1]
	var wall: Array[int] = []
	for c: int in _g5.cells_around(mid, 2):
		if not _g5.cells_around(mid, 1).has(c):
			crew.blocked[c] = true  # a ring of buildings round seven open hexes
			wall.append(c)
	var inside: int = _g5.cells_around(mid, 1)[3]
	assert_false(crew._strict_way(100, mid), "walled in: no strict route from the base")
	assert_true(crew._strict_way(mid, inside), "inside the ring there is one")
	assert_true(crew._strict_way(100, _g5.cells_around(100, 4)[40]), "and across open ground")
	assert_true(crew._strict_way(100, wall[0]) or crew._strict_way(mid, wall[0]), "a blocked hex is reached from the open ground beside it")
	# The answer is the search's own: wherever a strict search finds a route, the pockets said so.
	var pass_fn: Callable = func(c: int) -> bool: return crew.cells.state[c] != 5 and not crew.blocked.has(c)
	var tried: int = 0
	for to: int in [mid, inside, wall[0], wall[5], _g5.cells_around(100, 3)[20], _g5.cells_around(100, 8)[150]]:
		for from: int in [100, mid, wall[2]]:
			if from == to:
				continue
			tried += 1
			var found: bool = not SpherePath.astar_grid(_g5, from, to, pass_fn, 6000).is_empty()
			assert_eq(crew._strict_way(from, to), found, "hex %d to %d: pockets and search agree" % [from, to])
	assert_gt(tried, 12)
	assert_false(crew.route(100, mid, "haul").is_empty(), "the route itself still comes (through the wall, as before)")
	crew.blocked.erase(wall[0])
	crew.blocked.erase(wall[1])  # a gap in the ring (two hexes: the count changes)
	var open_now: bool = not SpherePath.astar_grid(_g5, 100, mid, pass_fn, 6000).is_empty()
	assert_eq(crew._strict_way(100, mid), open_now, "the pockets follow the buildings")


# --- Lumi's bales become the crew's only where a Haul Bug will come for them ---------------------------

func _put_loose_bale(w: Dictionary, at: Vector3) -> JunkCube:
	var surface: SphereSurface = w["surface"]
	var c := JunkCube.create(BigNum.from_float(40.0), SphereBales.bale_info(10.0))
	(w["w"] as FakeWorld)._cubes_root.add_child(c)
	c.freeze = true
	c.global_position = surface.ground(at) + at * 0.3
	return c


func test_lumis_bale_at_a_base_with_no_haul_bug_stays_his() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var surface: SphereSurface = w["surface"]
	# A second base about 1.2 km off (far outside base 1's reach).
	var far_hub: int = -1
	for c: int in _g5.cell_count():
		var m: float = _g5.distance_m(c, 100)
		if m > 1100.0 and m < 1300.0:
			far_hub = c
			break
	assert_gt(far_hub, -1)
	crew.hubs = [100, far_hub] as Array[int]
	crew.spawn("haulbug", 0, 100, 100)  # base 1 has a Haul Bug
	crew.spawn("scoopie", 0, far_hub, far_hub)  # the far base only a Scoopie
	var lumi: Node3D = w["lumi"]
	var by_far: Vector3 = SphereMath.advance(_g5.centers[far_hub], SphereMath.any_perpendicular(_g5.centers[far_hub]), 12.0 / surface.radius)[0]
	lumi.global_position = surface.ground(by_far)
	var c_far: JunkCube = _put_loose_bale(w, by_far)
	assert_eq(crew.bale_view.adopt_loose(30.0), 0, "at the far base no Haul Bug will come: the bale stays Lumi's")
	assert_eq(crew.bales.size(), 0)
	assert_eq(c_far.get_parent(), (w["w"] as FakeWorld)._cubes_root)
	crew.spawn("haulbug", 0, far_hub, far_hub)  # the far base gets its own Haul Bug
	assert_eq(crew.bale_view.adopt_loose(30.0), 1, "now it is the crew's")
	# At home it is as before.
	var by_home: Vector3 = SphereMath.advance(_g5.centers[100], SphereMath.any_perpendicular(_g5.centers[100]), 12.0 / surface.radius)[0]
	lumi.global_position = surface.ground(by_home)
	_put_loose_bale(w, by_home)
	assert_eq(crew.bale_view.adopt_loose(30.0), 1, "by base 1 its Haul Bug takes Lumi's bale")


# --- A calm top speed; the rest of the speed is load ------------------------------------------------------

func test_speed_past_the_calm_top_becomes_load() -> void:
	var ups: Dictionary = GameState.upgrades.duplicate()
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	for t: String in ["scoopie", "haulbug", "skimmer", "multibot"]:
		assert_almost_eq(SphereRobotKinds.speed(t, 0), Economy.robot_stat(t, "speed", 0), 0.001, "a new %s drives at its own speed" % t)
		assert_almost_eq(SphereRobotKinds.load_mult(t, 0), 1.0, 0.001)
		for tier: int in Economy.robot_tiers.size():
			assert_lte(SphereRobotKinds.speed(t, tier), SphereRobotKinds.top_speed(t) + 0.001, "%s Mk %d stays under its top speed" % [t, tier + 1])
	var top_tier: int = Economy.robot_tiers.size() - 1
	var raw: float = SphereRobotKinds.stat_speed("haulbug", top_tier)
	assert_gt(raw, SphereRobotKinds.top_speed("haulbug"), "the top tier's speed stat is past the calm top (%.1f m/s)" % raw)
	# What the upgrade is worth is kept up to the load cap: speed x load is the stat's speed, at most
	# LOAD_CAP x the top speed.
	var carry0: float = Economy.robot_stat("haulbug", "carry", top_tier)
	assert_almost_eq(SphereRobotKinds.speed("haulbug", top_tier) * SphereRobotKinds.load_mult("haulbug", top_tier),
		minf(raw, SphereRobotKinds.top_speed("haulbug") * SphereRobotKinds.LOAD_CAP), 0.01)
	# In play: a top-tier Haul Bug takes more bales a trip than its carry stat, at the calm speed.
	for k: int in 24:
		_bale(crew, _g5.cells_around(100, 2)[7 + (k % 10)])
	var u: Dictionary = crew.spawn("haulbug", top_tier, 100)
	var b: SphereBot = u["bot"]
	assert_almost_eq(b.speed, SphereRobotKinds.top_speed("haulbug"), 0.001, "it drives at the calm top speed")
	var most: int = 0
	var fastest: float = 0.0
	for i: int in 3600:
		b.set_process(false)
		b.step(1.0 / 30.0)
		crew.tick(1.0 / 30.0)
		most = maxi(most, (u["carry"] as Array).size())
		fastest = maxf(fastest, b.moving_speed)
	assert_gt(most, int(carry0), "and carries more than its %d forks hold (%d at once)" % [int(carry0), most])
	assert_lte(most, int(carry0 * SphereRobotKinds.load_mult("haulbug", top_tier)), "up to its load")
	assert_lte(fastest, SphereRobotKinds.top_speed("haulbug") + 0.01, "never faster on screen (%.1f m/s)" % fastest)
	assert_eq(crew.bales.size(), 0, "all 24 bales fetched in two minutes")
	GameState.upgrades = ups
