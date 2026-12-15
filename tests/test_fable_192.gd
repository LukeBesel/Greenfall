extends "res://tests/test_bot_fabricator.gd"

class PaidFleet extends SphereFleet:
	var paid_release := false
	func join_crew(rid: String) -> String:
		var role := super.join_crew(rid)
		if paid_release and role.is_empty():
			role = crew_of_type(rid)
		return role

func test_last_slot_interleaving() -> void:
	for candidate in [false, true]:
		for first in ["A", "B"]:
			var sf := PaidFleet.new()
			sf.crew = _crew()
			add_child_autofree(sf)
			var bay := BotBay.new()
			add_child_autofree(bay)
			bay.position = sf.crew.surface.ground(_g5.centers[100])
			var cap := sf.crew_cap()
			for k in range(cap - 1):
				sf.crew.spawn("scoopie", 1, 100, 100, "seed%d" % k, "clean")
			var key := "bay_orders_" + PlanetSteps.planet()
			GameState.flags[key] = {bay.key: {"type":"scoopie", "left":0.0, "paid":{"cubes":150,"parts":30}}}
			_give(0,0)
			var winners := []
			for builder in [first, "B" if first == "A" else "A"]:
				var job := sf.join_crew("scoopie")
				if not job.is_empty():
					sf.crew.spawn("scoopie", 1, 100, 100, builder, job)
					winners.append(builder)
			assert_eq(winners, [first])
			sf.paid_release = candidate
			assert_true(sf.release_order(bay, "scoopie"))
			sf.paid_release = false
			assert_false(sf.release_order(bay, "scoopie"))
			assert_eq(sf.join_crew("scoopie"), "")
			assert_eq(sf.crew_size("clean"), cap + int(candidate))
			assert_eq(int(GameState.get_currency("parts").to_float()), 0 if candidate else 30)
			print("F192 ",first," candidate=",candidate," clean=",sf.crew_size("clean")," cap=",cap)
