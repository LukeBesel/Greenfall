extends GutTest
## [F056] Juno's signal from Lumi alone against linked restored bases (systems/fable/f056/).
## The real Verdance layout is rebuilt by the game's own globe build; the exhaustive and seeded
## checks run on the same ten directions over a smaller grid with every range scaled to it.

const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")
const SignalNetwork := preload("res://systems/fable/f056/signal_network.gd")
const Reach := preload("res://tools/fable/f056/reach_report.gd")

var _grid: SphereGrid          # Verdance, 163,842 cells
var _dirs: Array[Vector3] = []      # a new game's bases
var _old_dirs: Array[Vector3] = []  # the layout older saves keep (Garden Row elsewhere)
var _net: SignalNetwork
var _mini: SphereGrid          # the same directions on 10,242 cells
var _mini_net: SignalNetwork
var _scale: float = 1.0


func before_all() -> void:
	_grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	_dirs = Reach.dirs_of(_grid, Reach.VERDANCE_CELLS)
	_old_dirs = Reach.dirs_of(_grid, Reach.VERDANCE_CELLS_OLD)
	_net = SignalNetwork.new(_grid)
	_mini = SphereGrid.for_hex_size(5, 10.0)
	_scale = _mini.radius_m / _grid.radius_m
	_mini_net = SignalNetwork.new(_mini, _scaled(SignalNetwork.PROPOSED_RELAY_M), _scaled(SignalNetwork.PROPOSED_LINK_M), _scaled(SignalMask.PROPOSED_LADDER_M))


func _scaled(l: Array[float]) -> Array[float]:
	var out: Array[float] = []
	for v: float in l:
		out.append(v * _scale)
	return out


func _bytes(m: SignalMask, grid: SphereGrid) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(grid.cell_count())
	for c: int in m.cells():
		out[c] = 1
	return out


func _inside(a: PackedByteArray, b: PackedByteArray) -> bool:
	for i: int in a.size():
		if a[i] == 1 and b[i] == 0:
			return false
	return true


func _count(st: Dictionary, what: String) -> int:
	var n: int = 0
	for id: Variant in st:
		if st[id] == what:
			n += 1
	return n


func _pct(cells: int, grid: SphereGrid) -> String:
	return "%.2f%%" % (100.0 * float(cells) / float(grid.cell_count()))


# --- The real game state -------------------------------------------------------------------

func _real_globe(new_game: bool, sm: SiteManager) -> OrbitPlanet:
	var spec: Dictionary = GlobeSpec.of("verdance")
	var globe: OrbitPlanet = OrbitPlanet.new()
	# What scenes/slice_orbit.gd sets: a new game gets the current ground, a save keeps its own.
	globe.shore_v = JourneyGround.VERSION if new_game else 0
	globe.bellford_v = BellfordRiver.VERSION if new_game else 0
	add_child_autofree(globe)
	# before_field runs once the survey has placed the bases; nothing after it is needed here.
	globe.build(int(spec.get("seed", 4471)), spec, -1, {}, {}, PackedInt32Array(), func(p: OrbitPlanet) -> void:
		sm.setup(p, "verdance", p.sites))
	sm.set_process(false)
	autofree(sm)
	return globe


func test_both_layouts_are_the_games_own() -> void:
	for new_game: bool in [true, false]:
		var sm: SiteManager = SiteManager.new()
		var globe: OrbitPlanet = _real_globe(new_game, sm)
		var placed: Array = []
		for s: Dictionary in globe.sites:
			placed.append(int(s["cell"]))
		assert_eq(placed, Array(Reach.VERDANCE_CELLS if new_game else Reach.VERDANCE_CELLS_OLD), "the fixture is the layout %s builds" % ("a new game" if new_game else "an older save"))
		assert_eq(globe.grid.cell_count(), _grid.cell_count())


