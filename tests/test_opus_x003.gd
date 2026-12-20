extends GutTest
## [X003] Packed garden save format (needs the X003 patch: Garden.persist_packed / decode_cells).
## A dict-format (old) save and the packed save of the same garden load to the same slots, byte for
## byte, and a packed save round-trips exactly.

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
	_saved = [GameState.world, GameState.orbit, GameState.stats, AutoGrow.force, Garden.X003_MODE]
	GameState.world = {}
	GameState.orbit = {}
	GameState.stats = {}
	AutoGrow.force = 1
	Garden.X003_MODE = 2


func after_each() -> void:
	GameState.world = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	AutoGrow.force = _saved[3]
	Garden.X003_MODE = _saved[4]


func _yard(save: Variant = null) -> Yard:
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


func test_uncompressed_variant_round_trips_too() -> void:
	var g := _grown(60)
	Garden.X003_MODE = 3
	var raw := g.persist_packed()
	Garden.X003_MODE = 2
	var z := g.persist_packed()
	assert_false(str(raw.species[1]).begins_with("z"))
	var a: Dictionary = Garden.decode_cells(JSON.parse_string(JSON.stringify(raw)))
	var b: Dictionary = Garden.decode_cells(JSON.parse_string(JSON.stringify(z)))
	assert_eq(a, b)


func test_hexes_paid_bitset_round_trip() -> void:
	var paid := {"7": true, "0": true, "164000": true, "12": false, "x": true, "08": true}
	for i: int in range(100, 5000, 3):
		paid[str(i)] = true
	var enc: Array = X003Paid.encode(paid)
	var back: Dictionary = X003Paid.decode(JSON.parse_string(JSON.stringify(enc)))
	assert_eq(back, paid)
	assert_eq(X003Paid.decode({"1": true}), {"1": true}, "an old dictionary passes through")
