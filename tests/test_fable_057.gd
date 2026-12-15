extends GutTest
## [F057] The canonical region query (systems/fable/f057/region_query.gd) against the game's own
## surveys on the real Verdance globe: both Bellford banks, the home base and Garden Row (the
## second town of the story), plus a small layout where two base surveys overlap.

const RegionQuery := preload("res://systems/fable/f057/region_query.gd")
const GARDEN_ROW := 9

var _globe: OrbitPlanet
var _sm: SiteManager
var _town: Bellford
var _q: RegionQuery
var _junk: PackedFloat32Array
var _state: PackedByteArray
var _flags: Dictionary


func before_all() -> void:
	var spec: Dictionary = GlobeSpec.of("verdance")
	_globe = OrbitPlanet.new()
	# What scenes/slice_orbit.gd sets for a new game: the current ground and the river.
	_globe.shore_v = JourneyGround.VERSION
	_globe.bellford_v = BellfordRiver.VERSION
	add_child(_globe)
	_sm = SiteManager.new()
	_town = Bellford.new()
	# before_field runs once the survey has placed the river and the bases.
	_globe.build(int(spec.get("seed", 4471)), spec, -1, {}, {}, PackedInt32Array(), func(p: OrbitPlanet) -> void:
		_sm.setup(p, "verdance", p.sites)
		_town.so = SliceOrbit.new()
		_town.so.globe = p
		_town.geo = p.bellford
		if not p.bellford.is_empty():
			_town._split_banks())
	_sm.set_process(false)
	_junk = _globe.cells.junk.duplicate()
	_state = _globe.cells.state.duplicate()


func after_all() -> void:
	_town.so.free()
	_town.free()
	_sm.free()
	_globe.queue_free()


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}
	_globe.cells.junk = _junk.duplicate()
	_globe.cells.state = _state.duplicate()
	_q = RegionQuery.from_game(_sm, _town)


func after_each() -> void:
	GameState.flags = _flags


func _game_bank(key: String) -> Vector2i:
	_town._measure_bank(key, _town.west_cells if key == "west" else _town.east_cells)
	return _town.totals[key]


func _pair(r: Dictionary) -> Vector2i:
	return Vector2i(int(r["clean"]), int(r["total"]))


## Every number the game shows for these regions, against the query. "" when all agree.
func _disagreement() -> String:
	for i: int in _sm.regions.size():
		if _pair(_q.region("base:%d" % i)) != _sm.region_counts(i):
			return "base %d: query %s, game %s" % [i, _pair(_q.region("base:%d" % i)), _sm.region_counts(i)]
	for key: String in ["west", "east"]:
		if _pair(_q.region("bank:" + key)) != _game_bank(key):
			return "%s bank: query %s, game %s" % [key, _pair(_q.region("bank:" + key)), _game_bank(key)]
	if _q.counts(RegionQuery.planet_ids(_sm)) != _sm.planet_counts():
		return "planet: query %s, game %s" % [_q.counts(RegionQuery.planet_ids(_sm)), _sm.planet_counts()]
	return ""


func _clean(c: int, left: float = 0.0) -> void:
	SphereWork.write_cell(_globe.cells, null, c, left)  # the game's one writer of a cell's junk


# --- The same numbers as the game -------------------------------------------------------------

func test_a_new_game_matches_every_number_the_game_shows() -> void:
	assert_eq(_sm.regions.size(), 10)
	assert_gt(_town.west_cells.size(), 100, "the real West Bank")
	assert_gt(_town.east_cells.size(), 100, "the real East Bank")
	assert_eq(_disagreement(), "")
	for id: String in ["bank:west", "bank:east", "base:0", "base:%d" % GARDEN_ROW]:
		var r: Dictionary = _q.region(id)
		print("[f057] new game %-10s measured %4d, counts %4d, clean %3d, work %4d, water %3d, base ground %3d" % [id, r["measured"], r["total"], r["clean"], (r["dirty"] as PackedInt32Array).size(), r["excluded"]["water"], r["excluded"]["hub_ground"]])
		assert_false(r["complete"])
		assert_eq(int(r["total"]), int(r["clean"]) + (r["dirty"] as PackedInt32Array).size())
		assert_eq(int(r["measured"]), int(r["total"]) + int(r["excluded"]["water"]) + int(r["excluded"]["hub_ground"]))


