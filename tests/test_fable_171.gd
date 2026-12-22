extends GutTest
## [F171] Night Ferry pickups against the ground of many planet seeds.
## F171_SEEDS="1-300" scans a range and prints every seed with a pickup Lumi cannot walk to.

const FerryGround := preload("res://tools/fable/f171/ferry_ground.gd")


func _seed(planet_seed: int) -> Dictionary:
	var g := FerryGround.new()
	g.build(planet_seed)
	var r := g.report()
	g.free_all()
	return r


func test_scan() -> void:
	var span := OS.get_environment("F171_SEEDS")
	if span == "":
		pass_test("F171_SEEDS=a-b scans a range of seeds")
		return
	var a := int(span.get_slice("-", 0))
	var b := int(span.get_slice("-", 1))
	var tally := {"seeds": 0, "no_road": 0, "all3_home": 0, "none_home": 0, "some_missing": 0, "all3_garden": 0, "bridge_helps": 0, "got3_home": 0, "got0_home": 0, "got3_garden": 0, "moved": 0, "max_moved": 0.0, "lost": 0}
	for s: int in range(a, b + 1):
		var r := _seed(s)
		tally.seeds += 1
		tally.no_road += 0 if r.road else 1
		tally.all3_home += 1 if r.from_home == 3 else 0
		tally.none_home += 1 if r.from_home == 0 else 0
		tally.some_missing += 1 if r.from_home in [1, 2] else 0
		tally.all3_garden += 1 if r.from_garden == 3 else 0
		tally.bridge_helps += 1 if r.with_bridge > r.from_home else 0
		tally.got3_home += 1 if r.got_home == 3 else 0
		tally.got0_home += 1 if r.got_home == 0 else 0
		tally.got3_garden += 1 if r.got_garden == 3 else 0
		for row: Dictionary in r.rows:
			tally.moved += 1 if float(row.moved_m) > 0.0 else 0
			tally.max_moved = maxf(float(tally.max_moved), float(row.moved_m))
			tally.lost += 0 if row.found else 1
		if r.from_home < 3 or r.from_garden < 3 or not r.road:
			var bits: Array[String] = []
			for row: Dictionary in r.rows:
				bits.append("%s %.0f m %s home %d garden %d bridge %d moved %.1f got %s/%s" % [row.id, row.m, "dry" if row.dry else "WATER", row.home, row.garden, row.home_bridge, row.moved_m if row.found else -1.0, row.got_home, row.got_garden])
			print("F171 seed %d road %s from home %d/3 from garden %d/3 placed %d/3 %d/3: %s" % [s, r.road, r.from_home, r.from_garden, r.got_home, r.got_garden, "; ".join(bits)])
	print("F171 tally ", tally)
	assert_gt(int(tally.seeds), 0)
