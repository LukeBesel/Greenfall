extends GutTest
## F142: power interruptions for the incinerator queue prototype, during intake, burning and
## payout, and the restart rules that follow. Real Depot sale factor and bin data, real wallet.
## Simulated arrivals and outages, not a played session. No game file changed.

const Queue := preload("res://systems/fable/f141/intake_queue.gd")
const Powered := preload("res://systems/fable/f142/powered_intake.gd")
const Stream := preload("res://tools/fable/f141/intake_stream.gd")
const TICK_MS := 50

var _cur: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _depot: Depot


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world.duplicate(true)
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	_depot = Depot.new()
	add_child_autofree(_depot)
	_depot.set_physics_process(false)
	TrashBin.set_level(3)


func after_each() -> void:
	GameState.currencies = _cur
	GameState.stats = _stats
	GameState.world = _world


func _credit(entry: Dictionary) -> void:
	if entry["source"] == Queue.AUTO:
		GameState.add_crew_sale(BigNum.from_float(float(entry["quote"])))
	else:
		GameState.add_currency("cubes", BigNum.from_float(float(entry["quote"])))


func _queue(resume: String = "keep", outage: String = "cold_sale") -> Powered:
	var q := Powered.new()
	q.capacity = 4
	q.burn_ms = 1000
	q.resume = resume
	q.outage = outage
	q.cold_factor = _depot.sell_factor() / TrashBin.value_mult()  # the plain price, without the bin's bonus
	q.cold_pay = _credit
	return q


## Runs arrivals with the power off in [off_ms, on_ms). Refused bales wait with their owners and
## are offered again every 500 ms. Returns {q, paid (id -> times), held, end_ms, burn (id -> ms)}.
func _run(q: Powered, arrivals: Dictionary, seconds: float, off_ms: int, on_ms: int) -> Dictionary:
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	var paid: Dictionary = {}
	var pay := func(entry: Dictionary) -> void:
		paid[entry["id"]] = int(paid.get(entry["id"], 0)) + 1
		_credit(entry)
	q.cold_pay = pay
	var held: Array = []
	var total: int = int(seconds * 1000.0)
	var t: int = 0
	var blocked_auto_ms: int = 0
	while t < total or q.occupancy() > 0 or not held.is_empty():
		q.set_power(not (t >= off_ms and t < on_ms))
		var batch: Array = []
		if t % 500 == 0:
			batch.append_array(held)
			held = []
		batch.append_array(arrivals.get(t, []))
		if not batch.is_empty():
			var refused: Array[String] = q.offer_many(batch, _depot.sell_factor())
			for b: Dictionary in batch:
				if str(b["id"]) in refused:
					held.append(b)
		for b: Dictionary in held:
			if b["source"] == Queue.AUTO:
				blocked_auto_ms += TICK_MS
				break
		q.step(TICK_MS, pay)
		t += TICK_MS
		if t > total * 30:
			break
	return {"q": q, "paid": paid, "held": held, "end_ms": t, "blocked_auto_ms": blocked_auto_ms, "wallet": GameState.get_currency("cubes").to_float()}


