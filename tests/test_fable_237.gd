extends "res://tests/test_bot_fabricator.gd"

const USB := preload("res://systems/usb_clues.gd")

func test_mixed_interruptions() -> void:
	var cd: String = Treasures.cds("verdance")[0].cd
	var rng := RandomNumberGenerator.new()
	for seed_id in range(237,253):
		rng.seed=seed_id
		GameState.flags={}
		var sf := SphereFleet.new()
		add_child_autofree(sf)
		sf.crew=_crew()
		var bay := BotBay.new()
		add_child_autofree(bay)
		bay.position=sf.crew.surface.ground(_g5.centers[100])
		var key := "bay_orders_"+PlanetSteps.planet()
		GameState.flags[key]={bay.key:{"type":"scoopie","left":60.0,"paid":{"cubes":150,"parts":30}}}
		var elapsed := 0
		var found := false
		var released := false
		var painted := false
		var trace := []
		for step in 64:
			var action := rng.randi_range(0,4)
			trace.append(action)
			match action:
				0:
					USB.remember(cd,Vector3.UP*100)
					found=true
				1:
					painted=not painted
					sf.crew.set_zone_cell("clean",101,painted)
				2:
					elapsed+=15
					sf.advance_orders(15)
				3:
					var result := sf.release_order(bay,"scoopie")
					if result!=(elapsed>=60 and not released):
						fail_test(str(trace))
						return
					released=released or result
				4:
					GameState.flags=JSON.parse_string(JSON.stringify(GameState.flags))
					sf.crew.from_dict(JSON.parse_string(JSON.stringify(sf.crew.to_dict())))
			if USB.found(cd)!=found or sf.crew.zones.get("clean",{}).has(101)!=painted or sf.robot_total()!=int(released):
				fail_test(str(trace))
				return
		assert_true(found and released)