func test_seeded_cleanup_keeps_matching_the_game_at_every_step() -> void:
	var rng := RandomNumberGenerator.new()
	var pool := PackedInt32Array()
	for id: String in _q.ids():
		pool.append_array(_q._lists[id])
	var lefts: Array[float] = [0.0, 0.0, 0.0, 0.03, 0.05, 0.051, 0.2, 0.6]
	var checks: int = 0
	for seed_value: int in 4:
		rng.seed = 5700 + seed_value
		_globe.cells.junk = _junk.duplicate()
		_globe.cells.state = _state.duplicate()
		for step: int in 1500:
			var c: int = pool[rng.randi_range(0, pool.size() - 1)]
			_clean(c, lefts[rng.randi_range(0, lefts.size() - 1)])
			if step % 75 == 74:
				checks += 1
				var bad: String = _disagreement()
				if bad != "":
					fail_test("seed %d step %d: %s" % [seed_value, step, bad])
					return
	print("[f057] 4 seeds x 1,500 cell writes, compared with the game %d times (10 bases, 2 banks, planet): 0 differences" % checks)
	assert_eq(checks, 80)


# --- One owner per hex ------------------------------------------------------------------------

func test_areas_never_overlap_and_add_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 571
	var every: Dictionary = {}
	for id: String in _q.ids():
		for c: int in _q._lists[id]:
			every[c] = true
	for c: int in every:
		if rng.randf() < 0.4:
			_clean(c)
	var owned: Dictionary = {}
	var total: int = 0
	var clean: int = 0
	var work: int = 0
	for id: String in _q.ids():
		var a: Dictionary = _q.area(id)
		total += int(a["total"])
		clean += int(a["clean"])
		for c: int in a["dirty"]:
			if owned.has(c):
				fail_test("hex %d is work in %s and in %s" % [c, owned[c], id])
				return
			owned[c] = id
			work += 1
			if _q.area_of(c) != id or not _q.cell(c)["dirty"]:
				fail_test("hex %d: area() and cell() disagree" % c)
				return
	var whole: Vector2i = _q.counts(_q.ids())
	assert_eq(Vector2i(clean, total), whole, "areas add up to every measured hex counted once")
	assert_eq(work, whole.y - whole.x, "and their work lists are the dirty hexes, each once")
	for c: int in every:
		var info: Dictionary = _q.cell(c)
		if info["area"] == "" or not (info["regions"] as Array).has(info["area"]):
			fail_test("hex %d has no single owner among %s" % [c, info["regions"]])
			return
	# Where the surveys overlap on the real map, and which way each hex goes.
	var west: Dictionary = {}
	var east: Dictionary = {}
	for c: int in _town.west_cells:
		west[c] = true
	for c: int in _town.east_cells:
		east[c] = true
	var both: int = 0
	var home_only: int = 0
	for c: int in _sm.regions[0]:
		if _q.exclusion(c) != "":
			continue
		if west.has(c) or east.has(c):
			both += 1
			assert_true(str(_q.area_of(c)).begins_with("bank:"), "a bank owns a hex the home survey also measured")
		else:
			home_only += 1
	var bank_total: int = int(_q.region("bank:west")["total"]) + int(_q.region("bank:east")["total"])
	print("[f057] home survey counts %d hexes: %d are also bank hexes, %d are in neither bank. The banks count %d hexes: %d lie outside the home survey (they move the bank share, not the planet %%)" % [
		both + home_only, both, home_only, bank_total, bank_total - both])
	assert_gt(both, 0)
	assert_gt(bank_total - both, 0)
	assert_eq(int(_q.area("base:0")["total"]), home_only, "the home area is what the banks left")
	assert_eq(int(_q.area("base:0")["excluded"]["elsewhere"]) , both + _bank_excluded_in_home(west, east))


func _bank_excluded_in_home(west: Dictionary, east: Dictionary) -> int:
	var n: int = 0
	for c: int in _sm.regions[0]:
		if _q.exclusion(c) != "" and (west.has(c) or east.has(c)):
			n += 1
	return n


# --- Work and completion ------------------------------------------------------------------------

func test_a_region_completes_once_on_its_last_hex_and_touches_no_other() -> void:
	var id: String = "base:%d" % GARDEN_ROW
	var others: Dictionary = {}
	for o: String in ["bank:west", "bank:east", "base:0", "base:7"]:
		others[o] = _pair(_q.region(o))
	var work: PackedInt32Array = _q.region(id)["dirty"]
	assert_gt(work.size(), 500)
	var flips: int = 0
	for k: int in work.size():
		var before: Dictionary = _q.region(id)
		assert_false(before["complete"], "not complete with %d hexes of work left" % (work.size() - k)) if k % 100 == 0 or k == work.size() - 1 else null
		_clean(work[k], 0.04 if k % 2 == 0 else 0.0)  # a crumb under the 5% rule is clean too
		if _q.region(id)["complete"]:
			flips += 1
		if k == work.size() - 2:
			var last: Dictionary = _q.region(id)
			assert_eq(Array(last["actionable"]), [work[work.size() - 1]], "the one hex left is the work and the guide target")
			assert_eq(Array(last["guide"]), [work[work.size() - 1]])
	var done: Dictionary = _q.region(id)
	assert_eq(flips, 1, "complete exactly when the last hex is cleaned")
	assert_true(done["complete"])
	assert_eq(done["progress"], 1.0)
	assert_eq((done["actionable"] as PackedInt32Array).size(), 0)
	assert_eq(_pair(done), _sm.region_counts(GARDEN_ROW), "and the game agrees")
	for o: String in others:
		assert_eq(_pair(_q.region(o)), others[o], "%s untouched" % o)


