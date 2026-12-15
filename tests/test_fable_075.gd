extends GutTest
## F075: the Bot Fabricator's line and an earning crew, run together
## (tools/fable/f075/line_and_crew.gd). The crew's sales arrive in the wallet while the
## line waits for the reserve, for room or for work; the player spends, hires by hand,
## switches the reserve, pauses and reloads in between.

const World := preload("res://tools/fable/f075/line_and_crew.gd")

var _saved: Array


func before_each() -> void:
	_saved = [GameState.currencies.duplicate(), GameState.stats, JunkCube.planet_radius, SphereCrew.active, GameState._income_log,
		GameState.flags.duplicate(true)]
	GameState.stats = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.stats = _saved[1]
	JunkCube.planet_radius = _saved[2]
	SphereCrew.active = _saved[3]
	GameState._income_log = _saved[4]
	GameState.flags = _saved[5]


func _report(name: String, w: World) -> void:
	var parts: Array[String] = []
	for s: String in w.seconds_by_status:
		parts.append("%s %.0f s (+%.1f cubes)" % [s, w.seconds_by_status[s], w.earned_by_status[s]])
	gut.p("F075 %s: %d paid, %d delivered, %d refunded, fleet %d of %d | %s" % [
		name, w.ledger.paid_orders, w.ledger.robots, w.ledger.refunds, w.fab.fleet_size(), w.fab.cap, "; ".join(parts)])


## The crew's sale is what carries the wallet over the line, a few cubes at a time,
## with the reserve on and off and with the line stepping before or after the crew.
func test_a_crew_sale_tips_the_wallet_over_the_line_exactly_once(p: Array = use_parameters([
		[false, false], [false, true], [true, false], [true, true]])) -> void:
	var protected: bool = p[0]
	var line_first: bool = p[1]
	var w := World.new(self, 75)
	w.away()
	w.attach(9, protected, line_first)
	w.pause(true)
	w.run(40.0)  # the crew is at work and selling before the line opens
	w.pause(false)
	for round: int in 5:
		w.leave_short(1.5 + round)
		var before := w.payments.size()
		var waited := 0.0
		while w.payments.size() == before and waited < 240.0:
			w.frame()
			waited += World.FRAME
		assert_eq(w.payments.size(), before + 1, "round %d: the line paid once the crew had earned the difference" % round)
		if w.payments.size() > before:
			var pay: Dictionary = w.payments[-1]
			var floor_cubes: float = float(w.fab.reserve().get("cubes", 0.0)) if protected else 0.0
			assert_gte(float(pay["left"]), floor_cubes - 1e-6, "round %d: the reserve is whole after the payment" % round)
			assert_lt(float(pay["left"]), floor_cubes + 60.0, "round %d: it paid at the first sale that covered it, not later" % round)
		w.run(125.0)  # the build finishes and the robot joins the crew
	_report("tip over, reserve %s, %s first" % ["on" if protected else "off", "line" if line_first else "crew"], w)
	assert_eq(w.all_faults().size(), 0, "\n".join(w.all_faults().slice(0, 8)))
	assert_eq(w.ledger.robots, 5, "five robots for five payments")
	assert_eq(w.claims(), "", "crew claims stay matched")
	w.close()


