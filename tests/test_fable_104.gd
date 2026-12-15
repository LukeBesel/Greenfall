extends GutTest
## F104. Bursts of presses on the Bot Bay's build row, across "ready" and across
## "release", on the real orders (SphereFleet), rows (BenchBots) and panel
## (ListDetail). See docs/fable/F104.md.

const Rig := preload("res://tools/fable/f104/bay_rig.gd")
const PressGate := preload("res://systems/fable/f104/press_gate.gd")

var rig: Rig


func before_all() -> void:
	rig = Rig.new()
	add_child(rig)
	rig.prepare()


func after_all() -> void:
	rig.restore()
	rig.free()


## Every script of up to `n` steps over the alphabet that presses at least once.
func _scripts(alphabet: String, n: int) -> Array[String]:
	var out: Array[String] = []
	var level: Array[String] = [""]
	for i: int in n:
		var next: Array[String] = []
		for s: String in level:
			for ch: String in alphabet:
				if ch == "O" and s.ends_with("O"):
					continue
				next.append(s + ch)
		for s: String in next:
			if s.contains("P"):
				out.append(s)
		level = next
	return out


## Runs every script from an order that is ready (left 0) and one that turns
## ready 150 ms in. Returns totals and the first counterexamples.
func _sweep(scripts: Array[String], gated: bool) -> Dictionary:
	var r := {"runs": 0, "broken": [], "burst_buys": 0, "buy_runs": 0, "first_buy": "", "releases": 0, "starts": 0}
	for left: float in [0.0, 0.15]:
		for s: String in scripts:
			rig.reset(20.0, gated)
			rig.seed_order(left)
			rig.play(s)
			r.runs += 1
			var bad := rig.audit()
			if not bad.is_empty() and r.broken.size() < 3:
				r.broken.append("%s from %.2f s: %s" % [s, left, "; ".join(bad)])
			r.burst_buys += rig.burst_buys
			r.releases += rig.releases
			r.starts += rig.starts - 1
			if rig.burst_buys > 0:
				r.buy_runs += 1
				if r.first_buy == "":
					r.first_buy = "%s from %.2f s: %s" % [s, left, " | ".join(rig.trace)]
	return r


func test_the_virtual_clock_matches_the_wall_clock() -> void:
	# The same burst twice: once waiting for real, once on the rig's clock.
	rig.reset()
	rig.seed_order(0.0)
	var real: Array[String] = [rig.press()]
	OS.delay_msec(120)
	real.append(rig.press())
	OS.delay_msec(380)
	real.append(rig.press())
	rig.reset()
	rig.seed_order(0.0)
	var virtual: Array[String] = [rig.press()]
	rig.wait(120)
	virtual.append(rig.press())
	rig.wait(380)
	virtual.append(rig.press())
	assert_eq(real, virtual)
	assert_eq(real, ["release", "", "start"] as Array[String], "half a second of mashing Release pays for another robot")


func test_releases_never_exceed_finished_orders_and_money_adds_up() -> void:
	# The game as it is. 4 steps of press / 100 ms / 500 ms / rebuilt panel.
	var r := _sweep(_scripts("PabO", 4), false)
	gut.p("plain game: %d runs, %d releases, %d extra paid orders, %d of them in the releasing burst (%d runs)" % [r.runs, r.releases, r.starts, r.burst_buys, r.buy_runs])
	gut.p("first: " + str(r.first_buy))
	assert_eq(r.broken, [], "one robot per finished order, wallet matches the orders")
	assert_gt(r.releases, 0)


func test_a_burst_that_releases_does_not_also_buy() -> void:
	var plain := _sweep(_scripts("PabO", 4), false)
	if plain.burst_buys > 0:
		pending("%d of %d bursts pay for a second robot in the game as it is, e.g. %s. Goes green with the gate from docs/fable/F104.md." % [plain.buy_runs, plain.runs, plain.first_buy])
		return
	assert_eq(plain.burst_buys, 0)


func test_the_gate_holds_one_action_per_burst_even_with_a_rebuilt_panel() -> void:
	var r := _sweep(_scripts("PabO", 4), true)
	gut.p("gated: %d runs, %d releases, %d extra paid orders, %d in the releasing burst" % [r.runs, r.releases, r.starts, r.burst_buys])
	assert_eq(r.broken, [])
	assert_eq(r.burst_buys, 0)
	assert_gt(r.releases, 0, "the gate still lets the release through")
	# The plain game and the gate release the same robots.
	var plain := _sweep(_scripts("Pab", 3), false)
	var gated := _sweep(_scripts("Pab", 3), true)
	assert_eq(gated.releases, plain.releases, "no release is lost to the gate")


func test_a_pause_makes_the_next_press_count_again() -> void:
	rig.reset(20.0, true)
	rig.seed_order(0.0)
	rig.play("PaPaPaPaPaPaPaP")
	assert_eq([rig.releases, rig.starts], [1, 1], "0.7 s of mashing: the robot, nothing more")
	rig.play("cP")
	assert_eq(rig.starts, 2, "a press after a second's rest is a new decision")
	assert_eq(rig.audit(), [] as Array[String])


func test_long_random_bursts_with_continue_and_rebuilt_panels() -> void:
	var rng := RandomNumberGenerator.new()
	var worst := {"plain": 0, "act only": 0, "gated": 0}
	var per_burst_max := 0
	for mode: String in worst:
		var gated := mode != "plain"
		for i: int in 120:
			rng.seed = 104000 + i
			var s := ""
			for k: int in 16:
				s += "PPPPaaabcOS"[rng.randi_range(0, 10)]
			rig.reset(20.0, gated)
			rig.hook_panel = mode == "gated"
			rig.seed_order([0.0, 0.15, 0.6][i % 3])
			rig.play(s)
			assert_eq(rig.audit(), [] as Array[String], s)
			worst[mode] += rig.burst_buys
			if mode == "gated":
				per_burst_max = maxi(per_burst_max, _most_in_a_burst(rig.trace))
	rig.hook_panel = true
	gut.p("random 16-step bursts, 120 each: paid orders inside a releasing burst: %s" % str(worst))
	assert_gt(worst["act only"], 0, "wrapping the action alone is not enough: the panel hides presses")
	assert_eq(worst["gated"], 0)
	assert_lte(per_burst_max, 1, "the gate accepts one action per burst")


## Most accepted actions between two rests of the gate's quiet time.
func _most_in_a_burst(trace: Array[String]) -> int:
	var best := 0
	var n := 0
	var gap := 0
	for step: String in trace:
		if step.begins_with("wait"):
			gap += int(step.get_slice(" ", 1))
		elif step.begins_with("press"):
			if gap >= PressGate.QUIET_MS:
				n = 0
			gap = 0
			if step.contains("="):
				n += 1
				best = maxi(best, n)
	return best


func test_a_full_crew_refunds_once_and_buys_nothing() -> void:
	for gated: bool in [false, true]:
		rig.reset(20.0, gated)
		rig.seed_order(0.0)
		var cap := rig.fleet.crew_cap()
		for i: int in cap:
			rig.crew.spawn("scoopie", 0, 100, 100, "Fill-%d" % i, "clean", Vector3.ZERO)
		rig.panel.refresh()
		var before := rig.crew.robots().size()
		rig.play("PaPaPbPbPOPcP")
		assert_eq(rig.refunds, 1, "one refund")
		assert_eq(rig.starts, 1, "no new order while the crew is full")
		assert_eq(rig.crew.robots().size(), before)
		assert_almost_eq(rig.wallet_spent(), 0.0, 0.001, "all of it back")