func test_the_adapter_reads_live_base_state() -> void:
	var sm: SiteManager = SiteManager.new()
	var globe: OrbitPlanet = _real_globe(true, sm)
	if globe.sites.size() != 10:
		fail_test("no real globe")
		return
	var net := SignalNetwork.new(globe.grid)
	var fresh: Array[Dictionary] = SignalNetwork.bases_from_sites(sm)
	assert_eq(fresh.size(), 10)
	var st: Dictionary = net.solve(fresh)["state"]
	assert_eq(st["base:0"], SignalNetwork.LIVE, "a new game: the home base alone")
	assert_eq(_count(st, SignalNetwork.OFF), 9)
	var before: PackedInt32Array = net.mask(fresh, _dirs[0], 0).cells()
	# A base that was never restored gets a top level in the data: nothing may change.
	sm.levels[6] = 5
	sm.levels[1] = 5
	assert_eq(net.mask(SignalNetwork.bases_from_sites(sm), _dirs[0], 0).cells(), before, "an unrestored base's level shows nowhere")
	# The wake as the game does it (HubPurpose: set_level(i, 2) + set_built(i)).
	sm.set_level(9, 2)
	sm.set_built(9)
	var woke: Array[Dictionary] = SignalNetwork.bases_from_sites(sm)
	assert_eq(net.solve(woke)["state"]["base:9"], SignalNetwork.LIVE, "Garden Row links to the home base")
	assert_gt(net.mask(woke, _dirs[0], 0).cell_total(), before.size())
	# Continue: the manager's own save and load give the same network.
	var saved: Dictionary = sm.save_state()
	var sm2: SiteManager = SiteManager.new()
	autofree(sm2)
	sm2.setup(globe, "verdance", globe.sites)
	sm2.set_process(false)
	sm2.load_state(saved)
	assert_eq(str(net.solve(SignalNetwork.bases_from_sites(sm2))), str(net.solve(woke)), "after save and load")


# --- Where the ladders come from ----------------------------------------------------------

func test_the_proposed_ranges_are_the_layouts_own_distances() -> void:
	var want: Array = [[_dirs, "new game", 1853.7, 2549.4], [_old_dirs, "older saves", 1810.2, 3034.9]]
	for row: Array in want:
		var dirs: Array[Vector3] = row[0]
		var cover: float = Reach.covering_radius_m(_grid, dirs)
		var hop: float = Reach.longest_needed_hop_m(_grid, dirs)
		var story: float = 0.0  # the farthest a story step lands from every base restored before it
		for k: int in range(1, 10):
			var near: float = INF
			for j: int in k:
				near = minf(near, _grid.great_circle_m(dirs[Reach.VERDANCE_STORY[k]], dirs[Reach.VERDANCE_STORY[j]]))
			story = maxf(story, near)
		print("[f056] Verdance (%s): radius %.0f m, farthest cell from its nearest base %.0f m, longest hop needed to join all ten %.0f m, farthest story step from earlier bases %.0f m" % [row[1], _grid.radius_m, cover, hop, story])
		assert_almost_eq(cover, float(row[2]), 2.0)
		assert_almost_eq(hop, 2101.0, 2.0)
		assert_almost_eq(story, float(row[3]), 2.0)
		assert_gte(_net.relay_reach_m(5), cover, "top ground reach covers the farthest cell (%s)" % row[1])
		assert_lt(_net.relay_reach_m(4), cover, "one level lower does not: the last step is earned")
		assert_gte(2.0 * _net.link_range_m(2), hop, "ten just-restored bases can all link")
		assert_gte(_net.link_range_m(1) + _net.link_range_m(2), story, "every story step links the moment it is restored")
		assert_lt(_net.lumi_reach_m(99), cover, "Lumi's own top reach is below it")


# --- Lumi alone ----------------------------------------------------------------------------

func test_lumi_alone_stays_small_wherever_he_stands() -> void:
	var spots: Array[Vector3] = [_dirs[0], -_dirs[0], _grid.centers[0], _grid.centers[_grid.cell_count() / 3]]
	for level: int in 5:
		var most: int = 0
		for d: Vector3 in spots:
			most = maxi(most, _net.lumi_mask(d, level).cell_total())
		print("[f056] Lumi alone, signal level %d (%.0f m): %d cells, %s of Verdance" % [level, _net.lumi_reach_m(level), most, _pct(most, _grid)])
		assert_lt(float(most) / _grid.cell_count(), 0.03, "Lumi alone never passes 3% of the planet")
	assert_lt(_net.lumi_reach_m(99), _net.grid.radius_m * PI, "and no level makes it the whole planet")


# --- No chain through a base that is not restored ------------------------------------------

func _line(restored: Array[int], middle: Dictionary = {}) -> Array[Dictionary]:
	# Home, a middle base and a far base on one great circle; neighbours link, the ends do not.
	var hop: float = 1.6 * _mini_net.link_range_m(2)
	var out: Array[Dictionary] = []
	for i: int in 3:
		var d: Vector3 = Vector3(0, 1, 0).rotated(Vector3(1, 0, 0), hop * i / _mini.radius_m)
		out.append({"id": "b%d" % i, "dir": d, "restored": restored.has(i), "level": 2, "home": i == 0})
	out[1].merge(middle, true)
	return out


