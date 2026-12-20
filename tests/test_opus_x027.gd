extends GutTest
## [X027] X003's packed garden (fmt 2) encoded on the save thread by X004's GardenSaveJob.
## Needs the X027 production diff (docs/opus/X027.md): Garden.persist_packed / pack_columns /
## decode_cells and plants/garden_save_job.gd (class GardenSaveJob).
## Part 1 (from X003): an old dict save and the packed save load to the same garden, byte for byte;
##   packed round trips exactly; unreached/three-column cells carry through; damage loads empty.
## Part 2 (from X004, adapted to the packed format): the job's worker-built garden is byte-identical
##   to persist_packed() of its frame while the main thread keeps changing the garden; over 42
##   commits with real blooms and payments during the worker's build the whole save and the file are
##   byte-identical to a synchronous save of that frame and the plants_bloomed ledger holds; the
##   worker needs no Node.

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

const DIR := "user://x027test"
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


func _yard(save: Variant = null, own: bool = false) -> Yard:
	if save != null:
		GameState.world = {"garden": JSON.parse_string(JSON.stringify(save))}  # through the file's JSON
	var w: Yard = autofree(Yard.new())
	w.view = w
	var grid := SphereGrid.for_hex_size(3)
	var cells := SphereCells.new(grid.cell_count())
	cells.set_junk(0, 0.0)
	cells.set_junk(1, 0.0)
	cells.set_junk(2, 1.0)
	cells.set_state(3, PlanetData.State.WATER)
	for id: int in range(4, 324):
		cells.set_junk(id, 0.0)
	w.field = SphereField.new(grid, SphereTerrain.new(grid), cells)
	w.planet = PlanetData.new(4471, 3)
	w.planet.junk = cells.junk.duplicate()
	w.planet.state = cells.state.duplicate()
	w.garden = QuietGarden.new() if own else autofree(QuietGarden.new())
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
	GameState.world = {}
	return w


## A garden grown by the real auto-sowing and growth, then edited the ways a save must keep.
func _grown(sd: int) -> Garden:
	var g := _yard().garden
	seed(sd)
	for r: int in 12:
		g._auto_step(2.0)
		g._process(0.5)
	g.ensure_hex(0)
	g.ensure_hex(1)
	var a: int = g.hex_slots[0][0]
	g.slot_species[a] = 2
	g.slot_stage[a] = 3
	g.slot_water[a] = -0.0  # same float as 0.0, different bytes
	g.slot_progress[a] = 0.123456789
	var bed: int = g.add_bed(PackedVector3Array([g.slot_pos[a]]))[0]
	g.slot_species[bed] = 1
	g.slot_water[bed] = 6.5
	g.ensure_hex(5)  # made, nothing planted: saved by neither format as a planted cell
	var pl := g.planted_slots()
	g.slot_species[pl[pl.size() / 2]] = -1  # a removed plant
	return g


func _slots_of(g: Garden) -> Dictionary:
	var out: Dictionary = {}
	for h: int in g.hex_slots:
		var ids: PackedInt32Array = g.hex_slots[h]
		if ids.is_empty():
			continue
		var a: int = ids[0]
		var b: int = a + ids.size()
		var sp := g.slot_species.slice(a, b)
		if sp.count(-1) == sp.size():
			continue
		out[h] = [sp, g.slot_stage.slice(a, b), g.slot_water.slice(a, b).to_byte_array(), g.slot_progress.slice(a, b).to_byte_array(), g.slot_pos.slice(a, b)]
	return out


