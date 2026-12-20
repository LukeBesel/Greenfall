extends GutTest
## [opus O157] Active vs away cleanup fractions at identical boundaries with three short departures.
##
## "Active": Lumi is on the planet, at another hub: a woken base's keepers (planet/sites/base_keepers.gd,
## real BaseKeepers._process/_clear, real OrbitCrews.work_cell) clean its region. "Away": Lumi is on
## another planet: only RemoteProgress (real add_away/landing_claim/arrive, real SphereWork.catch_up)
## works the planet. A departure frees the scene, so a new BaseKeepers starts on every landing
## (nothing of it is saved: _acc and _t). Fixture: the wheel yard of tests/test_unattended_base.gd
## (real grid level 5, terrain seed 7, field seed 7, SliceOrbit stub that records on_hex_clean).
## Independent ledger: dirty cells counted from SphereCells in this file.

const HOME := 100
const AWAY := 3000
const FRAME := 1.0 / 60.0

class Yard extends SliceOrbit:
	var restored: Array[int] = []

	func on_hex_clean(hid: int, _quiet: bool = false, _report: Dictionary = {}, _by_lumi: bool = false) -> void:
		restored.append(hid)

class StubCrews extends OrbitCrews:
	var grid_: SphereGrid
	var cells_: SphereCells
	var hubs_: Array = []

	func catch_up(play_s: float, pace: float = 1.0) -> Dictionary:
		return SphereWork.catch_up(grid_, cells_, null, hubs_, play_s, "verdance", pace)

var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var _keep: Array = []


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)


func before_each() -> void:
	_keep = [GameState.orbit, CradleMode.profile, GameState.flags, GameState.currencies, GameState.stats, GameState.upgrades,
		CradleMode.persist]
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState.currencies = {"cubes": BigNum.from_float(0), "parts": BigNum.from_float(0)}
	CradleMode.persist = false
	RemoteProgress._acc = 0.0


func after_each() -> void:
	GameState.orbit = _keep[0]
	CradleMode.profile = _keep[1]
	GameState.flags = _keep[2]
	GameState.currencies = _keep[3]
	GameState.stats = _keep[4]
	GameState.upgrades = _keep[5]
	CradleMode.persist = _keep[6]
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false


func _yard(planet: String, level: int) -> Yard:
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var cells := SphereCells.new(grid.cell_count())
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, SphereField.new(grid, terrain, cells, 7), surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	crew.process_mode = Node.PROCESS_MODE_DISABLED
	GameState.orbit = {"hub_plan": {"1": {"woken": true}}}
	CradleMode.profile = {"current": 0, "worlds": [{"planet": planet}]}
	var so: Yard = autofree(Yard.new())
	so.globe = autofree(OrbitPlanet.new())
	so.globe.grid = grid
	so.globe.cells = crew.cells
	so.globe.field = crew.field
	so.globe.terrain = terrain
	so.crews = autofree(OrbitCrews.new())
	so.crews.setup(so.globe)
	so.crews.crew = crew
	so.sites = autofree(OrbitSites.new())
	so.sites.so = so
	var sm := SiteManager.new()
	so.sites.add_child(sm)
	so.sites.sm = sm
	sm.cells = crew.cells
	sm.sites = [{"cell": HOME}, {"cell": AWAY}]
	sm.regions = [grid.cells_around(HOME, 2), grid.cells_around(AWAY, 8)]
	sm.levels = PackedInt32Array([1, level])
	sm.built = PackedByteArray([1, 1])
	sm.nearest = 0  # Lumi stands at the home hub: hub 1 is unattended
	var purpose: HubPurpose = autofree(HubPurpose.new())
	purpose.so = so
	purpose.sites = so.sites
	purpose.sm = sm
	purpose.planet = planet
	so.sites.purpose = purpose
	crew.max_near = 0
	return so


func _clean_in(so: Yard, i: int) -> int:
	var n := 0
	for c: int in so.sites.sm.regions[i]:
		if not so.sites.sm.cells.is_dirty(c):
			n += 1
	return n


## Plays `secs` of frames on a NEW BaseKeepers (a landing builds a new scene), returns cells cleared.
func _stay(so: Yard, secs: float) -> int:
	# The departure saved the world and the landing loads it (only GameState.orbit matters here).
	GameState.orbit = JSON.parse_string(JSON.stringify(GameState.orbit))
	var k := BaseKeepers.attach(so.sites)
	var before := _clean_in(so, 1)
	var t := 0.0
	var frames: int = roundi(secs / FRAME)
	for f: int in frames:
		k._process(FRAME)
		t += FRAME
	var got := _clean_in(so, 1) - before
	assert_eq(got, k.cleared, "keepers' own count = ledger")
	k.free()
	return got


## The ledger's own model of the keepers: a tick every >= TICK_S of frames, owed += rate*t/60,
## whole cells paid, fraction kept only while the scene lives.
func _model(secs: float, rate: float, frames: int = -1) -> int:
	if frames < 0:
		frames = roundi(secs / FRAME)
	var t := 0.0
	var acc := 0.0
	var n := 0
	for f: int in frames:
		t += FRAME
		if t >= BaseKeepers.TICK_S:
			acc += rate * t / 60.0
			t = 0.0
			var w: int = int(acc)
			acc -= w
			n += w
	return n


