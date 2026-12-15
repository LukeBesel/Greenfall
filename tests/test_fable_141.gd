extends GutTest
## F141: the bounded powered intake queue prototype (systems/fable/f141/intake_queue.gd) under
## simultaneous manual throws and Haul Bug loads, driven to saturation. The sale factor is a real
## Depot's, the bin levels are data/trash_bin.json, the payout goes into the real wallet the way
## Depot._cash pays. Simulated arrivals, not a played session. No game file changed.

const Queue := preload("res://systems/fable/f141/intake_queue.gd")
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


func after_each() -> void:
	GameState.currencies = _cur
	GameState.stats = _stats
	GameState.world = _world


## Pays as Depot._cash does: a crew delivery is a crew sale, a throw is Lumi's income.
func _pay(entry: Dictionary) -> void:
	if entry["source"] == Queue.AUTO:
		GameState.add_crew_sale(BigNum.from_float(float(entry["quote"])))
	else:
		GameState.add_currency("cubes", BigNum.from_float(float(entry["quote"])))


## Runs a queue over the arrivals. A refused bale waits with its owner and is offered again every
## `retry_ms` (Lumi stands there, a Haul Bug holds its fork). Returns the queue and the owners'
## leftovers. `save_at` (ms) saves the queue and wallet through JSON and continues from the copy.
func _run(q: Queue, arrivals: Dictionary, seconds: float, retry_ms: int, save_at: Array = [], drain: bool = true) -> Dictionary:
	var held: Array = []  # refused bales still with their owners
	var total: int = int(seconds * 1000.0)
	var t: int = 0
	var offered_ids: Dictionary = {}
	var paid_twice: Array = []
	var paid_ids: Dictionary = {}
	var pay := func(entry: Dictionary) -> void:
		if paid_ids.has(entry["id"]):
			paid_twice.append(entry["id"])
		paid_ids[entry["id"]] = true
		_pay(entry)
	var full_ticks: int = 0
	while t < total or (drain and (q.occupancy() > 0 or not held.is_empty())):
		if t in save_at:
			var saved: Dictionary = JSON.parse_string(JSON.stringify({"q": q.to_dict(), "cubes": GameState.get_currency("cubes").serialize()}))
			q = Queue.new()
			q.from_dict(saved["q"])
			GameState.currencies["cubes"] = BigNum.from_serialized(saved["cubes"])
		var batch: Array = []
		if t % retry_ms == 0:
			batch.append_array(held)
			held = []
		for b: Dictionary in arrivals.get(t, []):
			offered_ids[b["id"]] = true
			batch.append(b)
		if not batch.is_empty():
			var refused: Array[String] = q.offer_many(batch, _depot.sell_factor())
			for b: Dictionary in batch:
				if str(b["id"]) in refused:
					held.append(b)
		full_ticks += 1 if q.occupancy() >= q.capacity else 0
		q.step(TICK_MS, pay)
		t += TICK_MS
		if t > total * 40:
			break
	return {"q": q, "held": held, "offered": offered_ids.size(), "paid_twice": paid_twice, "paid": paid_ids.size(), "full_ticks": full_ticks, "end_ms": t}


func _held_grams(held: Array) -> int:
	var g: int = 0
	for b: Dictionary in held:
		g += int(b["grams"])
	return g


func test_books_close_through_saturation_at_every_bin_level() -> void:
	var rows: Array = []
	for level: int in range(1, TrashBin.max_level() + 1):
		TrashBin.set_level(level)
		var feed_ms: int = int(round(TrashBin.feed_interval() * 1000.0))
		for capacity: int in [1, 4, 12]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 1410 + level * 10 + capacity
			# Three Haul Bugs a minute apart each plus Lumi throwing as fast as the bin feeds:
			# more than a chamber burning one bale every 1.5 s can take.
			var arrivals: Dictionary = Stream.arrivals(rng, 180.0, feed_ms, 3, 0, 20000, TICK_MS)
			var q := Queue.new()
			q.capacity = capacity
			q.burn_ms = 1500
			GameState.currencies["cubes"] = BigNum.from_float(0.0)
			var r: Dictionary = _run(q, arrivals, 180.0, 500, [], false)
			q = r.q
			var l: Dictionary = q.ledger
			assert_eq(q.faults(), [] as Array[String], "level %d, %d places: the books close at saturation" % [level, capacity])
			assert_eq(r.paid_twice, [], "no bale paid twice")
			assert_eq(int(l.offered_n), int(r.offered), "every arrival was counted once, however often it was offered again")
			assert_eq(int(l.refused_n), (r.held as Array).size(), "every refused bale is still with its owner")
			assert_eq(int(l.refused_g), _held_grams(r.held))
			assert_almost_eq(GameState.get_currency("cubes").to_float(), float(l.paid), 1e-6 * maxf(1.0, float(l.paid)), "the wallet got exactly what was paid")
			assert_eq(q.peak, capacity, "the queue was full at some point")
			assert_gt(int(l.refusals), 0, "and turned bales away")
			rows.append("L%d cap %2d: offered %3d, paid %3d, in queue %2d, waiting outside %3d, refusals %5d, full %2.0f%% of the time, paid %.1f cubes" % [
				level, capacity, l.offered_n, l.paid_n, q.occupancy(), l.refused_n, l.refusals, 100.0 * r.full_ticks / (180000.0 / TICK_MS), l.paid])
	for row: String in rows:
		gut.p("[f141] " + row)


