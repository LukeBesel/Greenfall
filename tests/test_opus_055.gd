extends GutTest
## [O055] Incremental autosave snapshot prototype (systems/opus/o055/): the incremental garden
## snapshot equals Garden.persist_sparse() byte for byte after random real growth, sowing and
## edits; the shared to_dict equals GameState.to_dict(); and with real payments (garden blooms,
## Haul Bug crew sales, plain income) landing between and during snapshot steps, no snapshot ever
## loses or doubles money. A naive split snapshot (wallet on one frame, garden on the next) is
## shown to break the same invariant, which is why the prototype never splits the ledger.

class QuietGarden extends Garden:
	func on_paving(_s: int) -> bool:
		return false

	func _update_inst(_s: int) -> void:
		pass

class Yard extends Node:
	var field: SphereField
	var planet: PlanetData
	var view: Node
	var garden: Garden
	var hex_levels: HexLevels

	func set_life(_id: int, _life: float) -> void:
		pass

var _saved: Array


func before_each() -> void:
	_saved = [GameState.world, GameState.orbit, GameState.stats, AutoGrow.force, GameState.flags,
		GameState.currencies.duplicate(), GameState.flat_world, GameState.districts, GameState.current_hub,
		GameState._income_log.duplicate(), GameState._crew_sales.duplicate()]
	GameState.world = {}
	GameState.orbit = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState.flat_world = {}  # as on the globe: the hub's dict is GameState.world, kept under orbit.hub_worlds
	GameState.districts = {}
	GameState.current_hub = 0
	GameState.currencies = {}
	for id: String in Currencies.IDS:
		GameState.currencies[id] = BigNum.zero()
	GameState._income_log.clear()
	GameState._crew_sales.clear()
	AutoGrow.force = 1


func after_each() -> void:
	GameState.world = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	AutoGrow.force = _saved[3]
	GameState.flags = _saved[4]
	GameState.currencies = _saved[5]
	GameState.flat_world = _saved[6]
	GameState.districts = _saved[7]
	GameState.current_hub = _saved[8]
	GameState._income_log.assign(_saved[9])
	GameState._crew_sales.assign(_saved[10])


func _yard() -> Yard:
	var w: Yard = autofree(Yard.new())
	w.view = w
	var grid := SphereGrid.for_hex_size(3)
	var cells := SphereCells.new(grid.cell_count())
	cells.set_junk(2, 1.0)
	cells.set_state(3, PlanetData.State.WATER)
	for id: int in range(4, 324):
		cells.set_junk(id, 0.0)
	w.field = SphereField.new(grid, SphereTerrain.new(grid), cells)
	w.planet = PlanetData.new(4471, 3)
	w.planet.junk = cells.junk.duplicate()
	w.planet.state = cells.state.duplicate()
	w.garden = autofree(QuietGarden.new())
	w.garden.world = w
	w.garden.sparse = true
	w.garden.setup()
	w.hex_levels = autofree(HexLevels.new())
	w.hex_levels.world = w
	w.hex_levels.sparse = true
	w.hex_levels.celebrate = false
	w.hex_levels.setup()
	w.hex_levels.levels.clear()
	for id: int in range(4, 324):
		w.hex_levels.levels[id] = 1
	return w


static func _canon(v: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(v))


## One random round of real garden life plus direct edits (all through the Garden's own arrays).
func _churn(g: Garden, rng: RandomNumberGenerator, edits: int, grow: bool = true) -> void:
	if grow:
		g._auto_step(2.0)  # real sowing pass
		g._process(rng.randf_range(0.5, 30.0))  # real growth
	var planted := g.planted_slots()
	for i: int in edits:
		var r: int = rng.randi_range(0, 7)
		if planted.is_empty() or r == 0:
			g.ensure_hex(rng.randi_range(4, 323))  # a new cell gets slots
			continue
		var s: int = planted[rng.randi_range(0, planted.size() - 1)]
		match r:
			1: g.slot_stage[s] = rng.randi_range(0, 4)
			2: g.slot_water[s] = rng.randf_range(0.0, 200.0)
			3: g.slot_progress[s] = rng.randf()
			4: g.slot_progress[s] = -0.0  # same float as 0.0, different bytes
			5: g.slot_species[s] = -1  # a plant gone
			6:  # a whole cell cleared
				var h: int = g.slot_hex[s]
				for sl: int in g.hex_slots.get(h, PackedInt32Array()):
					g.slot_species[sl] = -1
			7: g.slot_species[s] = rng.randi_range(0, g.species.size() - 1)


