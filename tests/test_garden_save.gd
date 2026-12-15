extends GutTest
## Sparse garden snapshots must survive new growth while a previous save is writing.

class QuietGarden extends Garden:
	func on_paving(_s: int) -> bool:
		return false

	func _update_inst(_s: int) -> void:
		pass

class SurveyGarden extends Garden:
	var town: VerdanceSite
	var surveys := 0
	var checks := 0

	func _towns() -> Array:
		surveys += 1
		return [[town, Transform3D.IDENTITY]] if town else []

	func plantable(s: int) -> bool:
		checks += 1
		return super(s)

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
	_saved = [GameState.world, GameState.orbit, GameState.stats, AutoGrow.force]
	GameState.world = {}
	GameState.orbit = {}
	GameState.stats = {}
	AutoGrow.force = 1


func after_each() -> void:
	GameState.world = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	AutoGrow.force = _saved[3]


func _yard(large: bool = false) -> Yard:
	var w: Yard = autofree(Yard.new())
	w.view = w
	var grid := SphereGrid.for_hex_size(3)
	var cells := SphereCells.new(grid.cell_count())
	cells.set_junk(0, 0.0)
	cells.set_junk(1, 0.0)
	cells.set_state(3, PlanetData.State.WATER)
	if large:
		cells.set_junk(2, 1.0)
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
	if large:
		w.hex_levels.levels.clear()
		for id: int in range(4, 324):
			w.hex_levels.levels[id] = 1
	return w


func test_two_planting_passes_keep_the_same_rolls_and_slots(fps: int = use_parameters([13, 60])) -> void:
	var immediate := _yard(true).garden
	var paced := _yard(true).garden
	seed(7832)
	for tick: int in 2:
		immediate._auto_step(2.0)
	var next := randi()
	seed(7832)
	paced._auto_step(1.0)
	paced._auto_step(1.0)
	for tick: int in 2:
		for i: int in 2 * fps:
			paced._auto_step(2.0 - paced._auto_t if i == 2 * fps - 1 else 1.0 / fps)
	assert_eq(randi(), next, "the same opportunities consume the same random draws")
	assert_eq(paced.auto_rate.size(), 320)
	assert_eq(paced.slot_hex, immediate.slot_hex)
	assert_eq(paced.persist().cells, immediate.persist().cells)


func test_departure_mid_pass_preserves_pending_cells_without_growth_while_away() -> void:
	var g := _yard(true).garden
	seed(326)
	g._auto_step(1.0)
	g._auto_step(1.0)
	g._auto_step(0.5)
	var abroad := g.persist()
	var planted := g.planted_slots().size()
	assert_gt(planted, 0)
	assert_eq(g.auto_rate.size(), 80)
	assert_eq(abroad.sowing.cells.size(), 240)
	g._auto_step(0.0)
	assert_eq(g.persist(), abroad, "paused")
	g._auto_step(0.5)
	assert_eq(abroad.sowing.cells.size(), 240, "the snapshot is independent")
	var other := _yard().garden
	assert_false(other.persist().has("sowing"), "a different world has its own garden")
	GameState.world = {"garden": JSON.parse_string(JSON.stringify(abroad))}
	var back := _yard(true).garden
	assert_eq(back.persist().sowing.cells, abroad.sowing.cells)
	assert_eq(back.planted_slots().size(), planted)
	var sl := back.planted_slots()[0]
	back.rain_mult = 2.0
	back._process(0.5)
	var wet := back.slot_progress[sl]
	back.rain_mult = 1.0
	back._process(0.5)
	assert_gt(wet, 0.0)
	assert_almost_eq(wet, 2.0 * (back.slot_progress[sl] - wet), 0.00001, "rain still doubles growth")
	back._auto_step(0.5)
	assert_eq(back.auto_rate.keys(), abroad.sowing.cells, "only the unfinished cells took a turn")


func test_only_tracked_clean_land_resumes_a_saved_planting_pass() -> void:
	var state := {"elapsed": 1.0, "dt": 2.0, "cells": [4, 4, 3, 2, 0, "8", 5.5, -1, 999999, null]}
	GameState.world = {"garden": {"sowing": state}}
	var g := _yard(true).garden
	assert_eq(g.persist().sowing.cells, [4, 0], "a repeated ID can receive only one roll")
	g._auto_step(1.0)
	assert_eq(g.auto_rate.keys(), [4], "no water, debris, unknown cells or duplicates")
	state["dt"] = "tomorrow"
	assert_false(_yard(true).garden.persist().has("sowing"))
	state["dt"] = 1e6
	assert_false(_yard(true).garden.persist().has("sowing"))