func test_the_east_bank_is_measured_but_not_actionable_until_the_bridge_is_repaired() -> void:
	var east: Dictionary = _q.region("bank:east")
	assert_eq(east["blocked_by"], "bridge")
	assert_gt((east["dirty"] as PackedInt32Array).size(), 0, "the work is known")
	assert_eq((east["actionable"] as PackedInt32Array).size(), 0, "none of it can be reached")
	assert_eq((east["guide"] as PackedInt32Array).size(), 0)
	assert_false(_q.cell((east["dirty"] as PackedInt32Array)[0])["actionable"])
	assert_gt((_q.region("bank:west")["actionable"] as PackedInt32Array).size(), 0, "the West Bank is open")
	GameState.flags[Bellford.FLAG_FIXED] = true
	var fixed: RegionQuery = RegionQuery.from_game(_sm, _town)
	var open: Dictionary = fixed.region("bank:east")
	assert_eq(open["blocked_by"], "")
	assert_eq(open["actionable"], east["dirty"], "repaired: the same hexes, now actionable")
	assert_eq(_pair(open), _pair(east), "the repair changes access, not the measure")
	# The blocks that straddle the deck count and can be cleaned, but are never a guide target.
	var ramp: int = 0
	for id: String in ["bank:west", "bank:east"]:
		var r: Dictionary = fixed.region(id)
		for c: int in r["actionable"]:
			if _town._ramp_cells.has(c):
				ramp += 1
				assert_false((r["guide"] as PackedInt32Array).has(c))
				assert_false(_town.can_outline(c, id == "bank:east"), "the game's own outline rule agrees")
		assert_eq((r["actionable"] as PackedInt32Array).size() - (r["guide"] as PackedInt32Array).size() >= 0, true)
	print("[f057] %d bank hexes by the bridge ramps count and are work but are never a guide target" % ramp)
	assert_gt(ramp, 0)


func test_what_does_not_count_says_why() -> void:
	var seen := {"water": 0, "hub_ground": 0}
	for c: int in _sm.regions[0]:
		var info: Dictionary = _q.cell(c)
		if not info["counts"]:
			seen[info["exclusion"]] = int(seen.get(info["exclusion"], 0)) + 1
			assert_false(info["dirty"] or info["actionable"] or info["guide"])
			# Junk left on a hex that does not count never becomes work.
			_globe.cells.junk[c] = 1.0
			assert_false(_q.cell(c)["dirty"])
	assert_gt(int(seen["hub_ground"]), 0, "the yard")
	print("[f057] home survey hexes that do not count: %s" % str(seen))
	var far: int = -1  # a hex no survey measured
	for c: int in _globe.grid.cells_around(int(_sm.sites[0]["cell"]), 80):
		far = c
	assert_eq(_q.cell(far)["exclusion"], "unmeasured")
	assert_eq(_q.cell(far)["area"], "")
	assert_eq(_q.cell(-4)["exclusion"], "off_grid")
	assert_eq(_q.region("bank:north"), {}, "an unknown region is no region")


# --- Continue ------------------------------------------------------------------------------------

func test_partial_progress_reads_the_same_after_save_and_load() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 577
	for id: String in ["bank:west", "base:%d" % GARDEN_ROW]:
		for c: int in _q.region(id)["dirty"]:
			if rng.randf() < 0.35:
				_clean(c, 0.0 if rng.randf() < 0.7 else 0.3)
	var want: Array[String] = []
	for id: String in _q.ids():
		want.append(str(_q.region(id)) + str(_q.area(id)))
	var loaded := SphereCells.new(_globe.grid.cell_count())
	loaded.state = _state.duplicate()
	loaded.flags = _globe.cells.flags.duplicate()
	assert_true(loaded.apply_dict(_globe.cells.to_dict()), "the game's own cell save")
	var q2 := RegionQuery.new(_globe.grid, loaded)
	q2.add_bank("bank:west", _town.west_cells, _town._ramp_cells)
	q2.add_bank("bank:east", _town.east_cells, _town._ramp_cells)
	q2.set_blocked("bank:east", "bridge")
	for i: int in _sm.regions.size():
		q2.add_base("base:%d" % i, _sm.regions[i])
	var k: int = 0
	for id: String in q2.ids():
		assert_eq(str(q2.region(id)) + str(q2.area(id)), want[k], id)
		k += 1


