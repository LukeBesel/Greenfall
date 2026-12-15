extends "res://tests/test_bellford_crew.gd"


func test_banked_piles(case: Vector2i = use_parameters([Vector2i(0, 1), Vector2i(0, 5), Vector2i(2, 1), Vector2i(2, 5)])) -> void:
	var driver := crew.spawn("haulbug", case.x, home)
	var made := 0
	var first := -1.0
	var end := -1.0
	var tail := 0
	var supplied := 0
	for i in 5000:
		var aboard := (driver.carry as Array).size()
		while supplied < 5 and crew.bales.size() + aboard < case.y:
			supplied += 1
			crew.bales.append({"id": supplied, "cell": target, "dir": globe.grid.centers[target], "value": 10.0, "units": 1.0, "claimed": "", "info": SphereBales.bale_info(1.0)})
		if i == 20:
			assert_eq(crew.cashed, 0.0)
			assert_eq(aboard, 0)
			GameState.flags[Bellford.FLAG_FIXED] = true
		crew.run_far(0.5, 0.5)
		if crew.cashed > 0.0 and first < 0:
			first = (i - 19) * 0.5
		made = int(driver.log.hauled)
		if i == 619:
			tail = 5 - made
		if made == 5 and driver.carry.is_empty() and crew.bales.is_empty():
			end = (i - 19) * 0.5
			break
	print("F218 tier/batch=", case, " speed=", SphereRobotKinds.speed("haulbug", case.x), " cap=", SphereRobotKinds.bale_limit("haulbug", case.x), " first=", first, " end=", end, " tail300=", tail, " paid=", crew.cashed)
	assert_gt(first, 0.0)
	assert_gt(end, 0.0)
	assert_eq(made, 5)
