extends GutTest
## [F046] A Haul Bug's pickup order on a concave bank: the road it drives, not the straight
## line. ReachQueue (systems/fable/f046) against the game's own SphereCrew on painted lakes.
## The comparison table: F046_REPORT=1 (tools/fable/f046/compare.sh).

const BankLab := preload("res://tools/fable/f046/bank_lab.gd")
const ReachQueue := preload("res://systems/fable/f046/reach_queue.gd")

var lab: BankLab


func before_each() -> void:
	lab = BankLab.new()


func after_each() -> void:
	if lab.crew != null and is_instance_valid(lab.crew):
		lab.close()


func test_straight_line_is_kept_where_no_water_lies_between() -> void:
	lab.build("inlet", true)
	var q := lab.crew.reach
	var a := lab.point(-100.0, 0.0)
	var b := lab.point(20.0, 200.0)
	assert_false(q.water_between(a, b))
	assert_almost_eq(q.land_m(lab.crew.grid.cell_at(a), a, lab.crew.grid.cell_at(b), b), a.angle_to(b) * lab.crew.surface.radius, 0.01)
	assert_eq(q.built, 0, "no flood for a dry line")


func test_across_the_inlet_is_the_road_round_its_end() -> void:
	lab.build("inlet", true)
	var q := lab.crew.reach
	var yard := lab.point(0.0, 0.0)
	var far := lab.point(110.0, 150.0)
	assert_true(q.water_between(yard, far))
	var straight := yard.angle_to(far) * lab.crew.surface.radius
	var land := q.land_m(lab.crew.grid.cell_at(yard), yard, lab.crew.grid.cell_at(far), far)
	# Round the north end (60 m up, 50 m of water plus its bank across, 210 m down).
	assert_gt(land, straight * 1.6, "%.0f m by road, %.0f m straight" % [land, straight])
	assert_lt(land, 520.0)
	# The same figure as the route the crew really plans, hex centre to hex centre.
	var path := lab.crew.route(lab.crew.grid.cell_at(yard), lab.crew.grid.cell_at(far), "haul")
	var along := 0.0
	for i: int in range(1, path.size()):
		along += lab.crew.grid.distance_m(path[i - 1], path[i])
	assert_almost_eq(land, along, along * 0.03, "field %.0f m, planned route %.0f m" % [land, along])
	var back := q.land_m(lab.crew.grid.cell_at(far), far, lab.crew.grid.cell_at(yard), yard)
	assert_almost_eq(back, land, 0.5, "one field serves both directions")
	assert_eq(q.built, 1)


func test_a_bale_no_land_way_leads_to_is_not_queued() -> void:
	lab.build("open", true)
	var grid := lab.crew.grid
	# An island: a ring of water round a patch of land 200 m east.
	var mid := grid.cell_at(lab.point(200.0, 0.0))
	for c: int in grid.cells_around(mid, 4):
		if grid.distance_m(c, mid) > 40.0:
			lab.crew.cells.state[c] = 5
	lab.add_bale(grid.centers[mid])
	var near := lab.add_bale(lab.point(-120.0, 30.0))
	var driver := lab.crew.spawn("haulbug", 0, BankLab.HOME, BankLab.HOME)
	var q := lab.crew.reach.queue(driver)
	assert_eq(q.size(), 1)
	assert_eq(int(q[0]["id"]), near)
	assert_true(lab.crew._find_haul(driver, BankLab.HOME))
	assert_eq(int(driver["bale"]), near)


func test_empty_driver_takes_the_near_bank_before_the_bale_across_the_water() -> void:
	# 95 m straight across the inlet (about 330 m by road) against 140 m on the yard's bank.
	for land: bool in [false, true]:
		lab.build("inlet", land)
		var across := lab.add_bale(lab.point(95.0, 10.0))
		var same_bank := lab.add_bale(lab.point(-10.0, 140.0))
		var driver := lab.crew.spawn("haulbug", 0, BankLab.HOME, BankLab.HOME)
		assert_true(lab.crew._find_haul(driver, BankLab.HOME))
		if land:
			assert_eq(int(driver["bale"]), same_bank, "by road the yard's bank is nearer")
			var q := lab.crew.reach.queue(driver)
			assert_eq(q.size(), 1, "the claimed bale is off the queue")
			assert_gt(float(q[0]["land_m"]), float(q[0]["straight_m"]) * 1.5)
		else:
			assert_eq(int(driver["bale"]), across, "the game today: the straight line picks the far bank")
		lab.close()


