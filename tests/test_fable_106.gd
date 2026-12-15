extends GutTest
## F106: a painted cleaning order away from the patch a crew has just
## finished. Reproduces the long wait, and holds the bounded-service
## prototype (systems/fable/f106/bounded_service.gd, not wired) to its bound
## on the real SphereCrew.

const Probe := preload("res://tools/fable/f106/wait_probe.gd")
const Policy := preload("res://systems/fable/f106/bounded_service.gd")

var _g: SphereGrid


func before_all() -> void:
	_g = Probe.new_grid()


func _run(policy: String, layout: Dictionary, rng_seed: int = 106, limit_s: float = 5400.0) -> Probe:
	var p := Probe.new()
	add_child_autofree(p.build(_g, policy, rng_seed))
	p.lay_out(layout)
	p.run(limit_s)
	return p


func _layout(team: Array, near: int, islands: Array, junk_seed: int = 7, limit: int = 0) -> Dictionary:
	return {"near": near, "islands": islands, "crew": team, "haulers": 0, "limit": limit, "junk_seed": junk_seed}


## One tile of a Mk I Scoopie, the slowest cleaner: the longest a cleaner
## that has been sent for can still be busy.
func _tile_s(p: Probe) -> float:
	return p.crew.units_per(Probe.HUB) / CrewRate.unit_rate("scoopie", 0)


