extends GutTest
## Ten positions per cell keep the soil target exact. Keep the real
## neighbourhood, slot arrays, growth, crew steps and both save writers.


class Probe extends Garden:
	var visited: Array = []
	var surveys := 0
	var searches := 0
	var blocked := false

	func _make_slots(hid: int) -> void:
		var ids := PackedInt32Array()
		for i: int in 10:
			ids.append(slot_pos.size())
			slot_pos.append(world.field.hex_center(hid))
			slot_hex.append(hid)
			slot_species.append(-1)
			slot_stage.append(0)
			slot_progress.append(0.0)
			slot_water.append(0.0)
			slot_yaw.append(0.0)
		hex_slots[hid] = ids

	func _update_inst(_s: int) -> void:
		pass

	func _towns() -> Array:
		surveys += 1
		return []

	func plantable(s: int) -> bool:
		return not blocked and super(s)

	func _find_picks() -> void:
		searches += 1
		super()

	func _sow_batch(ids: Array, dt: float, gaps: PackedInt32Array = PackedInt32Array()) -> void:
		visited.append_array(ids)
		super(ids, dt, gaps)


## Reference pass. Walk every tracked cell in order, even the full ones.
## Use a shrinking queue for the unspent part of the interval.
class Sweep extends Probe:
	var left: Array = []
	var seconds := 0.0
	var elapsed := 0.0

	func _rest(_h: int, _on: bool) -> void:
		pass

	func _growing_spans(_auto: bool) -> PackedInt32Array:
		if slot_species.is_empty():
			return PackedInt32Array()
		return PackedInt32Array([0, slot_species.size()])

	func _roll(ids: Array, dt: float) -> void:
		var field: SphereField = world.field
		var research := maxf(0.1, Economy.stat("plant_growth"))
		var sow := float(AutoGrow.cfg()["sow_s"])
		for h: int in ids:
			if not field.is_clean(h) or field.is_water(h) or field.hex_hub[h] != 0:
				continue
			var speed := AutoGrow.rate(field, h)
			auto_rate[h] = speed
			if randf() < dt * speed * research / sow:
				sow_auto(h, float(AutoGrow.cfg()["max_fill"]))

	func _auto_step(delta: float) -> void:
		if delta <= 0.0:
			return
		var tick := float(AutoGrow.cfg()["tick_s"])
		if not left.is_empty():
			var count := left.size() if elapsed + delta >= tick else floori(left.size() * delta / (tick - elapsed))
			_roll(left.slice(0, count), seconds)
			left = left.slice(count)
		elapsed += delta
		if elapsed >= tick:
			seconds = elapsed
			elapsed = 0.0
			var ids: Array = world.hex_levels.levels.keys()
			if ids.size() >= SPREAD_FROM and delta < tick:
				left = ids
			else:
				_roll(ids, seconds)


class Yard extends Node:
	var field: SphereField
	var planet: PlanetData
	var garden: Probe
	var view: Node
	var hex_levels: HexLevels

	func set_life(_hid: int, _life: float) -> void:
		pass


var _old: Array


func before_each() -> void:
	_old = [GameState.world, GameState.orbit, GameState.stats, AutoGrow.force, PlanetCfg.current, GameState.currencies, GameState.flags]
	GameState.world = {}
	GameState.orbit = {}
	GameState.stats = {}
	GameState.currencies = {}
	GameState.flags = {}
	AutoGrow.force = 1
	PlanetCfg.current = "verdance"


func after_each() -> void:
	GameState.world = _old[0]
	GameState.orbit = _old[1]
	GameState.stats = _old[2]
	AutoGrow.force = _old[3]
	PlanetCfg.current = _old[4]
	GameState.currencies = _old[5]
	GameState.flags = _old[6]


func _yard(count: int = 1, reference: bool = false) -> Yard:
	var w: Yard = autofree(Yard.new())
	w.view = w
	var grid := SphereGrid.for_hex_size(3)
	var cells := SphereCells.new(grid.cell_count())
	for h: int in maxi(count, 1):
		cells.set_junk(h, 0.0)
	w.field = SphereField.new(grid, SphereTerrain.new(grid), cells)
	w.planet = PlanetData.new(4471, 3)
	w.planet.state = cells.state.duplicate()
	w.planet.junk = cells.junk.duplicate()
	w.garden = autofree(Sweep.new() if reference else Probe.new())
	w.garden.world = w
	w.garden.sparse = true
	w.garden.setup()
	w.hex_levels = autofree(HexLevels.new())
	w.hex_levels.world = w
	w.hex_levels.sparse = true
	w.hex_levels.celebrate = false
	w.hex_levels.setup()
	for h: int in count:
		w.hex_levels.track(h)
	return w


