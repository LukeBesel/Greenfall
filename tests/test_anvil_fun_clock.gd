extends GutTest
## Clocking in on Anvil (planet/planets/anvil/fun/clock.gd): the card, the 20 stamps, the first ten minutes and
## the overtime slips. The clocks in the yards are walked with --fun-play=clock (fun/fun_play.gd).

const Clock := preload("res://planet/planets/anvil/fun/clock.gd")
const Emblems := preload("res://planet/planets/anvil/fun/clock_emblems.gd")

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {"time_played": 5000.0, "hexes_cleaned": 100, "distance_m": 900.0, "cubes_cashed": 7}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func test_every_base_has_a_picture_and_a_remark_of_its_own() -> void:
	var seen: Dictionary = {}
	var stamps: Dictionary = AnvilFun.data("clock")["stamps"]
	for e: Dictionary in HubPlan.entries("anvil"):
		var id: String = str(e["id"])
		assert_true(Emblems.SHAPES.has(id), id)
		assert_true(stamps.has(id), id)
		seen[str(Emblems.SHAPES[id]) + str(stamps[id]["line"])] = true
	assert_eq(seen.size(), 20)


func test_first_ten_minutes_are_spread_out() -> void:
	var last: float = 0.0
	for e: Dictionary in AnvilFun.data("clock")["surprises"]:
		if last > 0.0:
			assert_between(float(e["at"]) - last, 90.0, 150.0, str(e["id"]))
		last = float(e["at"])
	assert_lt(last, 570.0)


func test_a_loaded_card_keeps_its_stamps() -> void:
	var clock: FunPart = autofree(Clock.new())
	AnvilFun.state("clock").merge({"card": 1, "stamps": [0, 13]})
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_true(clock._has_stamp(13), "numbers come back as floats")
	assert_false(clock._has_stamp(3))


func test_a_slip_needs_a_late_planet_two_bases_and_twenty_minutes() -> void:
	var clock: FunPart = autofree(Clock.new())
	AnvilFun.state("clock")["card"] = 1
	assert_false(clock.slip_due(0.9), "an old save starts counting first")
	clock._start_count()
	clock._note_away(3)
	clock._note_away(3)
	assert_false(clock.slip_due(0.9), "one base twice is one base")
	clock._note_away(5)
	assert_false(clock.slip_due(0.49))
	assert_true(clock.slip_due(0.5))
	GameState.stats["hexes_cleaned"] = 112
	AnvilFun.state("clock")["own"] = 4
	clock.make_slip()
	var slip: Dictionary = AnvilFun.state("clock")["slip"]
	assert_eq([slip["all"], slip["own"], slip["crews"]], [12, 4, 8])
	AnvilFun.state("clock").erase("slip")
	clock._note_away(3)
	clock._note_away(5)
	assert_false(clock.slip_due(0.9), "not two in twenty minutes")
	GameState.stats["time_played"] = 6300.0
	assert_true(clock.slip_due(0.9))


func test_slips_read_well_and_do_not_repeat_soon() -> void:
	var clock: FunPart = autofree(Clock.new())
	var seen: Dictionary = {}
	for n: int in range(1, 21):
		var text: String = clock.slip_text({"n": n, "all": 12.0, "own": 4.0, "crews": 8.0, "far": 90.0, "walk": 700.0, "bales": 3.0, "bases": 2.0})
		assert_false("%s" in text)
		seen[text.get_slice("\n\n", 1)] = true
	assert_gte(seen.size(), 15)
