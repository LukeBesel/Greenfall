extends "res://tests/test_bellford_crew.gd"


func test_stream_a_unique_skimmer_bale(phase: String = use_parameters(["hopper", "shore", "claimed", "carry", "paid"])) -> void:
	GameState.flags[Bellford.FLAG_FIXED] = true
	var water := -1
	for cell in globe.grid.cells_around(crew.crossing.west_end, 3):
		if globe.cells.state[cell] == 5:
			water = cell
			break
	assert_ne(water, -1)
	var boat := crew.spawn("skimmer", 0, water, home)
	boat.hopper = 6.125
	var driver := crew.spawn("haulbug", 0, home)
	if phase == "hopper":
		crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
		boat = crew.units[0]
		driver = crew.units[1]
	crew._drop_bale(boat)
	assert_eq(crew.bales.size(), 1)
	var value := float(crew.bales.front().value)
	var streamed := phase == "hopper"
	for step in 1200:
		var reached: bool = phase == "shore" or (phase == "claimed" and not crew.bales.is_empty() and crew.bales.front().claimed != "") or (phase == "carry" and not driver.carry.is_empty()) or (phase == "paid" and crew.cashed > 0.0)
		if reached and not streamed:
			crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
			driver = crew.units[1]
			streamed = true
		var owners := crew.bales.size() + (driver.carry as Array).size() + int(crew.cashed > 0.0)
		if owners != 1:
			fail_test("ownership lost or duplicated at step %d" % step)
			break
		if streamed and crew.cashed > 0.0:
			break
		crew.run_far(0.25, 0.25)
	crew.run_far(20.0, 0.5)
	print("F219 phase=", phase, " streamed=", streamed, " value=", value, " paid=", crew.cashed, " wallet=", GameState.get_currency("cubes").to_float())
	assert_true(streamed)
	assert_eq(driver.log.hauled, 1.0)
	assert_true(crew.bales.is_empty() and driver.carry.is_empty())
	assert_almost_eq(crew.cashed, value * Hub.trade_mult(), 0.0001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), crew.cashed, 0.0001)