func test_an_unrestored_base_is_never_a_hop() -> void:
	var far_only: Dictionary = _mini_net.solve(_line([0, 2]))
	assert_eq(far_only["state"]["b2"], SignalNetwork.DARK, "too far from home with the middle base unrestored")
	assert_eq(far_only["links"], [], "and no link is reported")
	var plain: PackedInt32Array = _mini_net.mask(_line([0, 2])).cells()
	# Everything the data could claim about the middle base while it is not restored.
	var claims: Array[Dictionary] = [
		{"level": 5}, {"level": 99}, {"seen": true, "woken": true, "built": 1}, {"restored": 1}, {"restored": "true"},
		{"dir": Vector3(0, 1, 0)}, {"dir": Vector3(0, 1, 0), "level": 5, "home": true}, {"home": true}, {"dir": Vector3.ZERO},
	]
	for extra: Dictionary in claims:
		var got: Dictionary = _mini_net.solve(_line([0, 2], extra))
		assert_eq(got["state"]["b2"], SignalNetwork.DARK, str(extra))
		assert_eq(got["state"]["b1"], SignalNetwork.OFF, str(extra))
		assert_eq(got["anchors"], ["b0"], str(extra))
		assert_eq(_mini_net.mask(_line([0, 2], extra)).cells(), plain, "same ground with %s" % str(extra))
	var chained: Dictionary = _mini_net.solve(_line([0, 1, 2]))
	assert_eq(chained["state"]["b2"], SignalNetwork.LIVE, "restoring the middle base completes the chain")
	assert_eq(chained["links"], [["b0", "b1"], ["b1", "b2"]])
	assert_gt(_mini_net.mask(_line([0, 1, 2])).cell_total(), plain.size())


func test_the_real_layout_needs_real_hops_to_reach_crane_court() -> void:
	# Crane Court is 5,559 m from the Landing Yard. Lake Light (1,860 m from it) and the Bus Depot
	# (1,788 m from Lake Light, 2,358 m from home) are the chain.
	var st: Dictionary = _net.solve(Reach.bases_at(_grid, _dirs, [0, 1]))["state"]
	assert_eq(st["base:1"], SignalNetwork.DARK)
	st = _net.solve(Reach.bases_at(_grid, _dirs, [0, 1], {6: 5, 5: 5}))["state"]
	assert_eq(st["base:1"], SignalNetwork.DARK, "top levels on unrestored bases in between change nothing")
	st = _net.solve(Reach.bases_at(_grid, _dirs, [0, 1, 6]))["state"]
	assert_eq([st["base:1"], st["base:6"]], [SignalNetwork.DARK, SignalNetwork.DARK], "the pair links to each other, not to home")
	st = _net.solve(Reach.bases_at(_grid, _dirs, [0, 1, 6, 5]))["state"]
	assert_eq(_count(st, SignalNetwork.LIVE), 4, "the Bus Depot closes the chain")


func test_lumi_lights_the_base_he_stands_at_and_only_that() -> void:
	var bases: Array[Dictionary] = Reach.bases_at(_grid, _dirs, [0, 1])
	assert_eq(_net.solve(bases, _dirs[1], 0)["state"]["base:1"], SignalNetwork.LIVE, "Lumi at Crane Court")
	assert_eq(_net.solve(bases, _dirs[1], 0)["anchors"], ["base:0", "base:1"])
	assert_eq(_net.solve(bases, _dirs[0], 4)["state"]["base:1"], SignalNetwork.DARK, "Lumi at home, top level: still out of reach")
	assert_eq(_net.solve(Reach.bases_at(_grid, _dirs, [0]), _dirs[1], 4)["state"]["base:1"], SignalNetwork.OFF, "standing at an unrestored base does not switch it on")
	var at_far: SignalMask = _net.mask(bases, _dirs[1], 0)
	assert_true(at_far.sees_dir(_dirs[1]) and at_far.sees_dir(_dirs[0]), "both ends in signal while he is there")


# --- Nothing outside the restored bases can show ------------------------------------------

