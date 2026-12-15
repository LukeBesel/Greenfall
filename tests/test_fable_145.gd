extends GutTest
## F145. Feedback loops between sale-funded upgrades, burning capacity and automatic purchases.
## Run: godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_145.gd -gexit
##
## The loop model is systems/fable/f145/loop_model.gd (real prices and rates; the queue and its
## burn time are the F141 prototype and an assumption, see that file). Every comparison below
## holds the seed and all inputs constant and changes one thing.

const Loop := preload("res://systems/fable/f145/loop_model.gd")

var _world: Dictionary


func before_each() -> void:
	_world = GameState.world.duplicate(true)


func after_each() -> void:
	GameState.world = _world


func _closed(r: Dictionary, tag: String) -> void:
	assert_eq(int(r.pressed), int(r.field) + int(r.on_forks) + int(r.in_queue) + int(r.paid_n), "%s: pressed = field + forks + queue + paid" % tag)
	assert_eq((r.faults as Array).size(), 0, "%s: the queue's books close %s" % [tag, str(r.faults)])


func test_throughput_is_the_smallest_of_pressing_carrying_and_burning_and_stays_there() -> void:
	for scale: float in [1.0, 30.0, 60.0]:
		for lvl: int in [1, 3, 5]:
			TrashBin.set_level(lvl)
			var cap: float = Loop.capacity_per_min(scale)
			var line := ""
			for s: int in [1, 2, 3, 4, 6, 9, 12]:
				var h: int = maxi(1, ceili(s / 2.5))
				var r: Dictionary = Loop.run({"scoopies": s, "haulers": h, "bin_level": lvl, "burn_scale": scale, "minutes": 30})
				_closed(r, "scale %.0f level %d S%d" % [scale, lvl, s])
				var supply: float = 2.0 * s
				var carry: float = h * int(r.fork) * 60000.0 / Loop.TRIP_MS
				var expect: float = minf(supply, minf(carry, cap))
				var got: float = Loop.rate(r, 10, 30)
				line += " %d:%.2f" % [s, got]
				assert_almost_eq(got, expect, 0.4, "scale %.0f level %d, %d Scoopies: %.2f bales a minute (expected %.2f)" % [scale, lvl, s, got, expect])
				if supply > cap + 1.0:
					# Over capacity the rest waits in the field; nothing is burned twice or lost.
					assert_gt(int(r.field), int((supply - cap) * 30.0 * 0.75), "the surplus is in the field")
			print("[f145] burn x%.0f level %d, burns %.2f/min; bales/min by Scoopies:%s" % [scale, lvl, cap, line])


func test_a_burst_drains_at_the_bottleneck_rate_and_the_rate_comes_back() -> void:
	# 2 Scoopies (4 bales a minute), 3 Haul Bugs; 200 bales land in the field at minute 10.
	var fast: Dictionary = Loop.run({"scoopies": 2, "haulers": 3, "burn_scale": 1.0, "minutes": 60, "burst_at_min": 10, "burst_bales": 200})
	_closed(fast, "burst, today's speed")
	var carry: float = 3 * int(fast.fork) * 60000.0 / Loop.TRIP_MS  # 20.4 a minute
	assert_almost_eq(Loop.rate(fast, 11, 21), carry, 1.5, "today's burn speed: the burst leaves at the Haul Bugs' rate")
	assert_almost_eq(Loop.rate(fast, 30, 60), 4.0, 0.3, "and the rate is back at 4 a minute")
	assert_lte(int(fast.field), 6, "no pile is left")
	var slow: Dictionary = Loop.run({"scoopies": 2, "haulers": 3, "burn_scale": 30.0, "minutes": 60, "burst_at_min": 10, "burst_bales": 200})
	_closed(slow, "burst, 9 s burn")
	TrashBin.set_level(1)
	var cap: float = Loop.capacity_per_min(30.0)  # 6.67 a minute
	assert_almost_eq(Loop.rate(slow, 12, 60), cap, 0.15, "9 s burn: the burst leaves at the burning rate")
	for m: Array in slow.per_min:
		assert_lte(int(m[0]), ceili(cap), "never more than the incinerator burns in a minute")
	# 200 bales at 6.67 - 4 a minute need 75 minutes: after 50 about a third is still waiting.
	var left: int = int(slow.field) + int(slow.on_forks) + int(slow.in_queue)
	assert_almost_eq(float(left), 200.0 - (cap - 4.0) * 50.0, 15.0, "the pile shrinks by capacity minus supply (%d left)" % left)
	print("[f145] burst of 200: today's speed drains at %.1f/min, pile gone; 9 s burn drains at %.2f/min, %d left after 50 min" % [Loop.rate(fast, 11, 21), Loop.rate(slow, 12, 60), left])


