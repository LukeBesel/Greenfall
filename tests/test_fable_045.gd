extends GutTest
## F045: Continue while a bale is between the press, a carrier and the scale. The
## carrier and scale boundaries are searched by the F041 harness (a save at every step).
## These cases add the two hand-offs it does not drive: a robot's press and the belt's
## throw onto the scale plate.

const BaleRace := preload("res://tools/fable/f041/bale_race.gd")

var _saved: Array


func before_each() -> void:
	_saved = [GameState.stats, GameState.upgrades, GameState.currencies, GameState.flags, GameState._income_log,
		SphereCrew.active, JunkCube.planet_radius]
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	GameState.upgrades = {"baler": 1}


func after_each() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	GameState.currencies = _saved[2]
	GameState.flags = _saved[3]
	GameState._income_log = _saved[4]
	SphereCrew.active = _saved[5]
	JunkCube.planet_radius = _saved[6]


func _continue(world: BaleRace) -> void:
	world.apply("R")


## Saved before the press: the junk is still in the hopper. Saved after: one bale, an
## empty hopper. Never both, never neither, and the bale's value is the hopper's.
func test_a_robots_press_is_on_one_side_of_a_save(save_first: bool = use_parameters([true, false])) -> void:
	var world := BaleRace.new(self, "none")
	var cleaner := world.crew.spawn("scoopie", 0, BaleRace.HOME, BaleRace.HOME)
	cleaner["hopper"] = 10.0
	var worth := CrewRate.units_value([{"type": "scoopie", "tier": 0}], 10.0)
	if save_first:
		_continue(world)
		cleaner = world.crew.units[1]
		assert_eq(float(cleaner["hopper"]), 10.0, "the load came back in the hopper")
		assert_true(world.crew.bales.is_empty())
	world.crew._drop_bale(cleaner)
	if not save_first:
		_continue(world)
		cleaner = world.crew.units[1]
	assert_eq(float(cleaner["hopper"]), 0.0)
	assert_eq(world.crew.bales.size(), 1)
	assert_almost_eq(float(world.crew.bales[0]["value"]), worth, 0.0001)
	assert_eq(float(GameState.stats.get("robot_bales", 0)), 1.0, "pressed once")
	world.driver = world.crew.units[0]
	world.crew.units.erase(cleaner)
	assert_eq(world.audit(), "")
	assert_eq(world.drain(), "")
	assert_almost_eq(world.crew_paid[0], worth * Hub.trade_mult(), 0.0001, "sold once at the crew rate")
	world.close()


## The belt throws a crew delivery at the scale plate. Saved in the air it is a loose
## bale that still knows it is the crew's; after Continue it lands, is weighed once,
## and no loose copy stays behind for the haulers.
func test_a_belt_delivery_saved_in_the_air_is_weighed_once_as_the_crews() -> void:
	var world := BaleRace.new(self, "none")
	var cube := JunkCube.create(BigNum.from_float(12.0), SphereBales.bale_info(10.0))
	cube.set_meta("crew_delivery", true)
	world.yard.add_cube(cube)
	var plate := world.yard.depot.global_position + world.yard.depot.global_basis.y * 0.3
	cube.global_position = plate + world.yard.depot.global_basis.x * 2.4  # past the pad's 1.7 m
	cube.linear_velocity = -world.yard.depot.global_basis.x * 1.5
	assert_eq(world.saved_count(world.snapshot()), 1)
	_continue(world)
	assert_eq(world.yard._cubes_root.get_child_count(), 1)
	var back := world.yard._cubes_root.get_child(0) as JunkCube
	assert_true(back.has_meta("crew_delivery"), "still the crew's delivery")
	assert_false(world.yard.depot.pad_contains(back.global_position), "not weighed by the load itself")
	assert_true(world.scale_paid.is_empty())
	assert_eq(world.view.adopt_loose(SphereBales.ADOPT_REST_S + 0.1), 0, "beside the scale it is left alone at first")
	world.apply("D")  # it reaches the plate
	assert_eq(world.scale_paid.size(), 1)
	assert_almost_eq(world.scale_paid[0], 12.0 * world.yard.depot.sell_factor(), 0.0001)
	assert_eq(world.saved_count(world.snapshot()), 0, "paid: nothing left to save")
	_continue(world)
	world.apply("D")
	assert_eq(world.scale_paid.size(), 1, "and Continue during the intake does not pay again")
	assert_eq(world.audit(), "")
	world.close()


## A bale the belt dropped short stays beside the scale. Once it has lain there long
## enough the haulers take it, and it is still sold exactly once.
func test_a_delivery_that_fell_short_is_recovered_once() -> void:
	var world := BaleRace.new(self, "none")
	var cube := JunkCube.create(BigNum.from_float(12.0), SphereBales.bale_info(10.0))
	cube.set_meta("crew_delivery", true)
	world.yard.add_cube(cube)
	cube.global_position = world.yard.depot.global_position + world.yard.depot.global_basis.x * 3.0 + world.yard.depot.global_basis.y * 0.3
	cube._park(true)
	_continue(world)
	assert_eq(world.view.adopt_loose(SphereBales.ADOPT_DEPOT_REST_S + 0.1), 1, "after 20 s by the scale it is the haulers'")
	assert_eq(world.audit(), "")
	_continue(world)
	assert_eq(world.audit(), "")
	assert_eq(world.drain(), "")
	assert_almost_eq(world.crew_paid[0], 12.0 * world.yard.depot.sell_factor(), 0.0001, "weighed once at the scale's rate")
	world.close()
