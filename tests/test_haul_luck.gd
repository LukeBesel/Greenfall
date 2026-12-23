extends GutTest
## The first Haul Bug waited up to 10 minutes for 40 Parts after unlucky finds (23 Dec 2026).
## systems/haul_luck.gd: a floor under bad luck while its card is short of Parts.

const PLANS := {"research": {"done": ["haul_rig"]}}


class OneFleet extends SphereFleet:
	var hired := 0
	func _ready() -> void:
		pass
	func count(type_id: String) -> int:
		return hired if type_id == "haulbug" else 2


class Yard extends Node3D:
	var fleet: Fleet
	var objectives: Objectives


class Card extends Objectives:
	var task := {"id": "hex10"}
	func current() -> Dictionary:
		return task


class Scoop extends Patch:
	var got: Array[int] = []
	func _pay_scoop_part(_t: int, r: int) -> void:
		got.append(r)


var _saved: Array
var _yard: Yard
var _lumi: Scoop


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.currencies, PlanetCfg.current]
	GameState.flags = PLANS.duplicate(true)
	GameState.stats = {"time_played": 900.0}
	GameState.currencies = {"parts": BigNum.from_float(8.0)}
	PlanetCfg.current = "verdance"
	_yard = autofree(Yard.new())
	_yard.fleet = autofree(OneFleet.new())
	_yard.objectives = autofree(Card.new())
	_lumi = autofree(Scoop.new())
	_lumi.world = _yard


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.currencies = _saved[2]
	PlanetCfg.current = _saved[3]


## `n` metal pieces over `s` seconds; how many finds of at least Restored they held.
func _scoop(n: int, s: float) -> int:
	_lumi.got.clear()
	for i: int in n:
		GameState.stats["time_played"] += s / n
		_lumi._maybe_salvage_part("metal")
	return _lumi.got.filter(func(r: int) -> bool: return r >= HaulLuck.least()).size()


func test_three_minutes_always_cover_the_first_haul_bug() -> void:
	assert_true(HaulLuck.short_of_parts(_yard), "the card asks for Parts")
	for k: int in 40:
		seed(k)
		GameState.flags = PLANS.duplicate(true)
		assert_gte(_scoop(12, 180.0), 2, "seed %d: two Restored finds, 60 Parts, whatever the dice say" % k)


func test_the_floor_is_only_for_that_card() -> void:
	(_yard.fleet as OneFleet).hired = 1
	assert_false(HaulLuck.short_of_parts(_yard), "a Haul Bug is there")
	(_yard.fleet as OneFleet).hired = 0
	(_yard.objectives as Card).task = {"id": "wend_west"}
	assert_false(HaulLuck.short_of_parts(_yard), "another step")
	(_yard.objectives as Card).task = {"id": "haul", "_bay_order": "haulbug"}
	assert_false(HaulLuck.short_of_parts(_yard), "it is being built")
	(_yard.objectives as Card).task = {"id": "haul"}
	GameState.currencies.parts = BigNum.from_float(40.0)
	assert_false(HaulLuck.short_of_parts(_yard), "enough Parts")
	GameState.flags = {HaulLuck.SINCE: 0.0}
	assert_false(HaulLuck.owed(false, 5000.0))
	assert_false(GameState.flags.has(HaulLuck.SINCE), "the wait is over")


func test_a_piece_that_never_holds_parts_still_does_not() -> void:
	GameState.flags = {HaulLuck.SINCE: 0.0}
	_lumi._maybe_salvage_part("paper")
	assert_true(_lumi.got.is_empty())
