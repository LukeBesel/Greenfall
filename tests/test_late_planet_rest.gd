extends GutTest
## A finished planet's plants and hexes rest: the garden's growth step and the hex levels' sample
## skip what can no longer change, and everything they pay, count and save stays exactly as when
## each plant and each hex was looked at every time.

class QuietGarden extends Garden:
	func on_paving(s: int) -> bool:
		return s % 7 == 0

	func _update_inst(_s: int) -> void:
		pass

## As before: every slot of the planet, twice a second.
class PlainGarden extends QuietGarden:
	func _growing_spans(_auto: bool) -> PackedInt32Array:
		return PackedInt32Array([0, slot_species.size()]) if not slot_species.is_empty() else PackedInt32Array()

## As before: every tracked hex and every plant on it, once a second.
class PlainLevels extends HexLevels:
	func _finished(_hid: int, _m: Vector3i, _g: Garden) -> bool:
		return false

	func _sample_all() -> void:
		_counts.clear()
		super()

class Yard extends Node:
	var field: SphereField
	var planet: PlanetData
	var view: Node
	var garden: Garden
	var hex_levels: HexLevels

	func set_life(_id: int, _life: float) -> void:
		pass

const HEXES := 120
var _saved: Array


func before_each() -> void:
	_saved = [GameState.world, GameState.orbit, GameState.stats, GameState.currencies, GameState.flags, AutoGrow.force]
	AutoGrow.force = 1


func after_each() -> void:
	GameState.world = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	GameState.currencies = _saved[3]
	GameState.flags = _saved[4]
	AutoGrow.force = _saved[5]


func _yard(garden: Garden, levels: HexLevels) -> Yard:
	GameState.world = {}
	GameState.orbit = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	var w: Yard = autofree(Yard.new())
	w.view = w
	var grid := SphereGrid.for_hex_size(3)
	var cells := SphereCells.new(grid.cell_count())
	for id: int in range(4, 4 + HEXES):
		cells.set_junk(id, 0.0)
	w.field = SphereField.new(grid, SphereTerrain.new(grid), cells)
	w.planet = PlanetData.new(4471, 3)
	w.planet.junk = cells.junk.duplicate()
	w.planet.state = cells.state.duplicate()
	w.garden = autofree(garden)
	garden.world = w
	garden.sparse = true
	garden.setup()
	w.hex_levels = autofree(levels)
	levels.world = w
	levels.sparse = true
	levels.celebrate = false
	levels.setup()
	levels._window = 60  # a minute to Lush, so the whole life of a hex fits in the test
	for id: int in range(4, 4 + HEXES):
		levels.track(id)
	return w


## `seconds` of play; robots tend some hexes, and a hex is planted again after it has come to rest.
func _live(w: Yard, seconds: int) -> Array:
	var out := []
	for s: int in seconds:
		for i: int in 4:
			w.garden._process(0.25)
			w.hex_levels._process(0.25)
		if s % 40 == 7:
			w.garden.tend_sow(4 + s % HEXES, 0.6)
		if s % 40 == 27:
			w.garden.tend_water(4 + s % HEXES, 0, 2, 2)
		if s % 100 == 99:
			out.append([w.garden.persist().duplicate(true), w.hex_levels.persist().duplicate(true), GameState.stats.duplicate(true), GameState.get_currency("cubes").serialize()])
	return out


func test_a_resting_planet_pays_grows_and_saves_the_same() -> void:
	seed(991)
	var before := _live(_yard(PlainGarden.new(), PlainLevels.new()), 2400)
	var next := randi()
	seed(991)
	var w := _yard(QuietGarden.new(), HexLevels.new())
	var after := _live(w, 2400)
	assert_eq(randi(), next, "the same random draws")
	for i: int in before.size():
		for k: int in 4:
			assert_eq(JSON.stringify(after[i][k]), JSON.stringify(before[i][k]), "the %s after %d s" % [["garden", "hex levels", "stats", "cubes"][k], i * 100 + 100])
	assert_gt(int(w.hex_levels.count_at_least(5)), HEXES / 2, "the hexes did come to Thriving")
	assert_gt(w.hex_levels._rest.size(), HEXES / 2, "finished hexes rest")
	assert_lt(w.garden._growing_spans(true).size() / 2, HEXES / 4, "grown hexes are not looked at again")


func test_a_planted_hex_wakes() -> void:
	var w := _yard(QuietGarden.new(), HexLevels.new())
	var g := w.garden
	seed(5)
	for i: int in 200:
		g.tend_sow(4, 1.0)
		g.tend_water(4, 0, 1, 4)
	g._process(0.5)
	assert_eq(g._growing_spans(true).size(), 0, "all grown")
	var s: int = g.hex_slots[4][1]
	g.slot_stage[s] = 0
	g._recount(4)
	assert_eq(g._growing_spans(true).size(), 2)
	for i: int in 2000:
		g._process(0.5)
	assert_eq(int(g.slot_stage[s]), 4, "and grows up again")


func test_the_codex_finds_every_kind_of_plant_once() -> void:
	var w := _yard(QuietGarden.new(), HexLevels.new())
	w.garden.ensure_hex(4)
	var ids: PackedInt32Array = w.garden.hex_slots[4]
	for k: int in 3:
		w.garden.slot_species[ids[k]] = [5, 2, 5][k]
	var want: Array[String] = ["plants:" + str(w.garden.species[5]["id"]), "plants:" + str(w.garden.species[2]["id"])]
	assert_eq(Codex.scan(w), want, "in the order they came up")
	assert_eq(Codex.scan(w), [] as Array[String])
