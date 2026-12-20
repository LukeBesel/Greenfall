extends GutTest
## [C276] Claude 2 block C276-C280 (fresh account friction). Found by the input-only novice route
## (tools/claude2/c276/novice.gd, wrong station visits): on the "Build the Bot Bay" card, saving up,
## one E at the trash bin bought the Twin Incinerator and spent 250 of 291 cubes (card target moved
## bench -> hex). The bin is where a player sells bales and E is the pick-up key there.
## test_bin_e_keeps_the_cubes_the_card_is_saving FAILS at base 6762a034 and passes with the camp.gd
## diff in docs/claude2/C276.md. The other tests pass at base and must keep passing.


class Card extends Objectives:
	var price: Dictionary = {}

	func _step_price() -> Dictionary:
		return price


class Yard extends Node:
	var objectives: Card
	var hub: Hub = null


var _save: Dictionary
var yard: Yard
var camp: Camp


func before_each() -> void:
	_save = GameState.to_dict()
	GameState.new_game()
	yard = Yard.new()
	yard.objectives = Card.new()
	add_child_autofree(yard)
	camp = Camp.new()
	camp.world = yard
	autofree(camp)


func after_each() -> void:
	if is_instance_valid(yard) and is_instance_valid(yard.objectives):
		yard.objectives.free()
	GameState.from_dict(_save)


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _give(n: float) -> void:
	GameState.add_currency("cubes", BigNum.from_float(n))


func test_bin_upgrade_cost_is_what_the_novice_paid() -> void:
	assert_eq(TrashBin.level(), 1)
	assert_eq(float(Currencies.fold(TrashBin.next_cost()).get("cubes", 0.0)), 250.0, "Twin Incinerator costs 250 cubes")


func test_bin_e_without_a_card_price_still_upgrades() -> void:
	_give(300.0)
	assert_ne(camp.bin_prompt(), "", "nothing to save for: the bin offers its upgrade")
	camp.use_bin()
	assert_eq(TrashBin.level(), 2)
	assert_almost_eq(_cubes(), 50.0, 0.01)


func test_bin_e_keeps_the_cubes_the_card_is_saving() -> void:
	_give(291.4)
	yard.objectives.price = {"cubes": 120.0, "parts": 10.0}  # a card still saving (Bot Bay sized)
	var before := _cubes()
	var shown := camp.bin_prompt()
	camp.use_bin()
	assert_eq(shown, "", "no bin upgrade offer while it would eat the card's savings (shown: '%s')" % shown)
	assert_eq(TrashBin.level(), 1, "one E at the bin does not buy the upgrade")
	assert_almost_eq(_cubes(), before, 0.01, "the cubes for the card are still there")


func test_bin_e_upgrades_when_the_card_is_still_covered() -> void:
	_give(500.0)
	yard.objectives.price = {"cubes": 120.0}
	camp.use_bin()
	assert_eq(TrashBin.level(), 2, "enough left for the card after paying: the upgrade goes through")
	assert_almost_eq(_cubes(), 250.0, 0.01)