func test_the_cheapest_first_buyer_buys_its_way_into_a_pile() -> void:
	for scale: float in [30.0, 60.0]:
		var by: Dictionary = {}
		for p: String in ["greedy", "balanced", "planned"]:
			var r: Dictionary = Loop.run({"policy": p, "burn_scale": scale, "minutes": 120})
			_closed(r, "%s x%.0f" % [p, scale])
			by[p] = r
			print("[f145] burn x%.0f %-9s after 2 h: %d Scoopies, %d Haul Bugs, incinerator %d, %.1f cubes/min, %.0f earned, %.0f spent, %.0f Parts, %d bales piled, Haul Bug stood %.0f s" % [
				scale, p, r.scoopies, r.haulers, r.bin_level, Loop.cubes_rate(r, 100, 120), r.earned, r.spent, r.parts_spent, r.field, (r.stand_by_min as Array).max() / 1000.0])
		var g: Dictionary = by["greedy"]
		var pl: Dictionary = by["planned"]
		assert_eq(int(g.bin_level), 1, "x%.0f: cheapest first never reaches the incinerator upgrade (a robot is always cheaper)" % scale)
		assert_eq(int(g.scoopies), 9, "it fills the crew instead")
		assert_gt(int(g.field), 500, "and the bales pile up")
		assert_gt(Loop.cubes_rate(pl, 100, 120), Loop.cubes_rate(g, 100, 120) * 1.4, "x%.0f: the planned buyer earns over 40%% more a minute" % scale)
		assert_gt(float(pl.earned), float(g.earned), "and more in total")
		assert_lt(float(pl.spent), float(g.spent), "for less spent")
		assert_lt(float(pl.parts_spent), float(g.parts_spent), "and fewer Parts")
		# Planned: at most one Scoopie more than the incinerator burns for.
		TrashBin.set_level(int(pl.bin_level))
		assert_lt(2.0 * (int(pl.scoopies) - 1), Loop.capacity_per_min(scale), "x%.0f planned: one Scoopie too many at most" % scale)
		assert_lt(int(pl.field), 130, "so the pile grows by under 2 bales a minute")


func test_a_late_signal_overshoots_where_a_known_rate_does_not() -> void:
	# "balanced" reads last minute's use of the chamber; purchases are instant. After the
	# upgrade the reading drops and it buys Scoopie after Scoopie before the next reading.
	var b: Dictionary = Loop.run({"policy": "balanced", "burn_scale": 60.0, "minutes": 120})
	var streak: int = 0
	var best: int = 0
	var last_s: int = -100
	for buy: Array in b.buys:
		if buy[1] == "scoopie":
			streak = streak + 1 if int(buy[0]) - last_s <= 2 else 1
			last_s = int(buy[0])
			best = maxi(best, streak)
	assert_gte(best, 4, "balanced: at least four Scoopies bought within seconds of each other (%d)" % best)
	TrashBin.set_level(int(b.bin_level))
	assert_gt(2.0 * int(b.scoopies), Loop.capacity_per_min(60.0) + 4.0, "and the crew now presses far more than the incinerator burns")
	assert_gt(int(b.field), 150, "so a pile grows")
	var p: Dictionary = Loop.run({"policy": "planned", "burn_scale": 60.0, "minutes": 120})
	assert_lt(int(p.field), 130, "planned: a small pile")
	assert_almost_eq(Loop.rate(p, 100, 120), Loop.rate(b, 100, 120), 0.3, "for the same bales a minute")
	assert_lt(float(p.spent), float(b.spent), "and less spent")