func test_old_dict_save_and_packed_save_load_to_the_same_garden(sd: int = use_parameters([55, 56, 57])) -> void:
	var g := _grown(sd)
	var legacy := g.persist_sparse()
	var packed := g.persist_packed()
	assert_eq(int(packed.fmt), 2)
	assert_eq(packed.cells, {}, "an older build reads an empty garden, not a string")
	assert_gt(legacy.cells.size(), 20)
	var from_old := _yard(legacy).garden
	var from_new := _yard(packed).garden
	# A dict save's file has its cells in sorted-key order (JSON.stringify sorts), so its slot ids
	# come in that order; the packed save keeps the order they were made in. Slot ids were never
	# kept across a load; each cell's slots, their positions and contents are, and are compared.
	assert_true(_sorted(from_new.hex_slots.keys()) == _sorted(from_old.hex_slots.keys()), "the same cells are made")
	assert_eq(from_new.slot_hex.size(), from_old.slot_hex.size(), "and the same number of slots")
	assert_true(from_new.hex_life == from_old.hex_life, "the same hex life")
	assert_eq(JSON.stringify(from_new.persist_beds()), JSON.stringify(from_old.persist_beds()))
	assert_eq(JSON.stringify(from_new.persist_beds()), JSON.stringify(JSON.parse_string(JSON.stringify(g.persist_beds()))))
	var want := _slots_of(g)
	assert_true(_slots_of(from_new) == want, "every planted cell is the original, byte for byte (packed)")
	assert_true(_slots_of(from_old) == want, "every planted cell is the original, byte for byte (old dict save)")
	assert_eq(want.size(), legacy.cells.size())
	assert_true(from_old.persist_sparse() == JSON.parse_string(JSON.stringify(legacy)), "base behaviour kept for dict saves")
	# Round trip: the packed save of the loaded garden decodes to the same cells, and a second
	# generation is identical to the first.
	var again := from_new.persist_packed()
	assert_true(Garden.decode_cells(JSON.parse_string(JSON.stringify(again))) == Garden.decode_cells(JSON.parse_string(JSON.stringify(packed))), "decoded cells identical after a round trip")
	var third := _yard(again).garden.persist_packed()
	assert_true(JSON.stringify(third) == JSON.stringify(again), "packed -> load -> packed is byte-exact")
	assert_true(_slots_of(_yard(again).garden) == want)


func test_unreached_and_three_column_cells_carry_through_the_packed_format() -> void:
	var g := _grown(58)
	var legacy := g.persist_sparse()
	var c1: Array = legacy.cells.values()[0]
	legacy.cells["3"] = c1.duplicate()  # water: never made, kept in _saved_cells
	legacy.cells["2"] = c1.slice(0, 3)  # an old three-column cell (dirty, so never made either)
	var k0: String = legacy.cells.keys()[0]
	legacy.cells[k0] = c1.slice(0, 3)
	var from_old := _yard(legacy).garden
	var packed := from_old.persist_packed()
	var from_new := _yard(packed).garden
	assert_true(_sorted(from_new._saved_cells.keys()) == _sorted(from_old._saved_cells.keys()), "unreached cells kept")
	assert_true(from_new._saved_cells.has(3))
	var a: Dictionary = Garden.decode_cells(JSON.parse_string(JSON.stringify(from_old.persist_sparse())))
	var b: Dictionary = Garden.decode_cells(JSON.parse_string(JSON.stringify(from_new.persist_packed())))
	assert_true(_sorted(a.keys()) == _sorted(b.keys()), "same cells")
	for h: Variant in a:
		assert_eq(Garden._species_ints(a[h][0]), b[h][0], "species %s" % h)
		assert_eq(a[h][1], b[h][1])
		assert_eq((a[h][2] as PackedFloat32Array).to_byte_array(), (b[h][2] as PackedFloat32Array).to_byte_array())
		var pa: PackedFloat32Array = a[h][3] if (a[h] as Array).size() > 3 else PackedFloat32Array()
		pa.resize((b[h][3] as PackedFloat32Array).size())  # a missing column loads as 0.0, as it did
		assert_eq(pa.to_byte_array(), (b[h][3] as PackedFloat32Array).to_byte_array())
	# and the packed save of an old save loads into what the old save loads into, again
	assert_true(_slots_of(from_new) == _slots_of(from_old))


func _sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b