func test_auto_sowing_shares_the_town_survey_and_only_remembers_confirmed_ground() -> void:
	var w := _yard()
	var g: SurveyGarden = autofree(SurveyGarden.new())
	g.world = w
	g.sparse = true
	w.garden = g
	g.setup()
	g.ensure_hex(0)
	g.ensure_hex(1)
	var ids: PackedInt32Array = g.hex_slots[0]
	for s: int in ids:
		g.slot_pos[s] = Vector3.ZERO
	assert_eq(g.soil_count(0), ids.size(), "before a town is streamed the site looks like open land")
	g.town = autofree(VerdanceSite.new())
	g.town.layout = CityLayout.new(4471, 140.0, true)
	g.surveys = 0
	w.hex_levels.levels = {0: 1, 1: 1}
	g._auto_step(500.0)
	assert_eq(g.surveys, 1, "the full planting pass uses one survey")
	assert_null(g._soil_towns)
	assert_eq(g.soil_count(0), 0, "the loaded landing pad stays bare")
	assert_gt(g.soil_count(1), 0)
	var checked := g.checks
	assert_eq(g.soil_count(0), 0)
	assert_gt(g.soil_count(1), 0)
	assert_eq(g.checks, checked, "later growth samples reuse the same surveyed slots")


func test_each_slot_column_and_raised_bed_remain_independent_on_repeat_saves() -> void:
	var g := _yard().garden
	g.ensure_hex(0)
	var bed := g.add_bed(PackedVector3Array([g.slot_pos[0]]))[0]
	g.ensure_hex(1)
	g.ensure_hex(2)
	var sl: int = g.hex_slots[1][0]
	g.slot_species[sl] = 0
	g.slot_species[bed] = 1
	g.slot_water[bed] = 6.5
	var first := g.persist()
	assert_eq(first.cells.keys(), ["1"], "empty cells and beds stay out of the planted list")
	assert_eq(first.beds, [[2, 0, 6.5]])
	var next := g.persist()
	next.cells["1"][0] = ""
	assert_eq(g.persist(), first, "an earlier snapshot cannot edit the next one")
	g.slot_species[sl] = 1
	assert_eq(Marshalls.base64_to_raw(g.persist().cells["1"][0])[0], 2)
	g.slot_stage[sl] = 2
	assert_eq(Marshalls.base64_to_raw(g.persist().cells["1"][1])[0], 2)
	g.slot_water[sl] = 15.125
	assert_eq(Marshalls.base64_to_raw(g.persist().cells["1"][2]).to_float32_array()[0], 15.125)
	g.slot_progress[sl] = 0.125
	var latest := g.persist()
	assert_eq(Marshalls.base64_to_raw(latest.cells["1"][3]).to_float32_array()[0], 0.125)
	g.slot_species[sl] = -1
	assert_true(g.persist().cells.is_empty())
	# An old three-column cell loads with no partial growth. A cell whose
	# slots cannot be materialized still needs to survive the next save.
	latest.cells["1"].pop_back()
	latest.cells["3"] = first.cells["1"].duplicate()
	GameState.world = {"garden": latest}
	var loaded := _yard().garden
	var saved := loaded.persist()
	assert_eq(saved.cells["3"], latest.cells["3"])
	assert_eq(saved.beds, first.beds)
	assert_eq(saved.cells["1"].slice(0, 3), latest.cells["1"])
	assert_eq(Marshalls.base64_to_raw(saved.cells["1"][3]).to_float32_array()[0], 0.0)


func test_saved_slot_order_matches_original_seeded_grid_walk() -> void:
	var w := _yard()
	var f := w.field
	var g := w.garden
	var spacing: float = g.cfg.get("slot_spacing", 2.3)
	var r := ceili(f.hex_size / spacing) + 1
	var positions := PackedVector3Array()
	var yaws := PackedFloat32Array()
	# Save columns index into the grid walk's accepted candidates. Even
	# one changed decision consumes a different number of random draws.
	for hid: int in [0, 5, 12, 55, 508]:
		g.ensure_hex(hid)
		var ctr := f.grid.centers[hid]
		var fr := SphereGrid.frame(ctr)
		var rng := RandomNumberGenerator.new()
		rng.seed = f.seed_value * 31 + hid
		for x: int in range(-r, r + 1):
			for z: int in range(-r, r + 1):
				var lx := x * spacing + rng.randf_range(-0.5, 0.5)
				var lz := z * spacing + rng.randf_range(-0.5, 0.5)
				var d := (ctr + (fr.x * lx + fr.z * lz) / f.grid.radius_m).normalized()
				if f.grid.cell_at(d) == hid:
					positions.append(f.terrain.ground(d))
					yaws.append(rng.randf() * TAU)
	assert_eq(g.slot_pos, positions)
	assert_eq(g.slot_yaw, yaws)


