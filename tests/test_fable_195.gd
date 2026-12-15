extends "res://tests/test_bot_fabricator.gd"

func test_move_on_release_then_resume() -> void:
	var sf := SphereFleet.new()
	sf.crew = _crew()
	add_child_autofree(sf)
	var bay := BotBay.new()
	add_child_autofree(bay)
	bay.position = sf.crew.surface.ground(_g5.centers[100])
	var key := "bay_orders_" + PlanetSteps.planet()
	GameState.flags[key] = {bay.key: {"type":"scoopie","left":0,"paid":{"cubes":150,"parts":30}}}
	_give(0,0)
	assert_true(sf.release_order(bay,"scoopie"))
	var worker := sf.crew.robots()[0]
	sf.crew.hubs.append(120)
	sf.crew.transfer(worker,120)
	for i in 3:
		GameState.flags[key] = JSON.parse_string(JSON.stringify(sf.bay_orders()))
		sf.advance_orders(120)
		assert_false(sf.release_order(bay,"scoopie"))
		assert_eq(sf.robot_total(),1)
		assert_eq(worker.hub,120)
		for id in ["cubes","parts"]:
			assert_eq(GameState.get_currency(id).to_float(),0.0)
