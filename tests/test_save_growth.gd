extends GutTest
## What a save and a long session keep for every hex that is finished must stay small: a planet has up to
## 590,000 of them. (tools/soak measures it on real saves.)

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


func _yard() -> Yard:
	var w: Yard = autofree(Yard.new())
	w.view = w
	var grid := SphereGrid.for_hex_size(3)
	var cells := SphereCells.new(grid.cell_count())
	cells.set_junk(0, 0.0)
	cells.set_junk(1, 0.0)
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
	return w


## Every spot of the hex in full bloom, the hex Thriving for longer than its window.
func _finish(w: Yard, hid: int) -> void:
	w.garden.ensure_hex(hid)
	for s: int in w.garden.hex_slots[hid]:
		w.garden.slot_species[s] = s % 5
		w.garden.slot_stage[s] = 4
		w.garden.slot_water[s] = Garden.AUTO_WATER
	w.garden._recount(hid)
	w.hex_levels.levels[hid] = 5
	for i: int in w.hex_levels._window + 3:
		w.hex_levels._push(hid, 100)


## The save as it comes back from the disk.
func _reload(w: Yard) -> Yard:
	var d: Dictionary = JSON.parse_string(JSON.stringify({"garden": w.garden.persist(), "levels": w.hex_levels.persist()}))
	GameState.world = {"garden": d.garden}
	GameState.orbit = {"hex_levels": d.levels}
	return _yard()


func test_a_finished_hex_takes_little_room_and_comes_back_whole() -> void:
	var w := _yard()
	_finish(w, 0)
	w.hex_levels.levels[1] = 3
	w.hex_levels._push(1, 100)
	assert_eq(w.hex_levels.persist().rings.keys(), ["1"], "the finished hex's history says nothing: only the other is written")
	var cell: Array = w.garden.persist().cells["0"]
	var spots: int = w.garden.hex_slots[0].size()
	assert_lt(JSON.stringify(cell).length(), spots * 3 + 30, "a kind and a stage for each spot (%d), no more" % spots)
	var back := _reload(w)
	assert_eq(back.garden.slot_species, w.garden.slot_species)
	assert_eq(back.garden.slot_stage, w.garden.slot_stage)
	assert_eq(back.garden.slot_water, w.garden.slot_water, "its plants are not thirsty")
	assert_eq(back.garden.slot_progress, w.garden.slot_progress)
	assert_eq(back.hex_levels.level_of(0), 5)
	assert_true(back.hex_levels.sustained_now(0), "and it still counts as kept watered")
	assert_eq(back.hex_levels._ring_n[1], 1)
	assert_eq(back.garden.persist(), w.garden.persist(), "the next save writes the same")
	assert_eq(back.hex_levels.persist(), w.hex_levels.persist())


func test_both_ways_of_saving_the_garden_write_the_same() -> void:
	var w := _yard()
	_finish(w, 0)
	w.garden.ensure_hex(1)
	var young: int = w.garden.hex_slots[1][2]
	w.garden.slot_species[young] = 3
	w.garden.slot_progress[young] = 0.25
	w.garden.slot_water[young] = 7.5
	var hub: Dictionary = {}
	assert_eq(GardenSaveJob.take(w.garden, hub).build(), w.garden.persist())
	var back := _reload(w)
	assert_eq(back.garden.slot_progress[young], 0.25, "a plant part way through its stage stays there")
	assert_eq(back.garden.slot_water[young], 7.5, "and a dry one is written as it is")
	# Saved again before anything touches the cells: they are written from the loaded copy.
	var kept: Dictionary = JSON.parse_string(JSON.stringify(w.garden.persist()))
	back.garden._saved_cells = {900: [Marshalls.base64_to_raw(kept.cells["0"][0]), Marshalls.base64_to_raw(kept.cells["0"][1]), PackedFloat32Array()]}
	assert_eq(back.garden.persist().cells["900"], kept.cells["0"])
	assert_eq(GardenSaveJob.take(back.garden, hub).build(), back.garden.persist())


func test_plants_that_can_dry_out_keep_their_water_in_the_save() -> void:
	AutoGrow.force = 0
	var w := _yard()
	_finish(w, 0)
	w.garden.slot_water[w.garden.hex_slots[0][0]] = 12.0
	var back := _reload(w)
	assert_eq(back.garden.slot_water, w.garden.slot_water)
	assert_true(w.hex_levels.persist().rings.has("0"), "and the history that says how well they were watered")


func test_full_histories_share_one_buffer_until_one_differs() -> void:
	var w := _yard()
	var hl := w.hex_levels
	for hid: int in [0, 1]:
		_finish(w, hid)
		while int(hl._ring_i[hid]) != 0:
			hl._push(hid, 100)
	assert_true(is_same(hl._ring[0], hl._ring[1]), "one buffer for all finished hexes")
	hl._push(0, 40)
	assert_eq(hl._ring[0][0], 40)
	assert_eq(hl._ring[1][0], 100, "the other hex's history is its own")
	assert_eq(hl.watered_ratio(1), 1.0)
	hl._push(1, 100)
	assert_eq(hl._ring[1].count(100), hl._window)


func test_a_crew_forgets_the_hexes_it_may_try_again() -> void:
	var crew := SphereCrew.new()
	crew._t = 100.0
	for c: int in 500:
		crew._skip[c] = 40.0
	crew._skip[900] = 101.0
	crew._rest_search(0, "clean", 60.0)
	assert_eq(crew._skip, {900: 101.0}, "only the one still waiting")
	assert_eq(float(crew._empty_work[0]["clean"]), 101.0, "and the search waits for it, as before")
	crew.free()


func test_shapes_of_every_size_do_not_pile_up() -> void:
	KitMesh.clear_cache()
	var first: Array = KitMesh.bevel_box(Vector3(1, 1, 1))
	KitMesh._prim_verts = KitMesh.PRIM_VERTS + 1  # as after a dozen bases
	KitMesh.bevel_box(Vector3(2, 1, 1))
	assert_eq(KitMesh._prims.size(), 1, "the old ones are let go")
	assert_lt(KitMesh._prim_verts, 1000, "and the count starts over")
	assert_eq(KitMesh.bevel_box(Vector3(1, 1, 1)), first, "a shape asked for again is the same")
	KitMesh.clear_cache()
