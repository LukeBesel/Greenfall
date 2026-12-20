extends GutTest
## [X004] The autosave's garden built on the save thread (systems/opus/x004/garden_save_job.gd).
## The snapshot is taken on the main thread in the same frame as GameState.to_dict() reads the
## stats and the wallet; the worker builds the garden while the main thread keeps playing (real
## Garden._process blooms, crew sales, bin sales, new cells). Checks, over 40+ commits:
## * the built garden and the whole save are byte-identical to what base writes for that frame
##   (Garden.persist_sparse() + GameState.to_dict() in the same frame), including the file;
## * plants_bloomed minus bloomed plants in the saved garden stays constant, and the wallet holds
##   every payment before the snapshot and none after it;
## * the worker needs no Node: the job builds the same garden after the Garden node is freed.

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

const DIR := "user://x004test"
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
	DirAccess.make_dir_recursive_absolute(DIR)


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
	for f: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))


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
	w.garden = QuietGarden.new()  # freed by the tests (one frees it early on purpose)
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


## Runs job.build() on a worker thread while `meanwhile` keeps changing the game on the main
## thread; returns how many main-thread changes landed while the worker was still building.
func _build_while(jobs: Array, d: Variant, path: String, meanwhile: Callable) -> int:
	var box: Array = [false]
	var task: int = WorkerThreadPool.add_task(func() -> void:
		if d is Dictionary:
			X004GardenSaveJob.finish(d, jobs)
			box[0] = SaveManager.write_dict(path, d) if path != "" else true
		else:
			for j: X004GardenSaveJob in jobs:
				j.build()
			box[0] = true, false, "x004")
	var overlapped := 0
	for i: int in 200:  # change the game as fast as the main thread can while the worker runs
		if WorkerThreadPool.is_task_completed(task):
			break
		meanwhile.call()
		overlapped += 1
	WorkerThreadPool.wait_for_task_completion(task)
	assert_true(box[0], "the worker finished (and wrote the file)")
	return overlapped


func test_built_garden_is_byte_identical_to_persist_sparse_of_its_frame(seed_v: int = use_parameters([55, 56, 57])) -> void:
	var w := _yard()
	var g := w.garden
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var compared := 0
	var overlapped := 0
	for round: int in 40:
		_churn(g, rng, rng.randi_range(0, 12), round % 3 != 2)
		var job := X004GardenSaveJob.take(g, GameState.world)
		var ref := g.persist_sparse()  # base, the same frame
		var ref_text := JSON.stringify(ref)
		overlapped += _build_while([job], null, "", func() -> void: _churn(g, rng, 6))
		assert_eq(JSON.stringify(job.result), ref_text, "seed %d round %d: the worker's garden is byte-identical to base's of its frame" % [seed_v, round])
		compared += (ref.cells as Dictionary).size()
	assert_gt(compared, 1000, "enough cells compared (%d)" % compared)
	assert_gt(overlapped, 0, "the main thread changed the garden while workers built (%d changes)" % overlapped)
	gut.p("[x004] seed %d: %d cell compares, %d main-thread changes during builds" % [seed_v, compared, overlapped])
	g.free()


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


## Make up to n more plants bloom through the real Garden._process (bumps plants_bloomed).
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


func _hub_setup(g: Garden) -> void:
	GameState.orbit = {"schema": 1, "hexes_paid": {"7": true}, "hub_worlds": {"0": GameState.world}, "cubes": [{"v": [3.0, 0]}]}
	GameState.world["hub_level"] = 2
	GameState.world["garden"] = g.persist_sparse()


## The patched SaveManager.save_game(true, true) gather, step by step: persist_save puts the
## shell in the hub dict, to_dict copies it, the worker builds and splices. The reference is
## base's save of the same frame (persist_sparse + to_dict, nothing runs in between).
func _commit(g: Garden) -> Array:
	var job := X004GardenSaveJob.take(g, GameState.world)
	GameState.world["garden"] = job.shell
	var d := GameState.to_dict()
	var refg := g.persist_sparse()
	GameState.world["garden"] = refg
	var ref := GameState.to_dict()
	GameState.world["garden"] = job.shell
	ref["saved_unix"] = d["saved_unix"]  # the only field base itself stamps with the wall clock
	return [job, d, ref, refg]