func test_budgeted_restore_gives_the_loader_frames_between_complete_cells() -> void:
	var w := _yard()
	var g := w.garden
	for h: int in [1, 4, 0, 9, 37, 63]:
		g.ensure_hex(h)
		var slot: int = g.hex_slots[h][0]
		g.slot_species[slot] = h % 3
		g.slot_stage[slot] = h % 4
		g.slot_water[slot] = 2.75
		g.slot_progress[slot] = 0.375
	var saved := g.persist()
	saved["beds"] = [[2, 1, 5.4]]
	GameState.world = {"garden": saved}
	var restored: Garden = autofree(QuietGarden.new())
	restored.world = w
	restored.sparse = true
	var partial := []
	get_tree().process_frame.connect(func() -> void: partial.append(restored.persist()), CONNECT_ONE_SHOT)
	var budget := BuildBudget.begin_play(get_tree(), 1)
	BuildBudget.span(0.65, 0.7)
	await restored.setup(true)
	BuildBudget.end()
	assert_gt(budget.frames, 1)
	assert_almost_eq(budget.progress(), 0.7, 0.0001)
	assert_eq(partial, [saved], "a snapshot between batches includes the waiting cells and beds")
	assert_eq(restored.slot_hex, g.slot_hex)
	assert_eq(restored.slot_pos, g.slot_pos)
	assert_eq(restored.slot_yaw, g.slot_yaw)
	assert_eq(restored.persist(), saved)


func test_background_write_resumes_auto_growth_and_each_cells_own_sample_history() -> void:
	var w := _yard()
	var g := w.garden
	var hl := w.hex_levels
	hl.track_away(PackedInt32Array([0, 1]))
	var roll := func() -> float: return 0.0
	assert_eq(AutoGrow.sow_step(g, hl.levels.keys(), 2.0, roll), 2)
	var sl := g.planted_slots()[0]
	g.slot_progress[sl] = 0.25
	hl._push(0, 0)
	hl._push(1, 0)
	hl._push(1, 0)
	var first := {"garden": g.persist(), "levels": hl.persist()}
	var expected := first.duplicate(true)
	var path := "user://garden_save_%s.save" % get_instance_id()
	var written := []
	var task := WorkerThreadPool.add_task(func() -> void:
		written.append(SaveManager.write_dict(path, first)))
	g._process(0.5)
	hl._push(0, 100)
	var later := {"garden": g.persist(), "levels": hl.persist()}
	WorkerThreadPool.wait_for_task_completion(task)
	assert_true(written[0])
	var disk := SaveManager.read_dict(path)
	DirAccess.remove_absolute(path)
	assert_eq(first, expected)
	assert_eq(disk, JSON.parse_string(JSON.stringify(expected)))
	assert_ne(later.garden, first.garden)
	assert_ne(_ring(later.levels, "0"), _ring(first.levels, "0"))
	assert_eq(_ring(later.levels, "1"), _ring(first.levels, "1"))
	GameState.world = {"garden": disk.garden}
	GameState.orbit = {"hex_levels": disk.levels}
	var restored := _yard()
	assert_eq(restored.garden.persist(), first.garden)
	assert_eq(restored.hex_levels.persist(), first.levels)
	assert_eq(restored.hex_levels._ring_i[0], 1)
	assert_eq(restored.hex_levels._ring_i[1], 2)
	restored.garden._process(0.5)
	assert_gt(restored.garden.slot_progress[sl], 0.25)
	assert_eq(AutoGrow.sow_step(restored.garden, restored.hex_levels.levels.keys(), 2.0, roll), 2)
	assert_eq(restored.garden.planted_slots().size(), 4)
	restored.hex_levels._push(0, 100)
	assert_eq(restored.hex_levels.persist(), later.levels)


## A cell's saved ring as [samples, cursor, count]: the samples are shared in ring_bufs, the cell
## names them by index ([perf] HexLevels.persist).
func _ring(levels: Dictionary, cell: String) -> Array:
	var e: Array = levels.rings[cell]
	return [levels.ring_bufs[int(e[0])], e[1], e[2]]
