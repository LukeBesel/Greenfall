extends RefCounted
## F006: replays one real BotFabricator line through a frame schedule and audits it.
##
## The same elapsed time is cut into different frames (fixed step, seeded jitter with
## hitches, long catch-up frames). Income is tied to the clock, not to the frame count:
## timed deposits plus a rate per delivered robot (the recursive part: robots pay for
## robots). Everything due inside a frame lands before that frame's tick, so a long
## frame sees several prices at once.
##
## Nothing here is wired into the game. Callers own the GameState snapshot/restore.

const FIXED_60 := 1.0 / 60.0

## Frame lengths that sum to `total_s` exactly (the last frame is trimmed).
## kind: "fixed" (step_s), "jitter" (4-50 ms, `hitch` share of 0.3-3 s frames), "catchup" (step_s frames).
static func schedule(kind: String, total_s: float, step_s: float = FIXED_60, rng_seed: int = 1, hitch: float = 0.02) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var left := total_s
	while left > 1e-9:
		var d := step_s
		if kind == "jitter":
			d = rng.randf_range(0.3, 3.0) if rng.randf() < hitch else rng.randf_range(0.004, 0.05)
		d = minf(d, left)
		out.append(d)
		left -= d
	return out


class Ledger extends RefCounted:
	var frames := 0
	var elapsed := 0.0
	var paid := 0            # orders the line paid for
	var made := 0            # robots delivered
	var refunds := 0
	var spent := {"cubes": 0.0, "parts": 0.0}     # by wallet difference, net of refunds
	var quoted := {"cubes": 0.0, "parts": 0.0}    # sum of robot_cost() at each payment, net of refunds
	var deposited := {"cubes": 0.0, "parts": 0.0}
	var max_paid_in_tick := 0
	var max_made_in_tick := 0
	var same_tick_builds := 0    # paid and delivered inside one tick
	var min_wallet := {"cubes": INF, "parts": INF}
	var min_after_pay := {"cubes": INF, "parts": INF}  # lowest balance right after a payment
	var build_times: Array[float] = []   # clock seconds from payment to delivery
	var deliver_at: Array[float] = []
	var faults: Array[String] = []
	var worst_tick_usec := 0

	func row() -> Dictionary:
		return {"frames": frames, "paid": paid, "made": made, "refunds": refunds,
			"cubes_spent": spent.cubes, "same_tick": same_tick_builds,
			"max_paid_tick": max_paid_in_tick, "max_made_tick": max_made_in_tick,
			"last_delivery_s": deliver_at[-1] if not deliver_at.is_empty() else -1.0,
			"faults": faults.size()}


static func _wallet(id: String) -> float:
	return GameState.get_currency(id).to_float()


## opts: income: Array of [t_s, cubes, parts] sorted by time; rate: {"cubes": per robot per second, ...};
##       type: the single robot type in the mix (default scoopie);
##       on_tick: Callable(clock, fab) called before each tick (interruptions); stop_at_first_fault.
static func run(fab: BotFabricator, deltas: PackedFloat64Array, opts: Dictionary = {}) -> Ledger:
	var led := Ledger.new()
	var pid: String = fab.planet_id
	var income: Array = opts.get("income", [])
	var rate: Dictionary = opts.get("rate", {})
	var on_tick: Callable = opts.get("on_tick", Callable())
	var next_income := 0
	var clock := 0.0
	var paid_at := -1.0
	var made_before := fab.built_count()
	var st: Dictionary = BotFabricator.state(pid)
	var open0 := 1 if str(st.get("cur", "")) != "" else 0  # an order paid before the replay
	if open0 == 1:
		paid_at = 0.0
	var kind: String = opts.get("type", "scoopie")
	var unit := maxf(1.0, float(BotFabricator.robot_cost(kind, pid).cubes))
	for d: float in deltas:
		clock += d
		# Income earned during this frame, by the robots that existed when it began.
		var crew_n: int = fab.built_count() - made_before
		for id: String in rate:
			var gain := float(rate[id]) * float(crew_n) * d
			if gain > 0.0:
				GameState.add_currency(id, BigNum.from_float(gain))
				led.deposited[id] += gain
		while next_income < income.size() and float(income[next_income][0]) <= clock + 1e-9:
			var ev: Array = income[next_income]
			next_income += 1
			for pair: Array in [["cubes", ev[1]], ["parts", ev[2]]]:
				if float(pair[1]) > 0.0:
					GameState.add_currency(pair[0], BigNum.from_float(float(pair[1])))
					led.deposited[pair[0]] += float(pair[1])
		if on_tick.is_valid():
			on_tick.call(clock, fab)
		var before := {"cubes": _wallet("cubes"), "parts": _wallet("parts")}
		var cur0 := str(st.get("cur", ""))
		var n0: int = fab.built_count()
		var t0 := Time.get_ticks_usec()
		fab.tick(d)
		led.worst_tick_usec = maxi(led.worst_tick_usec, Time.get_ticks_usec() - t0)
		led.frames += 1
		var cur1 := str(st.get("cur", ""))
		var n1: int = fab.built_count()
		var made_now := n1 - n0
		var cube_drop: float = before.cubes - _wallet("cubes")
		# One robot type per replay, so the debit divided by its price counts payments.
		# A credit with the order gone and no robot is the full-fleet refund.
		var paid_now := 0
		if cube_drop > 1e-6:
			paid_now = maxi(1, roundi(cube_drop / unit))
		elif cube_drop < -1e-6 and cur0 != "" and cur1 == "" and made_now == 0:
			led.refunds += 1
			led.paid -= 1
			paid_at = -1.0
		led.paid += paid_now
		led.made += made_now
		led.max_paid_in_tick = maxi(led.max_paid_in_tick, paid_now)
		led.max_made_in_tick = maxi(led.max_made_in_tick, made_now)
		for id: String in ["cubes", "parts"]:
			var now := _wallet(id)
			led.spent[id] += float(before[id]) - now
			led.min_wallet[id] = minf(led.min_wallet[id], now)
			if paid_now > 0:
				led.min_after_pay[id] = minf(led.min_after_pay[id], now)
			if now < -1e-6:
				led.faults.append("%.3fs wallet %s below zero: %.2f" % [clock, id, now])
		if paid_now > 0 and cur0 == "":
			paid_at = clock - d  # the order could not have been placed before this frame began
		if made_now > 0:
			if paid_now > 0 and cur0 == "":
				led.same_tick_builds += 1
			led.build_times.append(clock - maxf(paid_at, 0.0))
			led.deliver_at.append(clock)
			paid_at = -1.0
			if paid_now > 0 and cur0 != "":
				paid_at = clock - d
		if paid_now > 1:
			led.faults.append("%.3fs %d payments in one tick" % [clock, paid_now])
		if made_now > 1:
			led.faults.append("%.3fs %d robots in one tick" % [clock, made_now])
		var open := 1 if cur1 != "" else 0
		if led.paid + open0 != led.made + open:
			led.faults.append("%.3fs paid %d + carried %d != made %d + open %d" % [clock, led.paid, open0, led.made, open])
		if not led.faults.is_empty() and bool(opts.get("stop_at_first_fault", false)):
			break
	led.elapsed = clock
	return led


## The most robots any frame pattern may deliver in `total_s`: one per full build time.
static func ceiling(total_s: float, build_s: float) -> int:
	return int(floor(total_s / build_s + 1e-9))