func test_ledger_over_42_commits_with_blooms_and_payments_while_the_worker_builds() -> void:
	var g := _blooming_garden()
	assert_gt(g.planted_slots().size(), 100, "a real garden to bloom")
	_hub_setup(g)
	var c0 := _commit(g)
	(c0[0] as X004GardenSaveJob).land()
	var base: Dictionary = c0[2]
	var bloom0: int = _bloom_stat(base) - _bloomed(base)
	var wallet0: float = _wallet(base)
	var ledger := {"money": 0.0, "blooms": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4004
	var pay := func() -> void:
		match rng.randi_range(0, 4):
			0, 4: ledger.blooms += _bloom(g, rng.randi_range(1, 3))  # stage and counter move together
			1:
				var v := float(rng.randi_range(1, 40)) + 0.25
				GameState.add_crew_sale(BigNum.from_float(v))  # a Haul Bug's sale
				ledger.money += v
			2:
				var v2 := float(rng.randi_range(1, 90)) + 0.5
				GameState.add_currency("cubes", BigNum.from_float(v2))  # a bale sale at the bin
				ledger.money += v2
			_: g.ensure_hex(rng.randi_range(4, 323))  # a new cell gets slots (appends to every slot array)
	var overlapped := 0
	var file_same := 0
	for round: int in 42:
		for i: int in rng.randi_range(0, 3):  # the frames between two autosaves
			pay.call()
		var c := _commit(g)
		var job: X004GardenSaveJob = c[0]
		var d: Dictionary = c[1]
		var ref: Dictionary = c[2]
		var money_at: float = ledger.money
		var ref_text := JSON.stringify(ref)
		var path := DIR.path_join("r%d.save" % round)
		overlapped += _build_while([job], d, path, pay)
		job.land()  # SaveManager.finish_write on the landing frame
		assert_eq(JSON.stringify(d), ref_text, "round %d: the save is byte-identical to base's of its frame" % round)
		var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		var bytes := f.get_buffer(f.get_length())
		f = null
		if bytes == ref_text.to_utf8_buffer():
			file_same += 1
		var back: Dictionary = SaveManager.read_dict(path)
		assert_false(bytes.get_string_from_utf8().contains(X004GardenSaveJob.MARK), "round %d: no placeholder in the file" % round)
		assert_eq(_bloom_stat(back) - _bloomed(back), bloom0, "round %d: every bloom counted once (stat %d, bloomed %d)" % [round, _bloom_stat(back), _bloomed(back)])
		assert_almost_eq(_wallet(back), wallet0 + money_at, 0.01, "round %d: every payment before the snapshot, none after" % round)
		assert_true(is_same(GameState.world.garden, job.result), "round %d: the hub dict has the real garden back" % round)
		assert_eq(JSON.stringify(GameState.world.garden), JSON.stringify(c[3]), "round %d: and it is base's garden of that frame" % round)
	assert_eq(file_same, 42, "every file's bytes equal base's save of the same frame")
	assert_gt(ledger.blooms, 20, "blooms happened (%d)" % ledger.blooms)
	assert_gt(overlapped, 20, "payments and blooms landed while the worker built (%d)" % overlapped)
	GameState.world["garden"] = g.persist_sparse()  # what the next save's persist_save does
	var now := GameState.to_dict()
	assert_eq(_bloom_stat(now) - _bloomed(now), bloom0, "the live game still balances")
	gut.p("[x004] 42 commits, %d files byte-identical, %d blooms, money %.2f, %d payments/blooms during worker builds" % [file_same, ledger.blooms, float(ledger.money), overlapped])
	g.free()


func test_a_naive_split_snapshot_loses_or_doubles_but_the_job_does_not() -> void:
	var g := _blooming_garden()
	_hub_setup(g)
	var good := GameState.to_dict()
	var inv0: int = _bloom_stat(good) - _bloomed(good)
	# O055's counterexample: stats first, garden a frame later (two blooms in between)
	var stats_frame := GameState.to_dict()
	_bloom(g, 2)
	GameState.world["garden"] = g.persist_sparse()
	var split := GameState.to_dict()
	split["stats"] = stats_frame.stats
	assert_eq(_bloom_stat(split) - _bloomed(split), inv0 - 2, "split (ledger, then garden): two blooms counted again after load")
	var garden_frame: Dictionary = g.persist_sparse()
	_bloom(g, 2)
	var split2 := GameState.to_dict()
	split2.orbit.hub_worlds["0"]["garden"] = garden_frame
	assert_eq(_bloom_stat(split2) - _bloomed(split2), inv0 + 2, "split (garden, then ledger): two blooms counted twice")
	# The job: snapshot and to_dict in one frame, two blooms before the worker builds, two during.
	GameState.world["garden"] = g.persist_sparse()
	var now := GameState.to_dict()
	var inv1: int = _bloom_stat(now) - _bloomed(now)
	var c := _commit(g)
	_bloom(g, 2)
	_build_while([c[0]], c[1], "", func() -> void: _bloom(g, 1))
	(c[0] as X004GardenSaveJob).land()
	assert_eq(_bloom_stat(c[1]) - _bloomed(c[1]), inv1, "the job: consistent")
	g.free()


func test_the_worker_needs_no_node() -> void:
	var w := _yard()
	var g := w.garden
	var rng := RandomNumberGenerator.new()
	rng.seed = 4005
	for i: int in 8:
		_churn(g, rng, 6)
	var job := X004GardenSaveJob.take(g, GameState.world)
	var ref := JSON.stringify(g.persist_sparse())
	g.free()  # the Garden node is gone before the worker starts
	w.garden = null
	_build_while([job], null, "", func() -> void: pass)
	assert_eq(JSON.stringify(job.result), ref, "built from the job's own copies only")
	var old := {"cells": {"1": ["a"]}}
	GameState.world["garden"] = old
	var g2 := _yard().garden
	var j2 := X004GardenSaveJob.take(g2, GameState.world)
	GameState.world["garden"] = j2.shell
	old = {}
	j2.build()
	j2.land()
	assert_null(j2._old, "the previous save's garden is let go on the worker")
	assert_false((GameState.world.garden as Dictionary).has(X004GardenSaveJob.MARK))
	g2.free()