func _arrivals(seed_value: int, seconds: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return Stream.arrivals(rng, seconds, 400, 2, 0, 9000, TICK_MS)


func _count(arrivals: Dictionary) -> int:
	var n: int = 0
	for at: int in arrivals:
		n += (arrivals[at] as Array).size()
	return n


func test_a_power_cut_at_any_moment_pays_every_bale_once() -> void:
	var arrivals: Dictionary = _arrivals(142, 30.0)
	var n: int = _count(arrivals)
	var base: Dictionary = _run(_queue(), arrivals, 30.0, -1, -1)
	assert_eq((base.paid as Dictionary).size(), n)
	var runs: int = 0
	var worst_delay: Dictionary = {"keep": 0, "restart": 0}
	for resume: String in ["keep", "restart"]:
		for length: int in [50, 1000, 10000]:
			# The cut starts on every tick of the first 30 s: while a bale arrives, while one
			# burns, on the tick one is paid, and with the chamber empty.
			for off: int in range(0, 30000, TICK_MS):
				var r: Dictionary = _run(_queue(resume, "refuse"), arrivals, 30.0, off, off + length)
				runs += 1
				var q: Powered = r.q
				if not q.faults().is_empty() or (r.paid as Dictionary).size() != n or (r.paid as Dictionary).values().max() != 1 \
						or absf(float(r.wallet) - float(q.ledger.paid)) > 1e-6 or not (r.held as Array).is_empty():
					fail_test("%s, cut at %d ms for %d ms: faults %s, paid %d of %d, most %d times" % [resume, off, length, str(q.faults()),
						(r.paid as Dictionary).size(), n, (r.paid as Dictionary).values().max()])
					return
				worst_delay[resume] = maxi(int(worst_delay[resume]), int(r.end_ms) - int(base.end_ms) - length)
	gut.p("[f142] %d runs (2 restart rules x 3 cut lengths x 600 start ticks), %d bales each: every bale paid once in all" % [runs, n])
	gut.p("[f142] extra time beyond the cut itself: keep %d ms at worst, restart %d ms at worst (burn is 1000 ms)" % [worst_delay.keep, worst_delay.restart])
	assert_eq(runs, 3600)
	assert_lt(int(worst_delay.keep), 600, "keeping the burned time costs nothing but the cut (one retry interval at most)")
	assert_gt(int(worst_delay.restart), int(worst_delay.keep), "burning again from the start costs more")
	assert_lt(int(worst_delay.restart), 1000 + 600, "at most one burn")


func test_a_burn_is_never_shortened_or_repeated_by_cuts() -> void:
	# One bale, the power flickering every 150 ms: it must be powered for exactly its burn.
	for resume: String in ["keep", "restart"]:
		var q: Powered = _queue(resume, "refuse")
		q.burn_ms = 1000
		var paid: Array = []
		assert_true(q.offer({"id": "b", "grams": 9000, "value": 20.0, "source": Queue.MANUAL}, 1.0))
		var powered_ms: int = 0
		var t: int = 0
		while paid.is_empty() and t < 60000:
			q.set_power((t / 150) % 2 == 0)
			powered_ms += TICK_MS if q.powered else 0
			q.step(TICK_MS, func(e: Dictionary) -> void: paid.append(e["id"]))
			t += TICK_MS
		if resume == "keep":
			assert_eq(powered_ms, 1000, "keep: paid after exactly one burn of powered time")
		else:
			assert_eq(paid, [], "restart: a flicker faster than the burn never finishes the bale (150 ms on, 150 off)")
		assert_eq(q.faults(), [] as Array[String])


func test_a_save_inside_the_payout_step_loses_or_doubles_it() -> void:
	# Two writes make a payout: the queue forgets the bale, the wallet gets the cubes. A save
	# taken between them, then a restart from it, is wrong either way round.
	var bale := {"id": "b", "grams": 9000, "value": 20.0, "source": Queue.MANUAL}
	# (a) queue first, save, wallet second: restart from that save.
	var q: Powered = _queue()
	q.offer(bale, 1.0)
	var snap: Array = []
	var settled_inside: Array = []
	q.step(1000, func(e: Dictionary) -> void:
		settled_inside.append(q.settled())
		snap.append({"q": q.to_dict(), "cubes": GameState.get_currency("cubes").to_float()})
		_credit(e))
	assert_eq(settled_inside, [false], "the queue says it is mid-step")
	assert_true(q.settled())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 20.0, 1e-9)
	var q2: Powered = _queue()
	q2.from_dict(JSON.parse_string(JSON.stringify(snap[0].q)))
	GameState.currencies["cubes"] = BigNum.from_float(float(snap[0].cubes))
	q2.step(5000, _credit)
	assert_eq(q2.occupancy(), 0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 1e-9, "LOST: the save says paid, the wallet in it has nothing")
	# (b) wallet first, save, queue second (the mirror image): the save still holds the bale.
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	var q3: Powered = _queue()
	q3.offer(bale, 1.0)
	q3.step(950, _credit)
	var before: Dictionary = q3.to_dict()  # the bale still in the chamber, 50 ms left
	q3.step(50, _credit)
	var mirror := {"q": before, "cubes": GameState.get_currency("cubes").to_float()}  # wallet written, queue not yet
	var q4: Powered = _queue()
	q4.from_dict(JSON.parse_string(JSON.stringify(mirror.q)))
	GameState.currencies["cubes"] = BigNum.from_float(float(mirror.cubes))
	q4.step(5000, _credit)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 40.0, 1e-9, "DOUBLED: the wallet had it, the queue burned it again")
	# The rule: save only when settled(). A save on either side of the step is right.
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	for when: int in [950, 1000]:
		GameState.currencies["cubes"] = BigNum.from_float(0.0)
		var a: Powered = _queue()
		a.offer(bale, 1.0)
		a.step(when, _credit)
		assert_true(a.settled())
		var whole := {"q": JSON.parse_string(JSON.stringify(a.to_dict())), "cubes": GameState.get_currency("cubes").to_float()}
		var b: Powered = _queue()
		b.from_dict(whole.q)
		GameState.currencies["cubes"] = BigNum.from_float(float(whole.cubes))
		b.step(5000, _credit)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), 20.0, 1e-9, "a settled save at %d ms pays once" % when)