func _random(kind: String, s: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = s * 7919 + kind.hash()
	return Probe.random_layout(rng, kind == "mixed", kind == "lone")


func test_the_first_stay_rule_keeps_a_far_order_waiting_over_twenty_minutes() -> void:
	var p := _run("sweep_all", _layout([["scoopie", 0], ["scoopie", 0]], 2, [[8, 2]]))
	assert_gt(p.row()["wait"][0], 1200.0, "nobody comes while ground beside the patch is left")
	assert_gt(p.starve_max_s, 1200.0)


func test_the_base_still_leaves_an_island_alone_for_twenty_minutes() -> void:
	# Mixed seed 36 of the measurement: two cleaners, three islands. One is freed when the
	# patch closes; the other sweeps on while two islands stand open.
	var layout := _random("mixed", 36)
	var head := _run("head", layout, 36)
	assert_gt(head.starve_max_s, 1200.0, "an island waits while a cleaner sweeps unpainted ground")
	var bounded := _run("bounded", layout, 36)
	assert_lt(bounded.starve_max_s, head.starve_max_s / 4.0)
	for i: int in bounded.islands.size():
		assert_lt(bounded.done[i], 5400.0 + bounded.close_t, "every island is finished")


func test_no_island_waits_past_the_bound_while_a_cleaner_sweeps() -> void:
	var worst := 0.0
	var tile := 0.0
	for kind: String in ["lone", "same", "mixed"]:
		for s: int in [3, 5, 12, 25, 36]:
			var p := _run("bounded", _random(kind, s), s, 3000.0)
			tile = _tile_s(p)
			worst = maxf(worst, p.starve_max_s)
			assert_true(p.orders_done(), "%s seed %d: every island finished" % [kind, s])
	# The bound, one check interval, and the tile the chosen cleaner had started.
	assert_lte(worst, 90.0 + 1.0 + tile + 1.0, "longest wait with a sweeper about: %.1f s (tile %.1f s)" % [worst, tile])


func test_a_lone_cleaner_goes_at_once_and_is_not_held_for_a_neighbour() -> void:
	var layout := _layout([["scoopie", 0]], 1, [[8, 2]])
	var head := _run("head", layout)
	var bounded := _run("bounded", layout)
	var tile := _tile_s(head)
	assert_gt(head.row()["wait"][0], tile * 0.5, "the base takes one unpainted neighbour first")
	assert_lt(bounded.row()["wait"][0], 2.0)
	assert_lt(bounded.row()["done"][0], head.row()["done"][0])


func test_the_cleaner_that_arrives_soonest_is_the_one_released() -> void:
	var p := Probe.new()
	add_child_autofree(p.build(_g, "head", 1))
	var far: int = _g.cells_around(Probe.HUB, 8)[-1]
	p.crew.set_zone_cell("clean", far, true)
	var slow := p.crew.spawn("scoopie", 0, _g.neighbors(Probe.HUB)[0], Probe.HUB)
	var quick := p.crew.spawn("scoopie", 3, Probe.HUB, Probe.HUB)
	var near_one := p.crew.spawn("scoopie", 0, _g.cells_around(far, 3)[-1], Probe.HUB)
	var area := {Probe.HUB: true}
	assert_eq(Policy.pick_release(p.crew, [slow, quick], area, Probe.HUB), [quick], "the faster of two at the same place")
	assert_eq(Policy.pick_release(p.crew, [slow, quick, near_one], area, Probe.HUB), [near_one], "the one already close")
	p.crew.set_zone_cell("clean", far, false)
	assert_eq(Policy.pick_release(p.crew, [slow, quick], area, Probe.HUB), [], "nothing open: nobody leaves")


func test_the_split_follows_the_work_and_keeps_one_cleaner_local() -> void:
	var p := Probe.new()
	add_child_autofree(p.build(_g, "head", 1))
	var far: int = _g.cells_around(Probe.HUB, 8)[-1]
	var island: Array[int] = [far]
	for nb: int in _g.neighbors(far):
		island.append(nb)
	for c: int in island:
		p.crew.set_zone_cell("clean", c, true)
	var small := {Probe.HUB: true}
	var big := {}
	for c: int in _g.cells_around(Probe.HUB, 4):
		big[c] = true
	var orders := Policy.open_orders(p.crew, Probe.HUB)
	assert_eq(orders.size(), island.size())
	assert_eq(Policy.release_count(p.crew, 4, orders, small, Probe.HUB), 3, "most of the work is far: all but one go")
	assert_eq(Policy.release_count(p.crew, 4, orders, big, Probe.HUB), 1, "most of the work is here: one goes")
	assert_eq(Policy.release_count(p.crew, 1, orders, big, Probe.HUB), 1, "a lone cleaner goes")
	assert_eq(Policy.release_count(p.crew, 4, orders, small, Probe.HUB, false), 4)
	p.crew.set_zone_count("clean", 2, Probe.HUB)
	assert_eq(Policy.release_count(p.crew, 4, orders, small, Probe.HUB), 2, "the player's robot count for the order holds")


func test_released_cleaners_come_back_for_the_ground_beside_the_patch() -> void:
	var layout := _layout([["scoopie", 1], ["scoopie", 1], ["scoopie", 1]], 2, [[7, 1]])
	var first := _run("orders_first", layout)
	var bounded := _run("bounded", layout)
	assert_true(bounded.orders_done())
	assert_gte(bounded.near_clean_t, 0.0, "the sweep that was owed is finished")
	assert_true(first.near_clean_t < 0.0 or bounded.near_clean_t <= first.near_clean_t, "leaving for good is not quicker beside the patch")
	assert_true(bounded.policy.debts.is_empty())


func test_the_players_robot_count_is_not_exceeded() -> void:
	var layout := _layout([["scoopie", 0], ["scoopie", 0], ["scoopie", 0], ["scoopie", 0]], 3, [[7, 3], [8, 3]], 11, 1)
	var head := _run("head", layout, 106, 2400.0)
	var bounded := _run("bounded", layout, 106, 2400.0)
	assert_lte(bounded.max_on_paint, maxi(head.max_on_paint, 1), "no more cleaners on painted tiles than the base sends")


func test_nothing_is_left_held_and_the_policy_keeps_no_stale_plan() -> void:
	for s: int in [2, 9]:
		var p := _run("bounded", _random("mixed", s), s, 6000.0)
		for c: int in p.crew._claimed:
			var owner := ""
			for u: Dictionary in p.crew.units:
				if int(u["job"]) == c:
					owner = str(u["name"])
			assert_eq(owner, str(p.crew._claimed[c]), "tile %d is held by the cleaner working it" % c)
		assert_true(p.policy._pending.is_empty())
		assert_true(p.policy._unattended.is_empty())


func test_continue_mid_wait_still_serves_every_island() -> void:
	var layout := _layout([["scoopie", 0], ["scoopie", 0]], 2, [[7, 2], [8, 2], [9, 1]], 5)
	var p := Probe.new()
	add_child_autofree(p.build(_g, "bounded", 106))
	p.lay_out(layout)
	while p.close_t < 0.0 and p.t < 2000.0:
		p.tick()
	for i: int in 120:
		p.tick()  # 30 s into the wait: zero and partial progress on the islands
	p.crew.from_dict(JSON.parse_string(JSON.stringify(p.crew.to_dict())))
	p.policy = Policy.new().attach(p.crew)  # the policy saves nothing: a fresh one after Continue
	p.run(4000.0)
	assert_true(p.orders_done(), "all three islands finished after the reload")
	assert_lte(p.starve_max_s, 90.0 + 2.0 + _tile_s(p))
	assert_true(p.crew.zone_for("clean", Probe.HUB).is_empty())


func test_new_paint_still_calls_the_sweepers_at_once() -> void:
	var p := Probe.new()
	add_child_autofree(p.build(_g, "bounded", 106))
	p.lay_out(_layout([["scoopie", 0], ["scoopie", 0]], 2, []))
	while p.close_t < 0.0 and p.t < 2000.0:
		p.tick()
	for i: int in 40:
		p.tick()
	var far: int = _g.cells_around(Probe.HUB, 7)[-1]
	p.crew.set_zone_cell("clean", far, true)
	var t0 := p.t
	while p.crew.cells.is_dirty(far) and p.t - t0 < 600.0:
		p.tick()
	assert_false(p.crew.cells.is_dirty(far), "the new order is done")
	assert_lt(p.t - t0, _tile_s(p) * 2.0 + 120.0)