func test_loaded_driver_does_not_count_the_far_bank_as_on_the_way_home() -> void:
	# Aboard: one bale, standing on the yard's bank 200 m down the inlet. A bale straight
	# across (60 m, a "detour" of about 80 m by the straight line) or one 90 m back toward
	# the yard on its own bank (no detour at all by road).
	for land: bool in [false, true]:
		lab.build("inlet", land)
		var across := lab.add_bale(lab.point(100.0, 200.0))
		var homeward := lab.add_bale(lab.point(-60.0, 150.0))
		var at := lab.point(20.0, 200.0)
		var driver := lab.crew.spawn("haulbug", 0, lab.crew.grid.cell_at(at), BankLab.HOME, "", "", at)
		(driver["carry"] as Array).append(10.0)
		assert_true(lab.crew._find_haul(driver, lab.crew.unit_cell(driver)))
		assert_eq(int(driver["bale"]), homeward, "land order %s" % land)
		lab.close()
	# The same stand, but the far-bank bale is the only close one by the straight line.
	var picks: Array[int] = []
	var ids: Array[int] = []
	for land: bool in [false, true]:
		lab.build("inlet", land)
		ids = [lab.add_bale(lab.point(95.0, 215.0)), lab.add_bale(lab.point(-90.0, 300.0))]
		var at := lab.point(25.0, 215.0)
		var driver := lab.crew.spawn("haulbug", 0, lab.crew.grid.cell_at(at), BankLab.HOME, "", "", at)
		(driver["carry"] as Array).append(10.0)
		assert_true(lab.crew._find_haul(driver, lab.crew.unit_cell(driver)))
		picks.append(int(driver["bale"]))
		lab.close()
	assert_eq(picks[0], ids[0], "the game today: 70 m straight wins, about 600 m of road with a load aboard")
	assert_eq(picks[1], ids[1], "by road the bale farther down its own bank is the smaller detour")


func test_open_ground_plays_exactly_as_the_game_does() -> void:
	var a := lab.play("open", false, 2, 0, 18, 7)
	lab = BankLab.new()
	var b := lab.play("open", true, 2, 0, 18, 7)
	assert_true(a.done and b.done)
	assert_eq(b.order, a.order, "no water: the same pickups in the same order")
	assert_almost_eq(float(b.seconds), float(a.seconds), 0.01)
	assert_eq(int(b.fields), 0, "and not one flood")


func test_spit_between_two_arms_of_water_is_hauled_over_fewer_metres() -> void:
	# One driver and a pile left by a long sweep on both sides of the horseshoe: the case the
	# 12-seed table (docs/fable/F046.md) shows a real gain for. Greedy orders vary by seed (8 of
	# 12 better, 4 a little worse): the claim is the sum over four seeds, not every one. Bales
	# that appear while the driver works, or two drivers, show no gain: not claimed here.
	var line := [0.0, 0.0]
	var road := [0.0, 0.0]
	for s: int in [101, 118, 135, 169]:
		var a := lab.play("horseshoe", false, 1, 0, 30, s)
		lab = BankLab.new()
		var b := lab.play("horseshoe", true, 1, 0, 30, s)
		lab = BankLab.new()
		assert_true(a.done and b.done, "both orders deliver every bale")
		assert_eq(float(a.no_route_s) + float(b.no_route_s), 0.0, "neither order is ever without a route")
		line[0] += float(a.metres)
		line[1] += float(a.wait_s)
		road[0] += float(b.metres)
		road[1] += float(b.wait_s)
	assert_lt(road[0], line[0] * 0.92, "%.0f m by road order, %.0f m by the straight line" % [road[0], line[0]])
	assert_lt(road[1], line[1] * 0.9, "bales reach the scale sooner on average")


func test_report() -> void:
	if OS.get_environment("F046_REPORT") == "":
		pass_test("table off (F046_REPORT=1 prints it)")
		return
	print("[f046] shape drivers mode seed | order | done seconds metres first_s mean_wait_s trips worst_trip_m no_route_s fields flooded")
	var sums: Dictionary = {}
	var seeds: Array[int] = [11, 23, 37, 58, 71]
	if OS.get_environment("F046_SEEDS") != "":
		seeds.clear()
		for i: int in int(OS.get_environment("F046_SEEDS")):
			seeds.append(101 + 17 * i)
	var n := float(seeds.size())
	for shape: String in ["inlet", "horseshoe", "bay", "open"]:
		for drivers: int in [1, 2]:
			for every: float in [0.0, 12.0]:
				for s: int in seeds:
					for land: bool in [false, true]:
						lab = BankLab.new()
						var r := lab.play(shape, land, drivers, 0, 30, s, every)
						var key := "%s %d %s" % [shape, drivers, "stream" if every > 0.0 else "pile"]
						print("[f046] %s %d | %s | %s %.0f %.0f %.0f %.0f %d %.0f %.0f %d %d" % [key, s, "road" if land else "line",
							r.done, r.seconds, r.metres, r.first_s, r.wait_s, r.trips, r.worst_trip_m, r.no_route_s, r.fields, r.flooded])
						var acc: Array = sums.get(key, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
						var o := 4 if land else 0
						acc[o] += float(r.seconds)
						acc[o + 1] += float(r.metres)
						acc[o + 2] += float(r.wait_s)
						acc[o + 3] += float(r.no_route_s)
						if land:
							acc[8] += float(r.flood_ms)
							acc[9] = maxf(acc[9], float(r.worst_flood_ms))
						sums[key] = acc
	print("[f046] MEAN of %d seeds | line: seconds metres wait no_route | road: seconds metres wait no_route | metres saved, wait saved | flood ms per run, worst single flood ms" % seeds.size())
	for key: String in sums:
		var v: Array = sums[key]
		print("[f046] MEAN %s | %.0f %.0f %.0f %.0f | %.0f %.0f %.0f %.0f | %.1f%% %.1f%% | %.0f %.1f" % [key, v[0] / n, v[1] / n, v[2] / n, v[3] / n,
			v[4] / n, v[5] / n, v[6] / n, v[7] / n, 100.0 * (1.0 - v[5] / maxf(v[1], 1.0)), 100.0 * (1.0 - v[6] / maxf(v[2], 1.0)), v[8] / n, v[9]])
	pass_test("table printed")
