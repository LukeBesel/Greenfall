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
	assert_gt(float(_head["behind_share"]), 0.2, "many picks lie 3+ rings outside the innermost free ring")
	assert_gte(int(_head["max_behind"]), 6, "robots drift 6+ rings out while the city has free work")
	assert_gt(float(_head["left_behind"]), 40.0, "on average many dirty tiles sit behind the front")


func test_outward_finishes_the_city_first_for_little_lost_work() -> void:
	assert_eq(int(_out["behind"]), 0, "no pick more than 2 rings outside the innermost free ring")
	assert_lte(int(_out["max_behind"]), 2)
	assert_lt(float(_out["left_behind"]), float(_head["left_behind"]) * 0.4, "far fewer tiles left behind")
	assert_gte(int(_out["cleaned_60"]), int(int(_head["cleaned_60"]) * 0.85), "tiles in the first hour within 15%")
	assert_lt(float(_out["idle_clean_s"]), float(_head["idle_clean_s"]) * 1.3 + 30.0, "no extra waiting")
	assert_lt(float(_out["drive_clean_per_tile"]), float(_head["drive_clean_per_tile"]) * 1.6, "driving per tile bounded")


## [rev 2] O027 found outward cost 20% of the cleaning on sparse late Rime ground (10% of the land
## dirty). With under 20% of the yard's land still free work, the rule keeps today's pick.
func test_sparse_ground_keeps_todays_pick() -> void:
	var rows := {}
	for pol: String in ["head", "outward"]:
		var p := Probe.new()
		p.build(self, 3, pol, 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var cells: Array = p.allowed.keys()
		cells.sort()
		for c: int in cells:
			if p.crew.cells.is_dirty(c) and rng.randf() > 0.1:
				p.crew.cells.set_junk(c, 0.0)  # a sparse late yard: one dirty tile in ten left
		p.lumi_every = 0.0
		p.run(1800.0)
		rows[pol] = {"picks": p.picks_n, "cleaned": p.cleaned_by_crew, "moves": int(p.crew.get("outward_moves")) if pol == "outward" else 0,
			"skips": int(p.crew.get("sparse_skips")) if pol == "outward" else 0}
		p.finish()
	assert_gt(int(rows.head.picks), 10, "the crew worked")
	assert_gt(int(rows.outward.skips), 0, "the guard saw sparse ground")
	assert_eq(int(rows.outward.moves), 0, "no pick swapped for a tile nearer the city")
	assert_eq(int(rows.outward.cleaned), int(rows.head.cleaned), "same work as today")