func test_nothing_is_taken_without_power_that_cannot_be_given_back() -> void:
	for outage: String in ["refuse", "hold", "cold_sale"]:
		var q: Powered = _queue("keep", outage)
		q.set_power(false)
		assert_false(q.offer({"id": "m", "grams": 5000, "value": 10.0, "source": Queue.MANUAL}, 2.0), "%s: a throw stays in Lumi's hands" % outage)
		assert_eq(int(q.ledger.refused_n), 1)
		q.set_power(true)
		assert_true(q.offer({"id": "m", "grams": 5000, "value": 10.0, "source": Queue.MANUAL}, 2.0), "and goes in when the power is back")
		assert_eq(q.faults(), [] as Array[String])


func test_what_an_outage_does_to_a_crew_that_keeps_delivering() -> void:
	# Lumi is away for ten minutes of a twelve-minute run (the coils are his), two Haul Bugs keep coming.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var arrivals: Dictionary = Stream.arrivals(rng, 720.0, 0, 2, 0, 30000, TICK_MS)
	var n: int = _count(arrivals)
	var rows: Dictionary = {}
	for outage: String in ["refuse", "hold", "cold_sale"]:
		var q: Powered = _queue("keep", outage)
		q.capacity = 12
		GameState.currencies["cubes"] = BigNum.from_float(0.0)
		var paid_in_outage := 0.0
		var r: Dictionary = _run(q, arrivals, 720.0, 60000, 660000)
		# What reached the wallet before the power came back: paid at or before 660 s.
		var q2: Powered = _queue("keep", outage)
		q2.capacity = 12
		var early: Dictionary = _run_until(q2, arrivals, 660000, 60000, 660000)
		paid_in_outage = float(early.wallet)
		rows[outage] = {"during": paid_in_outage, "total": float(r.wallet), "blocked_s": int(r.blocked_auto_ms) / 1000.0, "cold": int((r.q as Powered).ledger.get("cold_n", 0)),
			"end_s": int(r.end_ms) / 1000.0}
		assert_eq((r.q as Powered).faults(), [] as Array[String])
		assert_eq((r.paid as Dictionary).size(), n, "%s: every bale is paid in the end" % outage)
		assert_eq((r.paid as Dictionary).values().max(), 1)
		gut.p("[f142] outage policy %-9s: cubes in the wallet by the end of the 10 min outage %7.2f, in total %7.2f; a Haul Bug stood loaded for %5.1f s; cold sales %d; all clear at %.0f s" % [
			outage, paid_in_outage, r.wallet, rows[outage].blocked_s, rows[outage].cold, rows[outage].end_s])
	assert_gt(float(rows.refuse.blocked_s), 500.0, "refuse: the crew stands loaded for most of the outage")
	assert_gt(float(rows.hold.blocked_s), 300.0, "hold: only until the queue is full")
	assert_eq(float(rows.cold_sale.blocked_s), 0.0, "cold sale: no Haul Bug ever waits")
	assert_gt(float(rows.cold_sale.during), float(rows.refuse.during) + 1.0, "and income keeps arriving while Lumi is away")
	# The price of not waiting: the bin's bonus on the bales sold cold. Never more than that.
	var bonus: float = TrashBin.value_mult()
	assert_gt(float(rows.refuse.total), float(rows.cold_sale.total))
	assert_gt(float(rows.cold_sale.total), float(rows.refuse.total) / bonus - 1e-6, "cold sale never pays less than today's plain price")


## As _run, but stops at `stop_ms` without draining.
func _run_until(q: Powered, arrivals: Dictionary, stop_ms: int, off_ms: int, on_ms: int) -> Dictionary:
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	q.cold_pay = _credit
	var held: Array = []
	var t: int = 0
	while t < stop_ms:
		q.set_power(not (t >= off_ms and t < on_ms))
		var batch: Array = []
		if t % 500 == 0:
			batch.append_array(held)
			held = []
		batch.append_array(arrivals.get(t, []))
		if not batch.is_empty():
			var refused: Array[String] = q.offer_many(batch, _depot.sell_factor())
			for b: Dictionary in batch:
				if str(b["id"]) in refused:
					held.append(b)
		q.step(TICK_MS, _credit)
		t += TICK_MS
	return {"wallet": GameState.get_currency("cubes").to_float()}