func test_incremental_garden_equals_full_persist_after_random_rounds(seed_v: int = use_parameters([55, 56, 57])) -> void:
	var g := _yard().garden
	var snap := O055GardenSnapshot.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var compared := 0
	var reused := 0
	for round: int in 40:
		_churn(g, rng, rng.randi_range(0, 12), round % 3 != 2)  # every third round: edits only (a quiet minute)
		var inc := snap.persist(g)
		var full := g.persist_sparse()
		assert_eq(inc.cells.size(), full.cells.size(), "seed %d round %d: cell count" % [seed_v, round])
		assert_eq(_canon(inc), _canon(full), "seed %d round %d: same parsed dict as the full pass" % [seed_v, round])
		var diff := 0
		for k: String in full.cells:  # byte-identical strings per cell, not only equal parses
			if inc.cells.get(k) != full.cells[k]:
				diff += 1
		assert_eq(diff, 0, "seed %d round %d: cells whose strings differ" % [seed_v, round])
		compared += full.cells.size()
		reused += full.cells.size() - int(snap.stats.cells_encoded)
	assert_gt(compared, 1000, "the rounds planted enough cells to mean something (%d cell compares)" % compared)
	assert_gt(reused, 0, "some cells were reused from the cache (%d)" % reused)
	gut.p("[o055] seed %d: %d cell compares, %d reused from cache, planted %d slots" % [seed_v, compared, reused, g.planted_slots().size()])


func test_a_snapshot_is_frozen_and_safe_to_share_with_the_save_thread() -> void:
	var g := _yard().garden
	var snap := O055GardenSnapshot.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5501
	for i: int in 6:
		_churn(g, rng, 4)
	var s1 := snap.persist(g)
	var text1 := JSON.stringify(s1)
	assert_true(s1.is_read_only() and (s1.cells as Dictionary).is_read_only())
	for k: String in s1.cells:
		assert_true((s1.cells[k] as Array).is_read_only())
		break
	for i: int in 6:
		_churn(g, rng, 8)
		snap.persist(g)
	assert_eq(JSON.stringify(s1), text1, "later growth and snapshots never change an earlier snapshot")


func _hub_setup(g: Garden) -> void:
	GameState.orbit = {"schema": 1, "hexes_paid": {"7": true}, "hub_worlds": {"0": GameState.world}, "cubes": [{"v": [3.0, 0]}]}
	GameState.world["hub_level"] = 2
	GameState.world["garden"] = g.persist_sparse()


func test_shared_to_dict_equals_to_dict_and_shares_only_the_garden() -> void:
	var w := _yard()
	var g := w.garden
	var rng := RandomNumberGenerator.new()
	rng.seed = 5502
	for i: int in 8:
		_churn(g, rng, 6)
	_hub_setup(g)
	GameState.add_currency("cubes", BigNum.from_float(1234.5))
	var snap := O055Snapshot.new()
	var shared := snap.commit(g, Callable(), GameState.world)
	var full := GameState.to_dict()
	shared.erase("saved_unix")
	full.erase("saved_unix")
	assert_eq(_canon(shared), _canon(full), "same save as GameState.to_dict() in the same frame")
	assert_eq(JSON.stringify(shared), JSON.stringify(full), "even the key order (the file's bytes) is the same")
	assert_true(is_same(shared.orbit.hub_worlds["0"].garden, GameState.world.garden), "the garden is shared, not copied")
	GameState.orbit.hexes_paid["8"] = true
	GameState.world["hub_level"] = 3
	assert_false(shared.orbit.hexes_paid.has("8"), "everything else is still a deep copy")
	assert_eq(int(shared.orbit.hub_worlds["0"].hub_level), 2)
	var loaded: Variant = GameState.world.get("garden")
	GameState.from_dict(_canon(shared))
	var back: Dictionary = GameState.orbit.hub_worlds["0"].garden
	assert_eq(_canon(back), _canon(loaded), "it loads as the same garden")
	assert_false(back.is_read_only(), "a loaded garden is an ordinary dictionary")


## Wallet value of a save dictionary (all currencies, as floats).
static func _wallet(d: Dictionary) -> float:
	var t := 0.0
	for k: String in d.currencies:
		t += BigNum.from_serialized(d.currencies[k]).to_float()
	return t


## Bloomed (stage 4) plants in a save dictionary's garden.
static func _bloomed(d: Dictionary) -> int:
	var n := 0
	var gd: Dictionary = d.orbit.hub_worlds["0"].garden
	for k: String in gd.cells:
		var sp: PackedByteArray = Marshalls.base64_to_raw(gd.cells[k][0])
		var st: PackedByteArray = Marshalls.base64_to_raw(gd.cells[k][1])
		for i: int in sp.size():
			if sp[i] > 0 and st[i] == 4:
				n += 1
	return n


## stats.plants_bloomed of a save dictionary: the counter a bloom bumps in the same frame as it
## sets the plant's stage (Garden._process). A save that has the bloom in one and not the other
## counts that bloom twice after the load, or never.
static func _bloom_stat(d: Dictionary) -> int:
	return int(d.stats.get("plants_bloomed", 0))


## The game's auto-grown garden (AutoGrow on, as shipped), every plant at stage 3, unbloomed.
func _blooming_garden() -> Garden:
	var g := _yard().garden
	AutoGrow.force = 1
	for i: int in 4:
		g._auto_step(2.0)
	for s: int in g.planted_slots():
		g.slot_stage[s] = 3
		g.slot_progress[s] = 0.0
	return g


