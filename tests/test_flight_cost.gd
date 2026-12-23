extends GutTest
## A rocket flight between bases costs a few cubes. An empty wallet never strands Lumi.

var _orbit: Dictionary
var _money: Dictionary


func before_each() -> void:
	_orbit = GameState.orbit
	_money = GameState.currencies.duplicate()
	GameState.orbit = {}


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.currencies = _money


func _cubes(v: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(v)


func test_the_fare_follows_what_a_sale_pays() -> void:
	var base: float = float(Hub.far_cfg().get("flight", 0.0))
	assert_gt(base, 0.0)
	assert_eq(Hub.flight_cost(), Hub.nice(base * Hub.trade_mult()))
	assert_eq(HubHop.fare("verdance", 9, 0), Hub.flight_cost(), "home has the same price")
	assert_eq(HubHop.fare("verdance", 9, 9), 0.0)


func test_the_first_climb_is_free_and_later_ones_are_not() -> void:
	GameState.orbit = {"hub_plan": {"9": {"woken": true}}}
	assert_true(HubHop.first_diversion("verdance", 9, 7))
	assert_eq(HubHop.fare("verdance", 9, 7), 0.0)
	HubPlan.state(7)["seen"] = true
	assert_eq(HubHop.fare("verdance", 9, 7), Hub.flight_cost())


func test_a_short_wallet_pays_what_it_has() -> void:
	_cubes(1000.0)
	assert_eq(OrbitSites._pay_fare(220.0), 220.0)
	assert_eq(GameState.get_currency("cubes").to_float(), 780.0)
	_cubes(90.0)
	assert_eq(OrbitSites._pay_fare(220.0), 90.0)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_eq(OrbitSites._pay_fare(220.0), 0.0, "nothing to take, and still no refusal")


func test_the_list_shows_the_fare_before_takeoff() -> void:
	var picker: RocketPicker = add_child_autofree(RocketPicker.new())
	picker.entries_fn = func() -> Array:
		return [{"site": 0, "name": "A", "km": 1.0, "fare": 220.0}, {"site": 7, "name": "B", "km": 2.0, "fare": 0.0}]
	_cubes(0.0)
	picker.open()
	var rows := picker._list.get_children()
	assert_has(_texts(rows[0]), "220")
	assert_has(_texts(rows[1]), tr("Free"))
	for b: Node in picker._list.find_children("*", "Button", true, false):
		assert_false((b as Button).disabled, "an empty wallet can still fly")
	picker.close()


func _texts(row: Node) -> Array:
	return row.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