func test_everything_offered_is_paid_once_when_the_rush_ends() -> void:
	TrashBin.set_level(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var arrivals: Dictionary = Stream.arrivals(rng, 120.0, 200, 4, 1, 15000, TICK_MS)
	var want_value := 0.0
	var want_grams := 0
	var count := 0
	var factor: float = _depot.sell_factor()
	for at: int in arrivals:
		for b: Dictionary in arrivals[at]:
			want_value += float(b["value"]) * factor
			want_grams += int(b["grams"])
			count += 1
	var q := Queue.new()
	q.capacity = 6
	q.burn_ms = 900
	var r: Dictionary = _run(q, arrivals, 120.0, 500)
	q = r.q
	gut.p("[f141] drain: %d bales, %d g, %.2f cubes due; paid %d, %d g, %.2f; the rush took %.0f s to clear after 120 s of arrivals" % [
		count, want_grams, want_value, q.ledger.paid_n, q.ledger.paid_g, q.ledger.paid, r.end_ms / 1000.0 - 120.0])
	assert_eq(q.faults(), [] as Array[String])
	assert_eq(int(q.ledger.paid_n), count, "every bale was paid")
	assert_eq(int(q.ledger.paid_g), want_grams, "all the mass, to the gram")
	assert_almost_eq(float(q.ledger.paid), want_value, 1e-6 * want_value)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), want_value, 1e-6 * want_value, "all of it in the wallet")
	assert_eq(r.paid_twice, [])
	assert_eq((r.held as Array).size(), 0)
	assert_gt(int(q.ledger.manual_paid_n), 0)
	assert_gt(int(q.ledger.auto_paid_n), 0)


func test_same_tick_arrivals_do_not_depend_on_call_order() -> void:
	var bales: Array = []
	for i: int in 9:
		bales.append({"id": "x%d" % i, "grams": 1000 * (i + 1), "value": float(i + 1), "source": Queue.MANUAL if i % 3 == 0 else Queue.AUTO})
	var first: Array = []
	for order: int in 6:
		var shuffled: Array = bales.duplicate()
		var rng := RandomNumberGenerator.new()
		rng.seed = order
		for i: int in range(shuffled.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp: Variant = shuffled[i]
			shuffled[i] = shuffled[j]
			shuffled[j] = tmp
		var q := Queue.new()
		q.capacity = 4
		var refused: Array[String] = q.offer_many(shuffled)
		var got: Array = [q.waiting.map(func(e: Dictionary) -> String: return e["id"]), refused]
		if order == 0:
			first = got
		assert_eq(got, first, "order %d" % order)
	assert_eq(first[0], ["x0", "x3", "x6", "x1"], "the three throws, then the first drop")


func test_a_save_in_the_middle_changes_nothing() -> void:
	TrashBin.set_level(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var arrivals: Dictionary = Stream.arrivals(rng, 90.0, 160, 3, 0, 12000, TICK_MS)
	var a := Queue.new()
	a.capacity = 5
	a.burn_ms = 1100
	var plain: Dictionary = _run(a, arrivals, 90.0, 500)
	var plain_wallet: float = GameState.get_currency("cubes").to_float()
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	var b := Queue.new()
	b.capacity = 5
	b.burn_ms = 1100
	var saves: Array = []
	for t: int in range(1000, 90000, 3350):
		saves.append((t / TICK_MS) * TICK_MS)
	var cut: Dictionary = _run(b, arrivals, 90.0, 500, saves)
	assert_eq(saves.size(), 27)
	assert_eq((cut.q as Queue).faults(), [] as Array[String])
	var la: Dictionary = (plain.q as Queue).ledger
	var lb: Dictionary = (cut.q as Queue).ledger
	assert_eq(lb.keys(), la.keys())
	for k: String in la:
		if k in ["quoted", "paid"]:  # sums of floats that went through a save file's text
			assert_almost_eq(float(lb[k]), float(la[k]), 1e-9 * float(la[k]), "27 saves and loads: %s" % k)
		else:
			assert_eq(int(lb[k]), int(la[k]), "27 saves and loads: %s" % k)
			assert_eq(typeof(lb[k]), TYPE_INT, "%s is still a whole number" % k)
	assert_eq(cut.end_ms, plain.end_ms)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), plain_wallet, 1e-9)


func test_a_bale_already_inside_is_never_taken_twice() -> void:
	var q := Queue.new()
	q.capacity = 3
	q.burn_ms = 100
	var bale := {"id": "b1", "grams": 5000, "value": 10.0, "source": Queue.MANUAL}
	var paid: Array = []
	var pay := func(e: Dictionary) -> void: paid.append(e["id"])
	assert_true(q.offer(bale, 1.5))
	assert_false(q.offer(bale, 1.5), "while it waits")
	q.step(50, pay)
	assert_false(q.offer(bale, 1.5), "while it burns")
	q.step(50, pay)
	assert_false(q.offer(bale, 1.5), "after it was paid")
	assert_eq(paid, ["b1"])
	assert_eq(int(q.ledger.offered_n), 1)
	assert_eq(int(q.ledger.repeat_n), 3)
	assert_eq(q.faults(), [] as Array[String])
	assert_almost_eq(float(q.ledger.paid), 15.0, 1e-9, "the quote of the moment it was accepted")