func test_at_todays_burn_speed_the_incinerator_never_limits_the_crew() -> void:
	var by: Dictionary = {}
	for p: String in ["greedy", "planned"]:
		var r: Dictionary = Loop.run({"policy": p, "burn_scale": 1.0, "minutes": 120})
		_closed(r, p)
		by[p] = r
		print("[f145] today's speed %-8s after 2 h: %d Scoopies, %d Haul Bugs, incinerator %d, %.1f cubes/min, %.0f spent, %.0f Parts" % [p, r.scoopies, r.haulers, r.bin_level, Loop.cubes_rate(r, 100, 120), r.spent, r.parts_spent])
		assert_almost_eq(Loop.rate(r, 100, 120), 18.0, 0.4, "%s: a full crew of 9 delivers 18 bales a minute" % p)
		assert_lte(int((r.stand_by_min as Array).max()), 3000, "%s: no Haul Bug stands at the mouth over 3 s" % p)
	# The only waste: cheapest first buys nine Haul Bugs where three carry everything.
	assert_eq(int(by["greedy"].haulers), 9)
	assert_eq(int(by["planned"].haulers), 3)
	assert_gt(float(by["greedy"].parts_spent), float(by["planned"].parts_spent) + 70.0, "six spare Haul Bugs cost 84 Parts")


func test_pricing_at_payout_leaks_at_most_one_queue_of_bales_per_upgrade() -> void:
	# Same run twice: bales priced when accepted (F141) or when paid. The second pays the new
	# price for bales that were waiting when the upgrade was bought.
	for scale: float in [1.0, 30.0, 60.0]:
		var o := {"scoopies": 4, "haulers": 2, "burn_scale": scale, "minutes": 60, "policy": "bin_only", "start_cubes": 200.0, "cap": 4}
		var a: Dictionary = Loop.run(o.merged({"pricing": "accept"}))
		var b: Dictionary = Loop.run(o.merged({"pricing": "payout"}))
		assert_eq(int(a.paid_n), int(b.paid_n), "x%.0f: same bales" % scale)
		assert_eq(str(a.buys), str(b.buys), "same upgrade at the same second")
		assert_eq((a.buys as Array).size(), 1, "one upgrade in the hour")
		var gain: float = float(b.earned) - float(a.earned)
		var per_bale: float = float(a.bale_value) * Hub.trade_mult() * (1.08 - 1.0)
		assert_gt(gain, 0.0, "x%.0f: paying at payout pays more (%.3f cubes)" % [scale, gain])
		assert_lte(gain, 8.0 * per_bale + 0.001, "but never more than a full queue of 8 bales at the price step")
		print("[f145] burn x%.0f: pricing at payout pays %.3f cubes more per upgrade (%.0f waiting bales x %.3f)" % [scale, gain, gain / per_bale, per_bale])


func test_after_an_outage_the_loop_returns_to_its_old_rhythm() -> void:
	# 9 Scoopies (18 a minute), 4 Haul Bugs, the incinerator burns 20 a minute; power is off
	# for 2 minutes from minute 10. 36 bales pile up and leave at 2 a minute: 18 minutes.
	var o := {"scoopies": 9, "haulers": 4, "burn_scale": 10.0, "minutes": 90}
	var base: Dictionary = Loop.run(o)
	var cut: Dictionary = Loop.run(o.merged({"outage_at_min": 10, "outage_s": 120}))
	_closed(base, "no outage")
	_closed(cut, "outage")
	assert_lte(int((base.stand_by_min as Array).max()), 1000, "without the outage no Haul Bug stands for more than a second")
	assert_gt(int((cut.stand_by_min as Array).slice(10, 14).max()), 100000, "through it they stand")
	var calm_from: int = -1
	for i: int in range(89, 9, -1):
		if int(cut.stand_by_min[i]) > 5000:
			calm_from = i + 1
			break
	assert_lte(calm_from, 12 + 18 + 3, "standing ends within the predicted 18 minutes (minute %d)" % calm_from)
	assert_gte(calm_from, 12 + 18 - 6, "and not much sooner: the pile really leaves at capacity minus supply")
	assert_lte(int((cut.stand_by_min as Array).slice(calm_from).max()), 1000, "afterwards as before: under a second")
	assert_almost_eq(Loop.rate(cut, 60, 90), Loop.rate(base, 60, 90), 0.1, "the same rate afterwards")
	assert_almost_eq(float(cut.paid_n), float(base.paid_n), 8.0, "and the same bales paid by the end")
	print("[f145] 2 min outage at 90%% load: Haul Bugs stand until minute %d, then no more than a second; %d bales paid against %d" % [calm_from, cut.paid_n, base.paid_n])