func _fill(g: Probe, h: int, stage: int = 4) -> void:
	g.ensure_hex(h)
	var ids: PackedInt32Array = g.hex_slots[h]
	for k: int in ceili(float(AutoGrow.cfg()["max_fill"]) * ids.size()):
		var s := ids[k]
		g.slot_species[s] = 0
		g.slot_water[s] = Garden.AUTO_WATER
		g.slot_stage[s] = stage
	g._recount(h)


func test_full_cells_cost_no_soil_or_sowing_visits() -> void:
	var g := _yard(320).garden
	for h: int in 320:
		_fill(g, h)
	g.surveys = 0
	for frame: int in 48:
		g._process(0.125)
	assert_true(g._growing_spans(true).is_empty())
	assert_true(g.visited.is_empty())
	assert_eq(g.surveys, 0)
	assert_eq(g.planted_slots().size(), 320 * 9)


func test_picking_a_plant_resumes_that_cell_at_the_next_roll() -> void:
	var g := _yard(3).garden
	for h: int in 3:
		_fill(g, h)
	var s: int = g.hex_slots[1][0]
	g.slot_species[s] = -1
	g._auto_step(0.0)
	assert_true(g.visited.is_empty())
	g._auto_step(500.0)
	assert_eq(g.visited, [1])
	assert_eq(g.planted_slots().size(), 27)
	assert_eq(GameState.stats.get("plants_sprouted", 0.0), 1.0)
	assert_true(g._growing.has(1))


func test_only_direct_edits_search_the_existing_plants() -> void:
	var g := _yard(320).garden
	_fill(g, 0)
	g._auto_step(500.0)  # append and sow the next 319 cells
	assert_eq(g._plants, g.slot_species)
	g._auto_step(500.0)  # sow into existing slots
	assert_gt(g.tend_sow(1, 0.6), 0)
	var bed := g.add_bed(PackedVector3Array([g.slot_pos[0]]))
	assert_true(g.plant(bed[0]))
	assert_eq(g._plants, g.slot_species)
	g._auto_step(500.0)
	assert_eq(g.searches, 0)
	var s: int = g.hex_slots[0][0]
	g.slot_species[s] = -1
	g.visited.clear()
	g._auto_step(500.0)
	assert_has(g.visited, 0)
	assert_eq(g.searches, 1)
	assert_eq(g._plants, g.slot_species)
	g._auto_step(500.0)
	assert_eq(g.searches, 1)


func test_dirt_and_a_new_clean_neighbour_refresh_the_rate() -> void:
	var w := _yard()
	var g := w.garden
	_fill(g, 0)
	g._auto_step(2.0)
	var f := w.field
	var alone := AutoGrow.rate(f, 0)
	var n := f.grid.neighbors(0)[0]
	f.hex_clean[n] = 1
	w.hex_levels.track_away(PackedInt32Array([n]))
	g._auto_step(2.0)
	assert_has(g.visited, 0)
	assert_gt(float(g.auto_rate[0]), alone)
	for near: int in f.grid.neighbors(0):
		f.hex_clean[near] = 1
	g._auto_step(2.0)
	assert_true(g.ringed.has(0))
	f.hex_clean[n] = 0
	g._auto_step(2.0)
	assert_false(g.ringed.has(0))
	assert_eq(g.auto_rate[0], AutoGrow.rate(f, 0))
	g.visited.clear()
	f.hex_clean[0] = 0
	g._auto_step(500.0)
	assert_has(g.visited, 0)
	f.hex_clean[0] = 1
	g._auto_step(2.0)
	g.visited.clear()
	g._auto_step(2.0)
	assert_does_not_have(g.visited, 0)


func test_a_new_hub_and_water_take_no_rolls_until_land_returns() -> void:
	var w := _yard(3)
	var g := w.garden
	for h: int in 3:
		_fill(g, h)
	w.field.hex_hub[1] = 1
	w.field.hex_water[2] = 1
	seed(1807)
	randf()  # the turn of cell zero
	var next := randi()
	seed(1807)
	g._auto_step(500.0)
	assert_eq(randi(), next)
	w.field.hex_hub[1] = 0
	w.field.hex_water[2] = 0
	g.visited.clear()
	g._auto_step(2.0)
	assert_has(g.visited, 1)
	assert_has(g.visited, 2)
	g.visited.clear()
	g._auto_step(2.0)
	assert_true(g.visited.is_empty())