## Seeded mixed play for 15 minutes: the player leaves the wallet just short, switches
## the reserve, hires by hand (filling the fleet under a paid order), pauses and reloads,
## all between frames in which the crew sells and the line steps.
func test_mixed_play_keeps_the_books_and_neither_side_starves(p: Array = use_parameters([
		[751, false], [752, true], [753, false], [754, true], [755, false], [756, true]])) -> void:
	var p_seed: int = p[0]
	var w := World.new(self, p_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	if rng.randf() < 0.5:
		w.beside()
	else:
		w.away()
	w.attach(12, rng.randf() < 0.5, p[1])
	var ops := {"short": 0, "reserve": 0, "hire": 0, "pause": 0, "resave": 0}
	while w.t < 900.0:
		w.run(rng.randf_range(0.5, 20.0))
		match rng.randi_range(0, 9):
			0, 1, 2, 3:
				w.leave_short(rng.randf_range(-3.0, 6.0))
				ops["short"] += 1
			4, 5:
				w.set_protected(not w.fab.protected_funds())
				ops["reserve"] += 1
			6:
				if rng.randf() < 0.5:
					continue
				# Enough for one hire on top, then hire: the last slot may go under a paid order.
				GameState.add_currency("cubes", BigNum.from_float(2000.0))
				GameState.add_currency("parts", BigNum.from_float(200.0))
				w.ledger.income({"cubes": 2000.0, "parts": 200.0})
				if w.hire_by_hand("scoopie" if rng.randf() < 0.7 else "haulbug"):
					ops["hire"] += 1
			7:
				w.pause(true)
				w.run(rng.randf_range(0.2, 8.0))
				w.pause(false)
				ops["pause"] += 1
			_:
				w.resave()
				ops["resave"] += 1
		var bad := w.all_faults()
		if not bad.is_empty():
			break
	w.pause(false)
	w.run(5.0)
	_report("mixed seed %d, %s first, %s" % [p_seed, "line" if p[1] else "crew", ops], w)
	assert_eq(w.all_faults().size(), 0, "\n".join(w.all_faults().slice(0, 8)))
	assert_eq(w.claims(), "", "crew claims stay matched")
	assert_gt(w.ledger.paid_orders, 0, "the line did buy")
	var waiting_income := 0.0
	for s: String in w.earned_by_status:
		if s != "Building.":
			waiting_income += float(w.earned_by_status[s])
	assert_gt(waiting_income, 0.0, "the crew kept earning while the line waited")
	var s := w.summary()
	assert_gt(float(s["gap"]), -0.01, "the crew's unit ledger: nothing created")
	assert_lt(float(s["gap"]), float(s["written_off"]) + 0.01, "the crew's unit ledger: nothing lost")
	w.close()


## The last free slot, wanted in the same frame by the finished order on the line and
## by a hire at the Bay. Whoever steps first gets it; the other is refused or refunded,
## once, and the fleet ends exactly full.
func test_last_slot_goes_to_one_of_line_and_hand_hire(hand_first: bool = use_parameters([false, true])) -> void:
	var w := World.new(self, 77)
	w.away()
	w.attach(5, true, false)  # 4 robots work already: one slot
	w.leave_short(-1.0)
	w.run(5.0)  # new robots claim their first job before the line buys another
	assert_eq(w.payments.size(), 1, "the line paid for the last slot")
	var price: Dictionary = BotFabricator.state(World.PID).get("paid", {}).duplicate()
	# Up to the frame before the build completes.
	while float(BotFabricator.state(World.PID)["t"]) + World.FRAME / w.fab.build_seconds() < 1.0:
		w.frame()
	GameState.add_currency("cubes", BigNum.from_float(2000.0))
	GameState.add_currency("parts", BigNum.from_float(200.0))
	w.ledger.income({"cubes": 2000.0, "parts": 200.0})
	var hired := false
	if hand_first:
		hired = w.hire_by_hand("scoopie")
		w.frame()
	else:
		w.frame()
		hired = w.hire_by_hand("scoopie")
	w.run(3.0)
	gut.p("F075 last slot, %s first: hired by hand %s, delivered %d, refunded %d, fleet %d of %d" % [
		"hand" if hand_first else "line", hired, w.ledger.robots, w.ledger.refunds, w.fab.fleet_size(), w.fab.cap])
	assert_eq(w.fab.fleet_size(), 5, "exactly full")
	assert_eq(hired, hand_first, "the hand hire wins only when it comes first")
	assert_eq(w.ledger.robots, 0 if hand_first else 1, "the line delivers only when it comes first")
	assert_eq(w.ledger.refunds, 1 if hand_first else 0, "a beaten order is refunded once")
	assert_eq(str(BotFabricator.state(World.PID).get("cur", "")), "", "no order is left on the table")
	assert_eq(w.all_faults().size(), 0, "\n".join(w.all_faults().slice(0, 8)))
	w.close()