## Active: three short stays on the planet (each ends in a departure) vs one stay of the same total.
func test_three_short_departures_lose_the_keepers_fraction() -> void:
	var rows: Array[String] = []
	var worst_loss := 0
	for planet: String in ["verdance", "ochre"]:
		for level: int in [1, 2, 5]:
			CradleMode.profile = {"current": 0, "worlds": [{"planet": planet}]}
			var rate: float = BaseKeepers.rate(level, 0)
			var cell_s: float = 60.0 / rate
			var bounds: Array[float] = [BaseKeepers.TICK_S - FRAME, BaseKeepers.TICK_S, cell_s - FRAME, cell_s, cell_s + FRAME,
				2.0 * cell_s - 0.5, 50.0, 119.9, 120.0, 120.1]
			for s: float in bounds:
				var one := _yard(planet, level)
				var long := _stay(one, 3.0 * s)
				var three := _yard(planet, level)
				var split := _stay(three, s) + _stay(three, s) + _stay(three, s)
				assert_eq(long, _model(3.0 * s, rate), "%s L%d one stay of %.3f s matches the ledger" % [planet, level, 3.0 * s])
				var loss: int = long - split
				worst_loss = maxi(worst_loss, absi(loss))
				if _patched():
					# The owed fraction and unticked time ride the save: same frames, same cells.
					assert_eq(split, _model(0.0, rate, 3 * roundi(s / FRAME)), "%s L%d three carried stays of %.3f s" % [planet, level, s])
					assert_lte(absi(loss), 1, "at most the one frame rounding of 3 x s vs 3s")
				else:
					assert_eq(split, 3 * _model(s, rate), "%s L%d three stays of %.3f s match the ledger" % [planet, level, s])
					# Bound: each departure drops < 1 owed cell plus < TICK_S of unticked time.
					assert_lte(loss, 3 * ceili(1.0 + rate * BaseKeepers.TICK_S / 60.0), "per departure at most one cell and a tick")
				rows.append("%s L%d rate %.2f/min  stay %.3f s  one x %.3f s: %d cells  three: %d cells  lost %d" % [
					planet, level, rate, s, 3.0 * s, long, split, loss])
	for r: String in rows:
		gut.p("O157 " + r)
	gut.p("O157 worst loss over three departures: %d cells" % worst_loss)
	if not _patched():
		assert_gt(worst_loss, 0, "base 6762a034: the keepers' fraction is not saved across a departure")


func _patched() -> bool:
	return (load("res://planet/sites/base_keepers.gd") as GDScript).source_code.contains("keep_acc")


## Away: the same three short stays with Lumi on another planet. Keepers do not run; robots pay only
## past min_away_s. Compare the fraction of the hub's region cleaned in each mode at the same seconds.
func test_active_vs_away_fraction_same_seconds() -> void:
	var rows: Array[String] = []
	for s: float in [40.0, 119.9, 120.0, 130.0]:
		# Active, keepers only (no robot at hub 1).
		var a := _yard("ochre", 2)
		var n_reg: int = a.sites.sm.regions[1].size()
		var active := _stay(a, s) + _stay(a, s) + _stay(a, s)
		# Away: RemoteProgress over the same hub region (same rings) with no robot, then with one Scoopie.
		var away := {}
		for fleet: Array in [[], [{"type": "scoopie", "tier": 0, "role": "clean", "hub": AWAY}]]:
			var b := _yard("ochre", 2)
			var sc: StubCrews = autofree(StubCrews.new())
			sc.grid_ = grid
			sc.cells_ = b.sites.sm.cells
			sc.hubs_ = [{"cell": AWAY, "robots": fleet, "rings": 8}]
			sc.crew = autofree(SphereCrew.new())
			for u: Dictionary in fleet:
				sc.crew.units.append(u.duplicate())
			CradleMode.profile = CradleMode.default_profile()
			GameState.flags.erase("landing_claim_id")
			var w: Dictionary = CradleMode.current_world()
			var before := _clean_in(b, 1)
			for trip: int in 3:
				var left := s
				while left > 1e-9:
					var dt := minf(1.0, left)
					RemoteProgress.add_away(w, dt)
					left -= dt
				RemoteProgress.arrive(sc)
			away[fleet.size()] = _clean_in(b, 1) - before
		rows.append("stay 3 x %.1f s: active keepers %d cells (%.2f%% of hub region), away no robot %d, away one Scoopie %d (%.2f%%)" % [
			s, active, 100.0 * active / n_reg, away[0], away[1], 100.0 * away[1] / n_reg])
		assert_eq(away[0], 0, "a woken base with no robot cleans nothing while Lumi is on another planet")
		if s < RemoteProgress.min_away_s():
			assert_eq(away[1], 0, "base 6762a034: every stay under min_away_s is erased (O021)")
	for r: String in rows:
		gut.p("O157 " + r)