# --- A second layout: two base surveys that overlap -------------------------------------------

class SmallGlobe:
	extends Node3D
	var grid: SphereGrid
	var terrain: SphereTerrain
	var cells: SphereCells
	var field: Variant = null
	var lumi: Node3D = null


func test_overlapping_base_surveys_follow_the_games_first_base_rule() -> void:
	var g := SmallGlobe.new()
	g.grid = SphereGrid.for_hex_size(5, 10.0)
	g.terrain = SphereTerrain.new(g.grid, 7)
	g.cells = SphereCells.new(g.grid.cell_count())
	add_child_autofree(g)
	var a: int = 100
	var b: int = g.grid.cells_around(a, 20)[-1]  # 20 rings apart: the 18-ring surveys overlap
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.setup(g, "verdance", [{"cell": a}, {"cell": b}])
	sm.set_process(false)
	sm.set_built(1)
	g.cells.state.fill(0)
	g.cells.junk.fill(1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5707
	for c: int in g.grid.cell_count():
		if rng.randf() < 0.1:
			g.cells.state[c] = 5
		elif rng.randf() < 0.5:
			g.cells.junk[c] = 0.0
			g.cells.state[c] = 1
	var q: RegionQuery = RegionQuery.from_game(sm)
	var shared: int = 0
	for c: int in sm.regions[1]:
		if (sm.regions[0] as PackedInt32Array).has(c):
			shared += 1
			assert_eq(q.area_of(c), "base:0") if shared < 20 else null
	assert_gt(shared, 100, "the two surveys really overlap")
	for c: Variant in sm._region_of:
		if q.area_of(int(c)) != "base:%d" % int(sm._region_of[c]):
			fail_test("hex %d: query %s, game base %d" % [c, q.area_of(int(c)), sm._region_of[c]])
			return
	assert_eq(_pair(q.region("base:0")), sm.region_counts(0))
	assert_eq(_pair(q.region("base:1")), sm.region_counts(1), "the owner's own number keeps the shared hexes")
	assert_eq(q.counts(RegionQuery.planet_ids(sm)), sm.planet_counts(), "the planet % counts them once")
	var sum: int = int(q.area("base:0")["total"]) + int(q.area("base:1")["total"])
	assert_eq(sum, q.counts(["base:0", "base:1"]).y, "areas add up with the shared hexes owned once")
	assert_lt(sum, int(q.region("base:0")["total"]) + int(q.region("base:1")["total"]), "adding the owners' numbers would count %d hexes twice" % shared)
	print("[f057] two bases 20 rings apart share %d hexes: owners' totals %d + %d, counted once %d" % [shared, q.region("base:0")["total"], q.region("base:1")["total"], sum])
	# A list with repeats and cells off the grid measures each real hex once.
	q.add_base("base:1", PackedInt32Array([b, b, -1, g.grid.cell_count() + 5, b]))
	assert_eq(int(q.region("base:1")["measured"]), 1)


# --- The crew's own range against the measured survey ---------------------------------------------

func test_the_crew_disc_and_the_survey_differ_at_the_second_town_and_the_query_says_where() -> void:
	# SphereCrew counts a hex as local when it lies within (rings + 0.5) x 17.35 m of the pad (its
	# rule before a base wakes). The survey is 18 rings of hexes. The query never uses the distance.
	var hub: int = int(_sm.sites[GARDEN_ROW]["cell"])
	var lim: float = (SphereWork.REGION_RINGS + 0.5) * 17.35
	var survey: Dictionary = {}
	for c: int in _sm.regions[GARDEN_ROW]:
		survey[c] = true
	var counted_out_of_disc: int = 0
	for c: int in _sm.regions[GARDEN_ROW]:
		if _q.exclusion(c) == "" and _globe.grid.distance_m(c, hub) >= lim:
			counted_out_of_disc += 1
	var disc_uncounted: int = 0
	for c: int in _globe.grid.cells_within(_globe.grid.centers[hub], lim + 20.0, hub):
		if _globe.grid.distance_m(c, hub) < lim and not survey.has(c) and _globe.cells.state[c] != 5:
			disc_uncounted += 1
			assert_eq(_q.cell(c)["exclusion"], "unmeasured", "land in the disc that no survey counts")
	print("[f057] Garden Row: %d counted survey hexes lie outside the crew's distance disc, %d land hexes inside the disc are in no survey" % [counted_out_of_disc, disc_uncounted])
	assert_gt(counted_out_of_disc + disc_uncounted, 0, "the two rules do not agree, which is why the query uses the measured lists")
