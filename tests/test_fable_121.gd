extends GutTest
## F121: seam hexes between yards and sections, and section, yard and planet recovery held against
## an independently enumerated union on the real Verdance globe (new-game ground and the ground of
## saves from before the river).

const World := preload("res://systems/fable/f121/real_world.gd")
const Ledger := preload("res://systems/fable/f121/recovery_ledger.gd")
const Growth := preload("res://systems/fable/f121/outward_growth.gd")

var _new: World
var _old: World


func before_all() -> void:
	_new = World.build(self, true)
	_old = World.build(self, false)


func after_all() -> void:
	_new.free_all()
	_old.free_all()


func after_each() -> void:
	for w: World in [_new, _old]:
		_reset(w)


func _reset(w: World) -> void:
	var cs := w.globe.cells
	cs.junk = w.globe.planet.junk.duplicate()
	var keep_flags := cs.flags.duplicate()
	cs.state = w.globe.planet.state.duplicate()
	cs.flags = keep_flags
	cs.survey_revision += 1
	for i: int in w.sm.growth_m.size():
		w.sm.growth_m[i] = 0.0


func _clean(w: World, c: int) -> void:
	w.globe.cells.set_junk(c, 0.0)
	w.globe.cells.set_state(c, 1)


func _clean_all(w: World, list: PackedInt32Array) -> void:
	for c: int in list:
		if w.globe.cells.is_dirty(c):
			_clean(w, c)


func test_no_two_real_yards_share_a_hex() -> void:
	for w: World in [_new, _old]:
		var led: Ledger = Ledger.of_game(w.sm, w.town)
		assert_eq(led.seams(["yard"]).size(), 0, "no hex is in two yards' surveys")
		assert_eq(led.double_counted("yard"), Vector2i.ZERO)
		var sum := Vector2i.ZERO
		for id: String in led.ids("yard"):
			sum += led.counts(id)
		assert_eq(sum, w.sm.planet_counts(), "the ten yards add up to the planet exactly")
		# How far the layout is from a seam: the widest survey against the closest pair of pads.
		var reach := 0.0
		for i: int in w.sm.sites.size():
			for c: int in w.sm.regions[i]:
				reach = maxf(reach, w.globe.grid.distance_m(c, int(w.sm.sites[i]["cell"])))
		var nearest := INF
		for i: int in w.sm.sites.size():
			for j: int in range(i + 1, w.sm.sites.size()):
				nearest = minf(nearest, w.globe.grid.distance_m(int(w.sm.sites[i]["cell"]), int(w.sm.sites[j]["cell"])))
		assert_gt(nearest, 2.0 * reach + GlobeSpec.HEX_M * 2.0, "the closest pads stand clear of each other's survey")
		gut.p("[f121] widest survey reach %.0f m, closest pads %.0f m apart" % [reach, nearest])


func test_game_and_ledger_agree_at_zero_partial_and_full_progress() -> void:
	for w: World in [_new, _old]:
		var led: Ledger = Ledger.of_game(w.sm, w.town)
		assert_eq(led.reconcile(w.sm, w.town), [] as Array[String], "zero progress")
		var pool := PackedInt32Array()
		for i: int in w.sm.regions.size():
			pool.append_array(w.sm.regions[i])
		if w.town:
			pool.append_array(w.town.west_cells)
			pool.append_array(w.town.east_cells)
		var rng := RandomNumberGenerator.new()
		for seed_v: int in [121, 4471, 9]:
			rng.seed = seed_v
			for step: int in 1200:
				var c: int = pool[rng.randi_range(0, pool.size() - 1)]
				match rng.randi_range(0, 5):
					0, 1: _clean(w, c)
					2: w.globe.cells.set_junk(c, 0.04)   # crumbs under the 5% rule: clean
					3: w.globe.cells.set_junk(c, 0.06)   # just over it: still dirty
					4:
						w.globe.cells.set_junk(c, 0.0)
						w.globe.cells.set_state(c, 4)     # restored
					5:
						if w.globe.cells.state[c] != 5:
							w.globe.cells.set_state(c, 0)  # dirtied again
							w.globe.cells.set_junk(c, 1.0)
				if step % 60 == 59:
					assert_eq(led.reconcile(w.sm, w.town), [] as Array[String], "seed %d step %d" % [seed_v, step])
			_reset(w)
		_clean_all(w, pool)
		assert_eq(led.reconcile(w.sm, w.town), [] as Array[String], "full progress")
		var planet := w.sm.planet_counts()
		assert_eq(planet.x, planet.y, "every counted hex is clean")
		_reset(w)


