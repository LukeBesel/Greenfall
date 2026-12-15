extends GutTest
## F144. Queue discipline at the incinerator under Haul Bug convoys and Lumi's deliveries.
## Run: godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_144.gd -gexit
##
## Real numbers used: the Mk I Haul Bug fork (SphereRobotKinds.bale_limit), the value of a crew
## bale (CrewRate.units_value through tools/fable/f141/intake_stream.gd) and the feed interval of
## the level 1 incinerator (TrashBin.feed_interval). The queue, its 1 s burn and its 8 places
## are the F141 prototype; nothing here exists in the game yet.

const Convoy := preload("res://tools/fable/f144/convoy.gd")
const Fair := preload("res://systems/fable/f144/fair_intake.gd")
const BURN := 1000
const CAP := 8
const RESERVE := 1
const AUTO_RESERVE := 2
const SLACK := 2 * Convoy.TICK_MS

var _world: Dictionary


func before_each() -> void:
	_world = GameState.world.duplicate(true)
	TrashBin.set_level(1)


func after_each() -> void:
	GameState.world = _world


func _row(tag: String, d: String, r: Dictionary) -> void:
	print("[f144] %-22s %-14s Lumi stands %6.1f s, last throw paid %6.1f s | Haul Bug loaded worst %6.1f s, at the mouth worst %6.1f s | robot bale in queue worst %6.1f s" % [
		tag, d, Convoy.worst(r.lumi_stand_ms) / 1000.0, Convoy.last_manual(r) / 1000.0, Convoy.worst(r.hauler_stand_ms) / 1000.0,
		Convoy.worst(r.hauler_head_ms) / 1000.0, Convoy.worst(r.auto_wait_ms) / 1000.0])


func _closed(r: Dictionary, tag: String) -> void:
	assert_eq(int(r.paid), int(r.offered), "%s: every bale is paid" % tag)
	assert_eq(int(r.paid_twice), 0, "%s: none twice" % tag)
	assert_eq((r.faults as Array).size(), 0, "%s: the books close %s" % [tag, str(r.faults)])
	assert_false(r.has("gave_up"), "%s: the run ends" % tag)


## Throw number n of a visit is paid within (2n + 1) burns of Lumi's arrival: the bale in the
## chamber, then at worst one robot bale before each of his.
func _manual_bound(n: int) -> int:
	return BURN * (2 * n + 1) + SLACK


## The Haul Bug at the mouth empties its fork within this, whatever Lumi does: each robot bale
## burns after at most `max_run` throws, and at first up to capacity - reserve - auto_reserve
## robot places may be given over to throws before the robots are down to their kept places.
func _head_bound(fork: int, max_run: int) -> int:
	return BURN * (1 + (fork + CAP - RESERVE - AUTO_RESERVE) * (max_run + 1)) + SLACK


func test_in_one_line_lumi_waits_for_the_whole_convoy_and_reserved_does_not_care_how_big_it_is() -> void:
	for sd: int in [1, 2, 3]:
		var line_stand: Array = []
		for haulers: int in [4, 8, 16, 32]:
			var by: Dictionary = {}
			for d: String in ["line", "fifo", "manual_first", "reserved"]:
				var r: Dictionary = Convoy.run({"discipline": d, "haulers": haulers, "seed": sd})
				by[d] = r
				_closed(r, "%s %d haulers seed %d" % [d, haulers, sd])
				if sd == 1:
					_row("%d Haul Bugs, 5 throws" % haulers, d, r)
			line_stand.append(Convoy.worst(by["line"].lumi_stand_ms))
			# Strict order of arrival: Lumi stands for most of the convoy's burn time.
			var convoy_ms: int = haulers * int(by["line"].fork) * BURN
			assert_gt(Convoy.worst(by["line"].lumi_stand_ms), int(convoy_ms * 0.5), "line, %d haulers: Lumi stands behind the convoy" % haulers)
			# Reserved: each throw inside its bound, at every convoy size.
			for p: Array in by["reserved"].manual_paid:
				assert_lte(int(p[1]), _manual_bound(int(p[0])), "reserved, %d haulers seed %d: throw %d paid in %d ms" % [haulers, sd, p[0], p[1]])
			assert_lte(Convoy.last_manual(by["reserved"]), _manual_bound(5), "reserved: five throws paid within 11 burns")
			# The convoy pays for it with one place and five burns, no more.
			var extra: int = Convoy.worst(by["reserved"].hauler_stand_ms) - Convoy.worst(by["line"].hauler_stand_ms)
			assert_lte(extra, BURN * (5 + RESERVE) + SLACK, "reserved, %d haulers: the last Haul Bug is at most six burns later than with Lumi behind it (%d ms)" % [haulers, extra])
		assert_gt(int(line_stand[3]), 150000, "line, 32 haulers: Lumi stands over 150 s")
		assert_true(line_stand[0] < line_stand[1] and line_stand[1] < line_stand[2] and line_stand[2] < line_stand[3], "line: the wait grows with the convoy %s" % str(line_stand))