func test_damaged_packed_garden_loads_empty_without_error() -> void:
	var packed := _grown(59).persist_packed()
	var bad: Dictionary = JSON.parse_string(JSON.stringify(packed))
	bad["water"] = [8, "zAAAA"]
	assert_eq(Garden.decode_cells(bad), {})
	bad = JSON.parse_string(JSON.stringify(packed))
	bad.erase("tab")
	assert_eq(Garden.decode_cells(bad), {})
	var old_reader: Dictionary = JSON.parse_string(JSON.stringify(packed))
	old_reader.erase("fmt")  # what a build from before the format sees: only "cells"
	assert_eq(Garden.decode_cells(old_reader), {}, "an older build loads no plants and does not fail")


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
			GardenSaveJob.finish(d, jobs)
			box[0] = SaveManager.write_dict(path, d) if path != "" else true
		else:
			for j: GardenSaveJob in jobs:
				j.build()
			box[0] = true, false, "x027")
	var overlapped := 0
	for i: int in 200:  # change the game as fast as the main thread can while the worker runs
		if WorkerThreadPool.is_task_completed(task):
			break
		meanwhile.call()
		overlapped += 1
	WorkerThreadPool.wait_for_task_completion(task)
	assert_true(box[0], "the worker finished (and wrote the file)")
	return overlapped


func test_worker_packed_garden_is_byte_identical_to_persist_packed_of_its_frame(seed_v: int = use_parameters([55, 56, 57])) -> void:
	var w := _yard(null, true)
	var g := w.garden
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var compared := 0
	var overlapped := 0
	for round: int in 40:
		_churn(g, rng, rng.randi_range(0, 12), round % 3 != 2)
		var job := GardenSaveJob.take(g, GameState.world)
		var ref := g.persist_packed()  # base, the same frame
		var ref_text := JSON.stringify(ref)
		overlapped += _build_while([job], null, "", func() -> void: _churn(g, rng, 6))
		assert_eq(JSON.stringify(job.result), ref_text, "seed %d round %d: the worker's garden is byte-identical to base's of its frame" % [seed_v, round])
		compared += Garden.decode_cells(ref).size()
	assert_gt(compared, 1000, "enough cells compared (%d)" % compared)
	assert_gt(overlapped, 0, "the main thread changed the garden while workers built (%d changes)" % overlapped)
	gut.p("[x027] seed %d: %d cell compares, %d main-thread changes during builds" % [seed_v, compared, overlapped])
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
	assert(int(gd.get("fmt", 1)) == Garden.PACKED_FMT)
	var cells: Dictionary = Garden.decode_cells(gd)
	for k: Variant in cells:
		var sp: PackedInt32Array = cells[k][0]
		var st: PackedByteArray = cells[k][1]
		for i: int in sp.size():
			if sp[i] >= 0 and st[i] == 4:
				n += 1
	return n


static func _bloom_stat(d: Dictionary) -> int:
	return int(d.stats.get("plants_bloomed", 0))


## The game's auto-grown garden (AutoGrow on, as shipped), every plant at stage 3, unbloomed.
func _blooming_garden() -> Garden:
	var g := _yard(null, true).garden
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
	GameState.world["garden"] = g.persist_packed()


