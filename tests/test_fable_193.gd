extends "res://tests/test_bot_fabricator.gd"

func test_access_windows() -> void:
	var sf := SphereFleet.new()
	add_child_autofree(sf)
	var key := "bay_orders_" + PlanetSteps.planet()
	GameState.flags[key] = {"home":{"type":"scoopie","left":SphereFleet.ASSEMBLY_SECONDS}}
	for second in 60:
		sf.advance_orders(1.0)
		assert_eq(sf.bay_orders().home.left,59.0-second)
	var f := _verdance_fab()
	var previous := 0
	for rank in range(1,f.max_level()+1):
		GameState.flags.erase("fabricator")
		var state := BotFabricator.state("verdance")
		state.built = true
		state.level = rank
		f.set_protected_funds(false)
		f.set_paused(false)
		f.cap = 1000
		_give(1e8,1e7)
		var delivered := [0]
		f.count_fn = func(): return delivered[0]
		f.spawn_fn = func(_rid,_tier):
			delivered[0] += 1
			return true
		for second in 600:
			f.tick(1.0)
		var manual := 0
		var ready := 60
		for second in range(1,601):
			if second % 90 == 0 and second >= ready:
				manual += 1
				ready = second + 60
		assert_eq(manual,6)
		assert_gt(delivered[0],previous)
		previous = delivered[0]
		print("F193 tier=",rank," seconds=",f.build_seconds()," builds=",previous," manual=",manual)
