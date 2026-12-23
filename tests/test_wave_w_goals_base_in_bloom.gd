extends GutTest
## "60% of the land round one base is fully green" (data/bloom.json thriving_district) is measured
## over the base's own land on the globe, not over the hexes cleaned so far (systems/bloom.gd).

const LAND := 100

var _saved: Array
var _bloom: Bloom
var _levels: HexLevels


class Town extends Node:
	var hex_levels: HexLevels
	var orbit: SliceOrbit


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.currencies, GameState.world, GameState.districts]
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}
	GameState.world = {}
	GameState.districts = {}
	var town: Town = autofree(Town.new())
	_levels = autofree(HexLevels.new())
	_levels.world = town
	_levels.sparse = true
	town.hex_levels = _levels
	town.orbit = autofree(SliceOrbit.new())
	town.orbit.sites = autofree(OrbitSites.new())
	var sm: SiteManager = autofree(SiteManager.new())
	town.orbit.sites.sm = sm
	sm.cells = SphereCells.new(LAND * 2)
	sm.regions = [PackedInt32Array(range(LAND)), PackedInt32Array(range(LAND, LAND * 2))]
	_bloom = autofree(Bloom.new())
	_bloom.world = town


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.currencies = _saved[2]
	GameState.world = _saved[3]
	GameState.districts = _saved[4]


func _green(from: int, count: int) -> void:
	for c: int in range(from, from + count):
		_levels.levels[c] = HexLevels.MAX_LEVEL


func test_a_dozen_green_hexes_on_a_planet_of_trash_are_no_base_in_bloom() -> void:
	_green(0, 12)
	var m := _bloom.measure_now()
	assert_eq(int(m.thriving_hexes), 12)
	assert_eq(int(m.thriving_districts), 0, "88 of the base's 100 hexes still lie under trash")
	assert_does_not_have(Bloom.check(m), "thriving_district")
	assert_true(GameState.get_currency("cubes").is_zero(), "and nothing is paid for it")


func test_each_base_counts_once_60_percent_of_its_own_land_is_green() -> void:
	_green(0, 59)
	assert_eq(int(_bloom.measure_now().thriving_districts), 0)
	_green(59, 1)
	var m := _bloom.measure_now()
	assert_eq(int(m.thriving_districts), 1)
	assert_has(Bloom.check(m), "thriving_district")
	_green(LAND, 59)
	assert_eq(int(_bloom.measure_now().thriving_districts), 1, "the next base is not there yet")
	_green(LAND + 59, 1)
	m = _bloom.measure_now()
	assert_eq(int(m.thriving_districts), 2, "every base of the globe counts, not only the first")
	assert_does_not_have(Bloom.check(m), "thriving_district", "paid once")