func test_throws_first_starves_the_oldest_hauler_for_as_long_as_lumi_keeps_throwing() -> void:
	# One convoy of 8; Lumi arrives 5 s in with a long delivery (a chest of 30, 120, 480 bales).
	for chest: int in [30, 120, 480]:
		for d: Array in [["fifo", 2], ["manual_first", 2], ["reserved", 0]]:
			var r: Dictionary = Convoy.run({"discipline": d[0], "auto_reserve": d[1], "chest": chest})
			_closed(r, "%s/%d chest %d" % [d[0], d[1], chest])
			_row("8 Haul Bugs, %d throws" % chest, "%s/%d" % d, r)
			# The Haul Bug at the mouth stands there for nearly the whole of Lumi's delivery.
			assert_gt(Convoy.worst(r.hauler_head_ms), int(chest * BURN * 0.9), "%s/%d, %d throws: the Haul Bug at the mouth waits for all of them" % [d[0], d[1], chest])
		# With throws first the starving is inside the queue too: a robot bale already
		# accepted waits for every one of Lumi's.
		var mf: Dictionary = Convoy.run({"discipline": "manual_first", "chest": chest})
		assert_gt(Convoy.worst(mf.auto_wait_ms), chest * BURN, "manual_first, %d throws: an accepted robot bale waits them out" % chest)


func test_reserved_with_places_kept_for_robots_bounds_both_waits() -> void:
	var heads: Array = []
	for chest: int in [30, 120, 480]:
		var r: Dictionary = Convoy.run({"discipline": "reserved", "chest": chest})
		_closed(r, "reserved chest %d" % chest)
		_row("8 Haul Bugs, %d throws" % chest, "reserved/2", r)
		heads.append(Convoy.worst(r.hauler_head_ms))
		assert_lte(Convoy.worst(r.hauler_head_ms), _head_bound(int(r.fork), 2), "reserved, %d throws: the Haul Bug at the mouth is done within the bound" % chest)
		assert_lte(Convoy.worst(r.auto_wait_ms), BURN * (1 + (CAP - RESERVE) * 3) + SLACK, "reserved, %d throws: an accepted robot bale burns within 22 burns" % chest)
		for p: Array in r.manual_paid:
			assert_lte(int(p[1]), _manual_bound(int(p[0])), "reserved, %d throws: throw %d paid in %d ms" % [chest, p[0], p[1]])
		# What it costs Lumi: his delivery takes at most half as long again (two of three burns).
		assert_lte(Convoy.worst(r.lumi_stand_ms), chest * BURN * 3 / 2 + 2 * BURN, "reserved, %d throws: Lumi is done within 1.5 burns a throw" % chest)
	assert_eq(int(heads[0]), int(heads[2]), "the oldest Haul Bug's wait is the same after 30 and 480 throws")
	assert_eq(int(heads[1]), int(heads[2]), "and after 120")
	assert_lt(int(heads[2]), 20000, "measured: under 20 s")


func test_max_run_trades_lumi_time_for_hauler_time() -> void:
	var lumi: Array = []
	var head: Array = []
	for mr: int in [1, 2, 4, 8]:
		var r: Dictionary = Convoy.run({"max_run": mr, "chest": 60})
		_closed(r, "max_run %d" % mr)
		_row("max_run %d, 60 throws" % mr, "reserved/2", r)
		lumi.append(Convoy.worst(r.lumi_stand_ms))
		head.append(Convoy.worst(r.hauler_head_ms))
		assert_lte(Convoy.worst(r.hauler_head_ms), _head_bound(int(r.fork), mr), "max_run %d: inside the bound" % mr)
	for i: int in 3:
		assert_gt(int(lumi[i]), int(lumi[i + 1]), "a longer run of throws is faster for Lumi %s" % str(lumi))
		assert_lt(int(head[i]), int(head[i + 1]), "and slower for the Haul Bug at the mouth %s" % str(head))


func test_ten_minutes_of_convoys_and_visits_pay_every_bale_once_in_every_discipline() -> void:
	for d: Array in [["line", 2], ["fifo", 2], ["manual_first", 2], ["reserved", 0], ["reserved", 2]]:
		for sd: int in [1, 7]:
			var r: Dictionary = Convoy.run({"discipline": d[0], "auto_reserve": d[1], "convoys": 10, "visits": 13, "lumi_every_ms": 45000, "seed": sd})
			_closed(r, "%s/%d seed %d" % [d[0], d[1], sd])
			if sd == 1:
				_row("10 convoys, 13 visits", "%s/%d" % d, r)
			if d[0] == "reserved" and d[1] == 2:
				for p: Array in r.manual_paid:
					assert_lte(int(p[1]), _manual_bound(int(p[0])), "throw %d paid in %d ms" % [p[0], p[1]])


func test_a_save_in_the_middle_keeps_the_turn_order() -> void:
	var order := func(save_at: int) -> Array:
		var q := Fair.new()
		q.discipline = "reserved"
		q.capacity = CAP
		q.burn_ms = BURN
		var paid: Array = []
		var pay := func(e: Dictionary) -> void: paid.append(e["id"])
		for i: int in 40:
			q.offer({"id": "m%02d" % i, "grams": 8000, "value": 20.0, "source": Fair.MANUAL})
			q.offer({"id": "a%02d" % i, "grams": 15000, "value": 1.7, "source": Fair.AUTO})
			q.step(700, pay)
			if i == save_at:
				var text: String = JSON.stringify(q.to_dict())
				q = Fair.new()
				q.from_dict(JSON.parse_string(text))
		q.step(60000, pay)
		assert_eq(q.faults().size(), 0, "books close (save at %d)" % save_at)
		return paid
	var plain: Array = order.call(-1)
	assert_gt(plain.size(), 20)
	for at: int in [0, 3, 4, 5, 11, 12, 13, 29, 39]:
		assert_eq(order.call(at), plain, "saved and loaded after offer %d: same payout order" % at)
