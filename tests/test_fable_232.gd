extends "res://tests/test_bot_fabricator.gd"

func test_order_release_same_frame() -> void:
	for reverse in [false,true]:
		var sf := SphereFleet.new()
		sf.crew = _crew()
		add_child_autofree(sf)
		var bay := BotBay.new()
		add_child_autofree(bay)
		bay.position = sf.crew.surface.ground(_g5.centers[100])
		var key := "bay_orders_" + PlanetSteps.planet()
		GameState.flags[key] = {bay.key:{"type":"scoopie","paid":{"parts":30,"cubes":150},"left":0.0}}
		_give(0,0)
		var releases := 0
		var actions := [Settings.binding("interact",false),Settings.binding("interact",true)]
		if reverse: actions.reverse()
		var callback := sf.release_order.bind(bay,"scoopie")
		for event in actions:
			event = event.duplicate()
			event.pressed = true
			assert_true(event.is_action_pressed("interact"))
			if event.is_action_pressed("interact") and callback.call(): releases+=1
		assert_eq(releases,1)
		assert_eq(sf.robot_total(),1)
		assert_true(sf.bay_orders().is_empty())
		assert_eq(GameState.get_currency("parts").to_float(),0.0)