func test_two_worlds_that_differ_only_in_unrestored_bases_answer_alike() -> void:
	var rng := RandomNumberGenerator.new()
	var pairs: int = 0
	for seed_value: int in 60:
		rng.seed = 5600 + seed_value
		var restored: Array[int] = [0]
		var levels: Dictionary = {}
		for i: int in range(1, 10):
			if rng.randf() < 0.45:
				restored.append(i)
			levels[i] = rng.randi_range(2, 5)
		var mini_dirs: Array[Vector3] = _dirs
		var lumi: Vector3 = mini_dirs[rng.randi_range(0, 9)]
		var a: Array[Dictionary] = Reach.bases_at(_mini, mini_dirs, restored, levels)
		var want: String = str(_mini_net.solve(a, lumi, 2))
		var want_cells: PackedInt32Array = _mini_net.mask(a, lumi, 2).cells()
		for _round: int in 3:
			var b: Array[Dictionary] = Reach.bases_at(_mini, mini_dirs, restored, levels)
			var hidden: int = 0
			for i: int in range(1, 10):
				if restored.has(i):
					continue
				hidden += 1
				# Half the time right beside a restored base or Lumi: the closest a hidden hop can be.
				var near: Vector3 = lumi if rng.randf() < 0.5 else mini_dirs[restored[rng.randi_range(0, restored.size() - 1)]]
				b[i]["dir"] = (near + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.02).normalized() if rng.randf() < 0.5 else Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
				b[i]["cell"] = _mini.cell_at(b[i]["dir"])
				b[i]["level"] = rng.randi_range(-3, 9)
				b[i]["seen"] = rng.randf() < 0.5
				if rng.randf() < 0.3:
					b[i]["home"] = true
			if hidden == 0:
				continue
			pairs += 1
			var got: String = str(_mini_net.solve(b, lumi, 2))
			if got != want:
				assert_eq(got, want, "seed %d" % seed_value)
				return
			if _mini_net.mask(b, lumi, 2).cells() != want_cells:
				fail_test("seed %d: the ground in signal changed" % seed_value)
				return
	print("[f056] %d world pairs that differ only in unrestored bases: 0 differences" % pairs)
	assert_gt(pairs, 150)


# --- Only ever more ---------------------------------------------------------------------------

func test_every_set_of_restored_bases_only_gains_from_one_more() -> void:
	var checked: int = 0
	for bits: int in 512:
		var restored: Array[int] = [0]
		for i: int in range(1, 10):
			if bits & (1 << (i - 1)):
				restored.append(i)
		var live: Array = _net.solve(Reach.bases_at(_grid, _dirs, restored))["live"]
		for add: int in range(1, 10):
			if restored.has(add):
				continue
			var more: Array[int] = restored.duplicate()
			more.append(add)
			var live2: Array = _net.solve(Reach.bases_at(_grid, _dirs, more))["live"]
			checked += 1
			for i: Variant in live:
				if not live2.has(i):
					fail_test("restoring base %d switched base %d off (set %d)" % [add, i, bits])
					return
	print("[f056] %d restore steps over all 512 sets of restored bases: no base ever went dark" % checked)
	assert_eq(checked, 9 * 256)


func test_random_campaigns_never_lose_ground() -> void:
	var rng := RandomNumberGenerator.new()
	var steps: int = 0
	for seed_value: int in 25:
		rng.seed = 900 + seed_value
		var restored: Array[int] = [0]
		var levels: Dictionary = {0: 1}
		var lumi: Vector3 = _dirs[0]
		var lumi_level: int = 0
		var prev: PackedByteArray = _bytes(_mini_net.mask(Reach.bases_at(_mini, _dirs, restored, levels), lumi, lumi_level), _mini)
		for _k: int in 40:
			var roll: float = rng.randf()
			var off: Array[int] = []
			for i: int in range(1, 10):
				if not restored.has(i):
					off.append(i)
			if roll < 0.3 and not off.is_empty():
				var i: int = off[rng.randi_range(0, off.size() - 1)]
				restored.append(i)
				levels[i] = 2
			elif roll < 0.85:
				var i: int = restored[rng.randi_range(0, restored.size() - 1)]
				levels[i] = mini(5, int(levels[i]) + 1)
			else:
				lumi_level = mini(4, lumi_level + 1)
			var now: PackedByteArray = _bytes(_mini_net.mask(Reach.bases_at(_mini, _dirs, restored, levels), lumi, lumi_level), _mini)
			steps += 1
			if not _inside(prev, now):
				fail_test("seed %d: a cell left the signal after a restore or a level" % seed_value)
				return
			prev = now
	print("[f056] %d seeded restore / level steps (Lumi staying put): no cell ever left the signal" % steps)
	assert_eq(steps, 1000)