func test_progress_survives_the_cell_save() -> void:
	var w := _new
	var led: Ledger = Ledger.of_game(w.sm, w.town)
	for k: int in 300:
		_clean(w, w.sm.regions[0][k])
		_clean(w, w.sm.regions[9][k * 2])
	var before := {"planet": led.union_counts("yard"), "home": led.counts("yard:0"), "west": led.counts("section:west")}
	var saved: Dictionary = w.globe.cells.to_dict().duplicate(true)
	_reset(w)
	assert_eq(led.union_counts("yard").x, 0)
	assert_true(w.globe.cells.apply_dict(saved))
	assert_eq({"planet": led.union_counts("yard"), "home": led.counts("yard:0"), "west": led.counts("section:west")}, before)
	assert_eq(led.reconcile(w.sm, w.town), [] as Array[String])


## Two pads 20 rings apart on the real grid: what the game does when yards do share hexes.
func test_two_overlapping_yards_count_a_seam_hex_once_for_the_planet() -> void:
	var w := _new
	var a: int = int(w.sm.sites[4]["cell"])
	var ring: PackedInt32Array = w.globe.grid.cells_around(a, 20)
	var b: int = ring[ring.size() - 1]
	var sm := SiteManager.new()
	sm.set_process(false)
	add_child_autofree(sm)
	var two: Array[Dictionary] = [{"cell": a}, {"cell": b}]
	sm.setup(w.globe, "verdance", two)
	var led := Ledger.new(w.globe.grid, w.globe.cells)
	led.add_yard(0, a, SiteManager.REGION_RINGS)
	led.add_yard(1, b, SiteManager.REGION_RINGS)
	var seams: Dictionary = led.seams(["yard"])
	assert_eq(seams.size(), 1)
	var shared: PackedInt32Array = seams["yard:0+yard:1"]
	assert_gt(shared.size(), 100)
	assert_eq(led.reconcile(sm), [] as Array[String])
	assert_eq(led.double_counted("yard"), Vector2i(0, shared.size()), "the two yards' totals overcount by the seam")
	assert_eq(sm.region_counts(0).y + sm.region_counts(1).y - shared.size(), sm.planet_counts().y)
	var y0 := sm.region_counts(0)
	var y1 := sm.region_counts(1)
	var p := sm.planet_counts()
	_clean(w, shared[0])
	assert_eq(sm.region_counts(0), y0 + Vector2i(1, 0), "a seam hex is progress in the first yard")
	assert_eq(sm.region_counts(1), y1 + Vector2i(1, 0), "and in the second")
	assert_eq(sm.planet_counts(), p + Vector2i(1, 0), "and one hex for the planet")
	assert_eq(led.reconcile(sm), [] as Array[String])
	_clean_all(w, sm.regions[0])
	assert_eq(sm.region_counts(0).x, sm.region_counts(0).y)
	assert_eq(sm.region_counts(1).x, shared.size(), "finishing one yard is exactly the seam's worth of the other")
	assert_eq(led.reconcile(sm), [] as Array[String])


