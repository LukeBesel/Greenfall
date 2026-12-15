extends GutTest
## F105. The last crew slot while a finished Bot Bay robot waits unattended:
## real SphereFleet orders and real BotFabricator line on the F104 yard.
## See docs/fable/F105.md.

const Rig := preload("res://tools/fable/f105/slot_rig.gd")
const Berth := preload("res://systems/fable/f105/berth_policy.gd")

const RETURNS: Array[float] = [120.0, 300.0, 900.0, 3600.0]  # 3600 = not back in the 30 min run
const CAPS: Array[int] = [8, 3]

var rig: Rig
var _memo := {}


func before_all() -> void:
	rig = Rig.new()
	add_child(rig)
	rig.prepare()


func after_all() -> void:
	rig.restore()
	rig.free()


func _run(mode: Berth.Mode, cap: int, back: float) -> Dictionary:
	var key := "%d/%d/%d" % [mode, cap, int(back)]
	if not _memo.has(key):
		_memo[key] = rig.run(mode, cap, back)
	return _memo[key]


func test_who_waits_for_whom() -> void:
	var p := Berth.new()
	p.mode = Berth.Mode.HOLD
	assert_true(Berth.has_cycle(p.waits(true, true, true)), "line > robot > player > line")
	assert_false(Berth.has_cycle(p.waits(false, true, true)), "a line that runs waits for nobody")
	assert_false(Berth.has_cycle(p.waits(true, true, false)), "a player at the Bay can press Release")


func test_the_game_as_it_is_gives_the_berth_away_after_four_minutes() -> void:
	# One cleaner in a 3 slot yard, the line builds a Scoopie every 120 s.
	rig.reset()
	rig.add_line(8)
	assert_eq(rig.fab.build_seconds(), 120.0)
	assert_eq(rig.fleet.crew_cap(), 3)
	for cap: int in CAPS:
		assert_eq(_run(Berth.Mode.AS_IS, cap, 120.0).paid_robot, "released")
		for back: float in [300.0, 900.0]:
			var r := _run(Berth.Mode.AS_IS, cap, back)
			assert_eq(r.paid_robot, "refunded", "the line filled the yard at 240 s")
			assert_eq(r.stall_s, 0.0)
			assert_false(r.deadlock)


func test_keeping_the_berth_puts_the_line_to_sleep_for_the_whole_absence() -> void:
	for cap: int in CAPS:
		var stalls: Array[float] = []
		for back: float in RETURNS:
			var r := _run(Berth.Mode.HOLD, cap, back)
			stalls.append(r.stall_s)
			if back > 240.0:
				assert_true(r.deadlock, "only the player's return wakes the line")
			if back < 1800.0:
				assert_eq(r.paid_robot, "released", "the berth was kept")
		for i: int in 4:
			assert_almost_eq(stalls[i], [0.0, 180.0, 780.0, 1680.0][i], 1.0, "asleep from the first delivery (120 s) until the return")


func test_a_lease_bounds_the_sleep_and_then_gives_the_berth_away() -> void:
	for cap: int in CAPS:
		for back: float in RETURNS:
			var r := _run(Berth.Mode.LEASE, cap, back)
			assert_lte(r.stall_s, 120.0, "never asleep longer than the lease")
			assert_false(r.deadlock, "the line wakes without the player")
		assert_eq(_run(Berth.Mode.LEASE, cap, 120.0).paid_robot, "released")
		assert_eq(_run(Berth.Mode.LEASE, cap, 900.0).paid_robot, "refunded", "the price of waking the line")


func test_a_token_never_stops_the_line_and_always_seats_the_paid_robot() -> void:
	for cap: int in CAPS:
		for back: float in RETURNS:
			var r := _run(Berth.Mode.TOKEN, cap, back)
			var as_is := _run(Berth.Mode.AS_IS, cap, back)
			var auto := _run(Berth.Mode.AUTO, cap, back)
			assert_eq(r.stall_s, 0.0)
			assert_false(r.deadlock)
			assert_eq(r.paid_robot, "released" if back < 1800.0 else "waiting")
			assert_lte(r.over_planet, 1, "at most one over the planet's limit (one order per Bay)")
			assert_gte(r.robot_min, as_is.robot_min - 0.01, "never less work than today")
			# Against auto-release it only loses the minutes the paid robot stood on the pad,
			# plus one line build (the line does not know the paid robot is coming).
			assert_lte(auto.robot_min - r.robot_min, r.ready_idle_s / 60.0 + 2.01, "cap %d back %d" % [cap, int(back)])


func test_no_policy_but_auto_release_rolls_a_robot_out_unasked() -> void:
	for mode: Berth.Mode in [Berth.Mode.AS_IS, Berth.Mode.HOLD, Berth.Mode.LEASE, Berth.Mode.TOKEN]:
		for cap: int in CAPS:
			var r := _run(mode, cap, 3600.0)
			assert_eq(r.paid_robot, "waiting", Berth.label(mode))
			assert_eq(r.robots, 1 + r.line_built, "every robot out there came from the start or the line")
			assert_almost_eq(r.ready_idle_s, 1740.0, 1.0, "ready at 60 s, on the pad to the end")
	assert_eq(_run(Berth.Mode.AUTO, 8, 3600.0).paid_robot, "released")


func test_the_wallet_matches_what_was_built() -> void:
	var line := float(BotFabricator.robot_cost("scoopie", "verdance").cubes)
	for mode: Berth.Mode in [Berth.Mode.AS_IS, Berth.Mode.TOKEN, Berth.Mode.LEASE, Berth.Mode.HOLD]:
		for back: float in [300.0, 900.0]:
			var r := _run(mode, 8, back)
			var owed: float = line * r.line_built + (float(r.manual_paid) if r.paid_robot == "released" else 0.0)
			# A line order that is paid and still in assembly at the end.
			var open: float = r.cubes_spent - owed
			assert_true(is_zero_approx(open) or is_equal_approx(open, line), "%s back %d: %.1f unexplained" % [Berth.label(mode), int(back), open])