func test_blooms_dry_on_load_and_the_crews_last_plant() -> void:
	var g := _yard().garden
	_fill(g, 0, 3)
	g._process(0.5)
	assert_true(g._growing.has(0), "soil filled before its flowers opened")
	g.tend_water(0, 0, 1)
	assert_false(g._growing.has(0))
	var s: int = g.hex_slots[0][0]
	g.slot_water[s] = 0.0
	GameState.world = {"garden": g.persist()}
	var back := _yard().garden
	back._process(0.5)
	assert_eq(back.slot_water[s], Garden.AUTO_WATER)
	assert_true(back._growing_spans(true).is_empty())
	assert_eq(back.tend_sow(0, 1.0), 1)
	assert_true(back._growing.has(0))
	back.tend_water(0, 0, 1, 3)
	back._auto_step(500.0)
	assert_true(back.visited.is_empty())


func test_unconfirmed_soil_retries_but_a_paved_cell_rests() -> void:
	var g := _yard().garden
	g.blocked = true
	g._auto_step(500.0)
	g.blocked = false
	g._auto_step(500.0)
	assert_eq(g.planted_slots().size(), 1)
	var paved := _yard().garden
	paved.keep_off = func(_p: Vector3) -> bool: return true
	paved._auto_step(500.0)
	paved._auto_step(500.0)
	assert_eq(paved.visited, [0])
	assert_true(paved.planted_slots().is_empty())


func test_hand_planting_still_waits_for_water() -> void:
	AutoGrow.force = 0
	var g := _yard().garden
	g.ensure_hex(0)
	assert_true(g.plant(0))
	g._process(2.0)
	assert_eq(g.slot_progress[0], 0.0)
	g.water(0, 10.0)
	g._process(0.5)
	assert_gt(g.slot_progress[0], 0.0)
	assert_lt(g.slot_water[0], 10.0)
	assert_true(g.visited.is_empty())


func test_an_already_paid_zero_level_hex_still_gets_its_first_turn() -> void:
	var raw := PackedByteArray()
	raw.resize(SphereGrid.for_hex_size(3).cell_count())
	GameState.orbit = {"hex_levels": {"levels": Marshalls.raw_to_base64(raw)}, "hexes_paid": {"0": true}}
	var w := _yard(0)
	assert_eq(w.hex_levels.level_of(0), 0)
	w.garden._auto_step(500.0)
	assert_eq(w.garden.planted_slots().size(), 1)


func test_a_removed_resting_cell_spends_no_roll_in_a_saved_remainder() -> void:
	var w := _yard(3)
	var g := w.garden
	for h: int in 3:
		_fill(g, h)
	var ids := [0, 1, 2]
	g._sow_range(ids, 0, 1, 2.0, w.hex_levels)
	# Simulate the old tracker being replaced after the first position.
	# Only cell two survives in the unspent part of the saved order.
	w.hex_levels.levels = {0: 1, 2: 1, 3: 1}
	seed(6024)
	randf()
	var next := randi()
	seed(6024)
	g._sow_range(ids, 1, 3, 2.0, w.hex_levels)
	assert_eq(randi(), next)
	assert_true(g.visited.is_empty())


func test_an_unfinished_pass_keeps_its_exact_place_in_both_saves() -> void:
	var g := _yard(320).garden
	for h: int in range(0, 320, 2):
		_fill(g, h)
	g._auto_step(1.0)
	g._auto_step(1.0)
	g._auto_step(0.5)
	var saved := g.persist()
	assert_eq(saved.sowing.cells, range(80, 320))
	assert_eq(saved.sowing.elapsed, 0.5)
	assert_eq(saved.sowing.dt, 2.0)
	assert_eq(GardenSaveJob.take(g, {}).build(), saved)
	GameState.world = {"garden": JSON.parse_string(JSON.stringify(saved))}
	var back := _yard(320).garden
	assert_eq(back.persist().sowing, saved.sowing)
	back._auto_step(1.5)
	assert_eq(back.visited, range(81, 320, 2))
	assert_eq(saved.sowing.cells, range(80, 320))


func _season(w: Yard) -> Array:
	var g := w.garden
	GameState.stats = {}
	for h: int in range(0, 320, 3):
		_fill(g, h)
	seed(11807)
	var snapshots := []
	for dt: float in [1.0, 1.0, 0.125, 0.0, 0.375, 0.75, 1.5, 2.25, 4.0, 80.0, 0.5, 3.5]:
		g.rain_mult = 2.0 if dt == 0.75 else 1.0
		g._process(dt)
		snapshots.append([g.slot_hex.duplicate(), g.slot_species.duplicate(), g.slot_stage.duplicate(),
			g.slot_progress.duplicate(), g.slot_water.duplicate(), GameState.stats.duplicate(), randi()])
	return snapshots


func test_same_plants_at_the_same_times_as_the_full_sweep() -> void:
	var baseline := _season(_yard(320, true))
	var paced := _season(_yard(320))
	for i: int in baseline.size():
		assert_true(paced[i] == baseline[i], "slot order, species, growth, water, rewards and next draw at step %d" % i)
