extends GutTest
## O016 + O017 (docs/opus/O017.md): a paid Bot Bay order across a reload and a
## planet trip, while the crew fills up during assembly. One charge, one worker,
## at most one paid robot over the limit per Bay, refunds exact.
## Lab: tools/opus/o017/bay_lab.gd (real SphereFleet, BotBay, crew).

const Lab := preload("res://tools/opus/o017/bay_lab.gd")
const KEYS := ["flags", "stats", "currencies", "upgrades", "orbit", "world"]

var lab: Node3D
var _saved := {}


func before_all() -> void:
	for k: String in KEYS:
		_saved[k] = GameState.get(k)
	lab = Lab.new()
	add_child(lab)
	lab.prepare()


func after_all() -> void:
	for k: String in KEYS:
		GameState.set(k, _saved[k])
	lab.queue_free()


func _wallet() -> Array:
	return [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]


## Quit and Continue for the order book: the world's state through a save dictionary.
func _reload() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(SaveManager.migrate(d))


func _tick(s: float) -> void:
	var t := 0.0
	while t < s:
		lab.fleet.advance_orders(0.5)
		t += 0.5


func _start_at(free_slots: int) -> Array:
	lab.reset(20.0)
	lab.hire(lab.fleet.crew_cap() - free_slots)
	var before := _wallet()
	assert_true(lab.fleet.start_order(lab.bay, "scoopie"), "paid order accepted")
	return before


func test_reload_mid_build_keeps_the_clock_and_one_charge() -> void:
	var before := _start_at(1)
	var paid: Dictionary = lab.order().paid
	_tick(20.0)
	_reload()
	assert_almost_eq(float(lab.order().left), SphereFleet.ASSEMBLY_SECONDS - 20.0, 0.001)
	assert_almost_eq(_wallet()[0], before[0] - float(paid.cubes), 0.001, "charged once")
	assert_false(lab.fleet.start_order(lab.bay, "scoopie"), "no second order at the same Bay")
	_tick(40.0)
	var n: int = lab.cleaners()
	assert_true(lab.fleet.release_order(lab.bay, "scoopie"))
	assert_eq(lab.cleaners(), n + 1, "one worker")
	assert_true(lab.order().is_empty())
	_reload()
	assert_true(lab.order().is_empty(), "a reload after release brings no order back")
	assert_almost_eq(_wallet()[0], before[0] - float(paid.cubes), 0.001)


func test_crew_fills_during_assembly_then_reload_releases_one_over_the_limit() -> void:
	var before := _start_at(1)
	var paid: Dictionary = lab.order().paid
	lab.hire(1)  # another hire takes the free slot while the Bay works
	assert_eq(lab.cleaners(), lab.fleet.crew_cap())
	_tick(60.0)
	_reload()
	assert_true(lab.fleet.release_order(lab.bay, "scoopie"))
	assert_eq(lab.cleaners(), lab.fleet.crew_cap() + 1, "the paid robot goes one over")
	assert_almost_eq(_wallet()[0], before[0] - float(paid.cubes), 0.001, "charged once, no refund")
	assert_false(lab.fleet.start_order(lab.bay, "scoopie"), "crew full: no new order")


func test_a_second_overflow_at_the_same_bay_is_refunded_exactly() -> void:
	var before := _start_at(1)
	lab.hire(1)
	_tick(60.0)
	assert_true(lab.fleet.release_order(lab.bay, "scoopie"))  # cap + 1
	# A second order placed earlier at this Bay cannot exist (one per Bay), so
	# write the state a save from another build could hold: a ready order.
	var paid2 := {"cubes": float(lab.fleet.build_cost("scoopie").to_float()), "parts": float(lab.fleet.build_parts("scoopie").to_float())}
	GameState.settle_order(paid2)
	var mid := _wallet()
	lab.fleet.bay_orders()[lab.bay.key] = {"type": "scoopie", "paid": paid2, "left": 0.0}
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = lab.fleet.bay_orders()
	_reload()
	var n: int = lab.cleaners()
	assert_true(lab.fleet.release_order(lab.bay, "scoopie"))
	assert_eq(lab.cleaners(), n, "no second robot over the limit")
	assert_almost_eq(_wallet()[0], mid[0] + paid2.cubes, 0.001, "refunded exactly")
	assert_almost_eq(_wallet()[1], mid[1] + paid2.parts, 0.001)
	assert_true(before[0] > 0.0)


func test_off_world_the_order_clock_stands_still() -> void:
	_start_at(1)
	_tick(10.0)
	var left := float(lab.order().left)
	# Leaving the planet: the order stays in this world's flags; another world
	# has its own (empty) book.
	var here: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.new_game()
	assert_true(lab.fleet.bay_orders().is_empty(), "the other world has no copy of the order")
	_tick(300.0)
	GameState.from_dict(SaveManager.migrate(here))
	assert_almost_eq(float(lab.order().left), left, 0.001, "no assembly while away")