## The patched SaveManager.save_game(true, true) gather, step by step: persist_save puts the
## shell in the hub dict, to_dict copies it, the worker builds and splices. The reference is
## base's save of the same frame (persist_packed + to_dict, nothing runs in between).
func _commit(g: Garden) -> Array:
	var job := GardenSaveJob.take(g, GameState.world)
	GameState.world["garden"] = job.shell
	var d := GameState.to_dict()
	var refg := g.persist_packed()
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
	(c0[0] as GardenSaveJob).land()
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
		var job: GardenSaveJob = c[0]
		var d: Dictionary = c[1]
		var ref: Dictionary = c[2]
		var money_at: float = ledger.money
		var ref_text := JSON.stringify(ref)
		var path := DIR.path_join("r%d.save" % round)
		overlapped += _build_while([job], d, path, pay)
		job.land()  # SaveManager.finish_write on the landing frame
		assert_eq(JSON.stringify(d), ref_text, "round %d: the save is byte-identical to the sync (X003) save's of its frame" % round)
		var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		var bytes := f.get_buffer(f.get_length())
		f = null
		if bytes == ref_text.to_utf8_buffer():
			file_same += 1
		var back: Dictionary = SaveManager.read_dict(path)
		assert_false(bytes.get_string_from_utf8().contains(GardenSaveJob.MARK), "round %d: no placeholder in the file" % round)
		assert_eq(_bloom_stat(back) - _bloomed(back), bloom0, "round %d: every bloom counted once (stat %d, bloomed %d)" % [round, _bloom_stat(back), _bloomed(back)])
		assert_almost_eq(_wallet(back), wallet0 + money_at, 0.01, "round %d: every payment before the snapshot, none after" % round)
		assert_true(is_same(GameState.world.garden, job.result), "round %d: the hub dict has the real garden back" % round)
		assert_eq(JSON.stringify(GameState.world.garden), JSON.stringify(c[3]), "round %d: and it is persist_packed() of that frame" % round)
	assert_eq(file_same, 42, "every file's bytes equal the sync (X003) save of the same frame")
	assert_gt(ledger.blooms, 20, "blooms happened (%d)" % ledger.blooms)
	assert_gt(overlapped, 20, "payments and blooms landed while the worker built (%d)" % overlapped)
	GameState.world["garden"] = g.persist_packed()  # what the next save's persist_save does
	var now := GameState.to_dict()
	assert_eq(_bloom_stat(now) - _bloomed(now), bloom0, "the live game still balances")
	gut.p("[x027] 42 commits, %d files byte-identical, %d blooms, money %.2f, %d payments/blooms during worker builds" % [file_same, ledger.blooms, float(ledger.money), overlapped])
	g.free()


func test_a_naive_split_snapshot_loses_or_doubles_but_the_job_does_not() -> void:
	var g := _blooming_garden()
	_hub_setup(g)
	var good := GameState.to_dict()
	var inv0: int = _bloom_stat(good) - _bloomed(good)
	# O055's counterexample: stats first, garden a frame later (two blooms in between)
	var stats_frame := GameState.to_dict()
	_bloom(g, 2)
	GameState.world["garden"] = g.persist_packed()
	var split := GameState.to_dict()
	split["stats"] = stats_frame.stats
	assert_eq(_bloom_stat(split) - _bloomed(split), inv0 - 2, "split (ledger, then garden): two blooms counted again after load")
	var garden_frame: Dictionary = g.persist_packed()
	_bloom(g, 2)
	var split2 := GameState.to_dict()
	split2.orbit.hub_worlds["0"]["garden"] = garden_frame
	assert_eq(_bloom_stat(split2) - _bloomed(split2), inv0 + 2, "split (garden, then ledger): two blooms counted twice")
	# The job: snapshot and to_dict in one frame, two blooms before the worker builds, two during.
	GameState.world["garden"] = g.persist_packed()
	var now := GameState.to_dict()
	var inv1: int = _bloom_stat(now) - _bloomed(now)
	var c := _commit(g)
	_bloom(g, 2)
	_build_while([c[0]], c[1], "", func() -> void: _bloom(g, 1))
	(c[0] as GardenSaveJob).land()
	assert_eq(_bloom_stat(c[1]) - _bloomed(c[1]), inv1, "the job: consistent")
	g.free()


func test_the_worker_needs_no_node() -> void:
	var w := _yard(null, true)
	var g := w.garden
	var rng := RandomNumberGenerator.new()
	rng.seed = 4005
	for i: int in 8:
		_churn(g, rng, 6)
	var job := GardenSaveJob.take(g, GameState.world)
	var ref := JSON.stringify(g.persist_packed())
	g.free()  # the Garden node is gone before the worker starts
	w.garden = null
	_build_while([job], null, "", func() -> void: pass)
	assert_eq(JSON.stringify(job.result), ref, "built from the job's own copies only")
	var g2 := _yard(null, true).garden
	var old := {"cells": {"1": ["a"]}}
	GameState.world["garden"] = old
	var j2 := GardenSaveJob.take(g2, GameState.world)
	GameState.world["garden"] = j2.shell
	old = {}
	assert_not_null(j2._old, "the job holds the previous save's garden until it builds")
	j2.build()
	j2.land()
	assert_null(j2._old, "the previous save's garden is let go on the worker")
	assert_false((GameState.world.garden as Dictionary).has(GardenSaveJob.MARK))
	g2.free()