## Make exactly n more plants bloom through the real Garden._process (bumps plants_bloomed).
func _bloom(g: Garden, n: int) -> int:
	var done := 0
	for s: int in g.planted_slots():
		if done >= n:
			break
		if g.slot_stage[s] == 3:
			g.slot_progress[s] = 0.9999999
			done += 1
	g._process(0.5)
	return done


func test_payments_between_and_during_steps_are_never_lost_or_doubled() -> void:
	var g := _blooming_garden()
	assert_gt(g.planted_slots().size(), 100, "a real garden to bloom")
	_hub_setup(g)
	var snap := O055Snapshot.new()
	var base := snap.commit(g, Callable(), GameState.world)
	var bloom0: int = _bloom_stat(base) - _bloomed(base)
	var wallet0: float = _wallet(base)
	var ledger := {"money": 0.0}
	var at_snapshot := {"money": 0.0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5503
	var pay := func() -> void:
		match rng.randi_range(0, 3):
			0: _bloom(g, rng.randi_range(1, 3))  # blooms: the stage and the counter move together
			1:
				var v := float(rng.randi_range(1, 40)) + 0.25
				GameState.add_crew_sale(BigNum.from_float(v))  # a Haul Bug's sale (GameState.add_crew_sale)
				ledger.money += v
			2:
				var v2 := float(rng.randi_range(1, 90)) + 0.5
				GameState.add_currency("cubes", BigNum.from_float(v2))  # a bale sale at the bin
				ledger.money += v2
			_: pass
	var during := 0
	for round: int in 40:
		pay.call()  # between snapshot steps: on the frames between a prewarm and the commit
		snap.prewarm(g)
		pay.call()
		# During a step: one payment inside the commit (as from a handler a persist_save triggers).
		var where: String = ["after_gather", "after_garden", "after_to_dict", "none"][round % 4]
		var fired := [false]
		snap.between = func(step: String) -> void:
			if step == "after_to_dict":
				at_snapshot.money = ledger.money  # what the save must hold: paid before this point
			if step == where and not fired[0]:
				fired[0] = true
				pay.call()
		var d := snap.commit(g, Callable(), GameState.world)
		snap.between = Callable()
		if fired[0]:
			during += 1
		if where != "after_to_dict":
			var full := GameState.to_dict()
			d.erase("saved_unix")
			full.erase("saved_unix")
			assert_eq(_canon(d), _canon(full), "round %d (%s): the snapshot is the state at the end of the commit" % [round, where])
		assert_almost_eq(_wallet(d), wallet0 + float(at_snapshot.money), 0.01, "round %d (%s): every payment before the snapshot point is in, none twice" % [round, where])
		assert_eq(_bloom_stat(d) - _bloomed(d), bloom0, "round %d (%s): blooms counted once (stat %d, bloomed %d)" % [round, where, _bloom_stat(d), _bloomed(d)])
	assert_gt(during, 20, "payments landed inside commits")
	assert_gt(_bloom_stat(GameState.to_dict()), 20, "blooms happened")
	gut.p("[o055] 40 commits, %d payments inside a commit, %d retries, money %.2f, blooms %d" % [during, snap.retries, float(ledger.money), _bloom_stat(GameState.to_dict())])


func test_a_naive_split_snapshot_loses_or_doubles_coupled_state() -> void:
	# The hazard the prototype avoids: the ledger read on one frame, the garden on a later one.
	var g := _blooming_garden()
	_hub_setup(g)
	var good := GameState.to_dict()
	var inv0: int = _bloom_stat(good) - _bloomed(good)
	# stats first, garden next frame (two blooms in between): those blooms count twice after load
	var stats_frame := GameState.to_dict()
	_bloom(g, 2)
	GameState.world["garden"] = g.persist_sparse()
	var split := GameState.to_dict()
	split["stats"] = stats_frame.stats
	assert_eq(_bloom_stat(split) - _bloomed(split), inv0 - 2, "split (ledger, then garden): two blooms counted again after load")
	# garden first, stats next frame: two blooms that never show again
	var garden_frame: Dictionary = g.persist_sparse()
	_bloom(g, 2)
	var split2 := GameState.to_dict()
	split2.orbit.hub_worlds["0"]["garden"] = garden_frame
	assert_eq(_bloom_stat(split2) - _bloomed(split2), inv0 + 2, "split (garden, then ledger): two blooms counted twice")
	# the prototype, the same sequence with a prewarm on the earlier frame: consistent
	var snap := O055Snapshot.new()
	snap.prewarm(g)
	_bloom(g, 2)
	var d := snap.commit(g, Callable(), GameState.world)
	assert_eq(_bloom_stat(d) - _bloomed(d), inv0, "prototype: consistent")
	assert_eq(snap.retries, 0)