# --- The path to the whole planet -----------------------------------------------------------

func test_the_story_order_grows_step_by_step_to_the_whole_planet() -> void:
	var names: Array[String] = []
	for i: int in 10:
		names.append(HubPlan.hub_name("verdance", i))
	for layout: Array in [[_dirs, "new game"], [_old_dirs, "older saves"]]:
		var dirs: Array[Vector3] = layout[0]
		var restored: Array[int] = []
		var levels: Dictionary = {0: 1}
		var last: int = 0
		for step: int in Reach.VERDANCE_STORY.size():
			var i: int = Reach.VERDANCE_STORY[step]
			restored.append(i)
			if i > 0:
				levels[i] = 2
			var bases: Array[Dictionary] = Reach.bases_at(_grid, dirs, restored, levels)
			var away: Dictionary = _net.solve(bases)["state"]  # Lumi gone: the bases on their own
			var here: int = _net.mask(bases, dirs[i], 0).cell_total()
			var alone: int = _net.lumi_mask(dirs[i], 0).cell_total()
			print("[f056] %s story %2d %-14s Lumi alone %3d cells | linked bases %6d cells %s | dark with Lumi away: %d" % [layout[1], step + 1, names[i], alone, here, _pct(here, _grid), _count(away, SignalNetwork.DARK)])
			assert_gt(here, last, "%s adds ground" % names[i])
			assert_eq(_count(away, SignalNetwork.DARK), 0, "%s is linked the moment it is restored" % names[i])
			last = here
		for level: int in [3, 4, 5]:
			for i: int in 10:
				levels[i] = level
			var total: int = _net.mask(Reach.bases_at(_grid, dirs, restored, levels)).cell_total()
			print("[f056] %s: all ten at level %d (%.0f m each): %d cells %s" % [layout[1], level, _net.relay_reach_m(level), total, _pct(total, _grid)])
			assert_gt(total, last, "level %d adds ground" % level)
			last = total
		assert_eq(last, _grid.cell_count(), "all ten at the top level: every cell of Verdance, with Lumi anywhere or nowhere (%s)" % layout[1])
	# The earlier top step of 1,850 m covered the older layout only: 1,854 m is needed in a new game.
	var short := SignalNetwork.new(_grid, [150.0, 450.0, 800.0, 1250.0, 1850.0])
	var all: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
	var top: Dictionary = {}
	for i: int in 10:
		top[i] = 5
	var missed: int = _grid.cell_count() - short.mask(Reach.bases_at(_grid, _dirs, all, top)).cell_total()
	print("[f056] a top reach of 1,850 m leaves %d cells of a new game's Verdance out of signal for good" % missed)
	assert_gt(missed, 0)
	assert_eq(short.mask(Reach.bases_at(_grid, _old_dirs, all, top)).cell_total(), _grid.cell_count())


func test_every_restore_order_ends_linked_and_the_fast_mask_matches_brute_force() -> void:
	var all: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
	for layout: Array in [[_dirs, "new game"], [_old_dirs, "older saves"]]:
		var dirs: Array[Vector3] = layout[0]
		var loose: Dictionary = Reach.dark_sets(SignalNetwork.new(_grid, SignalNetwork.PROPOSED_RELAY_M, [1100.0]), dirs)
		var proposed: Dictionary = Reach.dark_sets(_net, dirs)
		print("[f056] %s: sets of restored bases with a dark base while Lumi is away: link 1,100 m: %d of %d (up to %d dark); proposed 1,550 m: %d of %d (up to %d dark)" % [
			layout[1], loose["with_dark"], loose["sets"], loose["most_dark"], proposed["with_dark"], proposed["sets"], proposed["most_dark"]])
		assert_lt(int(proposed["with_dark"]), int(loose["with_dark"]))
		assert_eq(_count(_net.solve(Reach.bases_at(_grid, dirs, all))["state"], SignalNetwork.LIVE), 10, "all ten restored at the wake level: all linked")
	var m: SignalMask = _net.mask(Reach.bases_at(_grid, _dirs, [0, 9, 7], {0: 3, 9: 2, 7: 4}), _dirs[9], 1)
	assert_eq(m.cells(), m.cells_brute(), "the mask on the real grid against every cell tested one by one")