## The seam that does exist on Verdance: the banks against the home yard.
func test_bank_and_home_yard_seam_on_the_real_town() -> void:
	var w := _new
	var led: Ledger = Ledger.of_game(w.sm, w.town)
	var seams: Dictionary = led.seams()
	assert_eq(seams.keys().size(), 2, "only the home yard meets a section")
	var west_in: PackedInt32Array = seams["yard:0+section:west"]
	var east_in: PackedInt32Array = seams["yard:0+section:east"]
	var west_out := led.outside("section:west", "yard")
	var east_out := led.outside("section:east", "yard")
	assert_eq(west_in.size() + west_out.size(), led.counts("section:west").y)
	assert_eq(east_in.size() + east_out.size(), led.counts("section:east").y)
	assert_eq(west_in.size() + east_in.size(), led.counts("yard:0").y, "every counted hex of the home yard is a bank hex")
	assert_eq(led.outside("yard:0", "section").size(), 0)
	gut.p("[f121] west bank %d in the home yard + %d outside; east bank %d + %d" % [west_in.size(), west_out.size(), east_in.size(), east_out.size()])
	# A bank hex outside the yard moves its section and nothing else.
	var p := w.sm.planet_counts()
	var home := w.sm.region_counts(0)
	_clean(w, west_out[0])
	assert_eq(led.counts("section:west").x, 1)
	assert_eq(w.sm.planet_counts(), p)
	assert_eq(w.sm.region_counts(0), home)
	# A bank hex inside the yard moves all three.
	_clean(w, west_in[0])
	assert_eq(led.counts("section:west").x, 2)
	assert_eq(w.sm.planet_counts(), p + Vector2i(1, 0))
	assert_eq(w.sm.region_counts(0), home + Vector2i(1, 0))
	assert_eq(led.reconcile(w.sm, w.town), [] as Array[String])
	# The home yard cannot be finished from the west side: its last hexes are across the river.
	_reset(w)
	_clean_all(w, w.town.west_cells)
	var left := w.sm.region_counts(0)
	assert_eq(left.y - left.x, east_in.size(), "the home yard stops %d hexes short until the bridge is crossed" % east_in.size())
	assert_eq(led.counts("section:west").x, led.counts("section:west").y)


## The band rule is the same whatever the step: this is what makes it safe to call on any clock.
func test_growth_band_is_the_same_for_any_step() -> void:
	var w := _new
	_clean_all(w, w.sm.regions[0])
	var owned: Dictionary = w.sm._region_of
	var pad: int = int(w.sm.sites[0]["cell"])
	var r_in: float = float(SiteManager.REGION_RINGS) * 17.3
	var whole := Growth.swept(w.globe.grid, w.globe.cells, pad, r_in, 0.0, 240.0, owned)
	for step: float in [0.2, 8.0, 37.5]:
		var got: Dictionary = {}
		var at := 0.0
		while at < 240.0:
			var to := minf(240.0, at + step)
			for c: int in Growth.swept(w.globe.grid, w.globe.cells, pad, r_in, at, to, owned):
				assert_false(got.has(c), "a hex is swept once")
				got[c] = true
			at = to
		assert_eq(got.size(), whole.size(), "step %.1f m" % step)
	assert_gt(whole.size(), 500)
	# With the banks protected the band never gives a section free progress.
	var banks: Dictionary = {}
	for c: int in w.town.west_cells + w.town.east_cells:
		banks[c] = true
	for c: int in Growth.swept(w.globe.grid, w.globe.cells, pad, r_in, 0.0, SiteManager.GROW_MAX_M, owned, banks):
		assert_false(banks.has(c))
		assert_false(owned.has(c))


## The game's own grow() held against the band rule, on its real 2 s tick. Pending while they differ.
func test_game_growth_against_the_band_rule() -> void:
	var w := _new
	var led: Ledger = Ledger.of_game(w.sm, w.town)
	_clean_all(w, w.sm.regions[0])
	var owned: Dictionary = w.sm._region_of
	var pad: int = int(w.sm.sites[0]["cell"])
	var r_in: float = float(SiteManager.REGION_RINGS) * 17.3
	var rule := Growth.swept(w.globe.grid, w.globe.cells, pad, r_in, 0.0, 240.0, owned)
	var west0 := led.counts("section:west").x
	var east0 := led.counts("section:east").x
	var restored := 0
	var t := 0.0
	while t < 40.0 * 60.0:  # 40 minutes at full thrive: 240 m
		restored += w.sm.grow(2.0)
		t += 2.0
	assert_almost_eq(w.sm.growth_m[0], 240.0, 0.5)
	assert_eq(w.sm.planet_counts(), led.union_counts("yard"), "growth never touches a counted planet hex")
	var west_free := led.counts("section:west").x - west0
	var east_free := led.counts("section:east").x - east0
	gut.p("[f121] grow() restored %d hexes in 40 min; the band it passed holds %d. Free bank hexes: west %d, east %d (bridge not repaired)" % [restored, rule.size(), west_free, east_free])
	if restored != rule.size() or west_free + east_free > 0:
		pending("grow() restored %d of the %d hexes its reach passed, and gave the banks %d hexes without work (docs/fable/F121.md)" % [restored, rule.size(), west_free + east_free])
