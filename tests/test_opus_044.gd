extends GutTest
## [O044] Early play on the real Bellford ground (Lift I's 80 m clear, bridge down, robots hired
## through the first hour): today's nearest-to-the-robot search against city-outward selection
## (systems/opus/o044/o044_crew.gd, F023's rule with band 2). Independent pick ledger in
## tools/opus/o044/early_probe.gd.

const Probe := preload("res://tools/opus/o044/early_probe.gd")

var _head: Dictionary
var _out: Dictionary


func before_all() -> void:
	for pol: String in ["head", "outward"]:
		var p := Probe.new()
		p.build(self, 1, pol, 2)
		p.run(4000.0)
		if pol == "head":
			_head = p.row()
		else:
			_out = p.row()
		p.finish()


func test_today_never_takes_a_far_tile_while_nearer_work_is_free() -> void:
	assert_gt(int(_head["picks"]), 60, "the crew worked")
	assert_eq(int(_head["far"]), 0, "no pick 3+ land steps beyond the nearest free tile")


func test_today_wanders_out_and_leaves_the_city_dirty() -> void:
	assert_gt(float(_head["behind_share"]), 0.5, "most picks lie 3+ rings outside the innermost free ring")
	assert_gt(int(_head["max_behind"]), 10, "robots drift 10+ rings out while the city has free work")
	assert_gt(float(_head["left_behind"]), 60.0, "on average many dirty tiles sit behind the front")
	assert_lt(float((_head["band_clean"] as Array)[1]), 0.0, "rings 5 to 10 still dirty at 4000 s")


func test_outward_finishes_the_city_first_for_little_lost_work() -> void:
	assert_eq(int(_out["behind"]), 0, "no pick more than 2 rings outside the innermost free ring")
	assert_lte(int(_out["max_behind"]), 2)
	assert_lt(float(_out["left_behind"]), float(_head["left_behind"]) * 0.25)
	var rings_10 := float((_out["band_clean"] as Array)[1])
	assert_true(rings_10 > 0.0 and rings_10 < 4000.0, "rings 5 to 10 clean within 4000 s (%.0f s)" % rings_10)
	assert_gte(int(_out["cleaned_60"]), int(int(_head["cleaned_60"]) * 0.85), "tiles in the first hour within 15%")
	assert_lt(float(_out["idle_clean_s"]), float(_head["idle_clean_s"]) * 1.3 + 30.0, "no extra waiting")
	assert_lt(float(_out["drive_clean_per_tile"]), float(_head["drive_clean_per_tile"]) * 1.6, "driving per tile bounded")
