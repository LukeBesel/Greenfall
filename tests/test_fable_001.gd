extends GutTest
## F001. Automatic hires as transactions (robots/fabricator/bot_fabricator.gd):
## one paid order is one robot or one refund, whatever happens around a tick.
## The search and its ledger: tools/fable/f001/interleave.gd, systems/fable/f001/hire_ledger.gd.

const Interleave := preload("res://tools/fable/f001/interleave.gd")
const HireLedger := preload("res://systems/fable/f001/hire_ledger.gd")

var _sim: Interleave
var _g5: SphereGrid
var _t5: SphereTerrain
var _upgrades: Dictionary
var _profile: Dictionary


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_upgrades = GameState.upgrades.duplicate()
	_profile = CradleMode.profile.duplicate(true)
	_sim = Interleave.new(self)
	_sim.hold_game()


func after_each() -> void:
	_sim.restore_game()
	GameState.upgrades = _upgrades
	CradleMode.profile = _profile
	assert_false(EventBus.is_blocking_signals(), "the line never leaves the bus muted")


func _explain(result: Dictionary) -> String:
	var lines := PackedStringArray()
	for group: Dictionary in Interleave.summary(result):
		var f: Dictionary = group.first
		lines.append("x%d start=%s ops=%s %s %s: %s" % [group.n, f.start, f.ops, f.get("act", ""), f.get("hook", ""), f.why])
	return "\n".join(lines)


func test_every_order_of_hires_income_starts_and_continue_balances() -> void:
	var result := _sim.sweep(3)
	assert_gt(int(result.runs), 4000, "six starting states, every sequence up to three steps")
	assert_eq(result.faults.size(), 0, _explain(result))


func test_actions_from_inside_the_lines_own_signals_balance() -> void:
	var result := _sim.sweep_hooks(2)
	assert_gt(int(result.runs), 2000)
	for point: String in ["money", "paid", "spawn", "made", "refunded"]:
		assert_gt(int(result.points.get(point, 0)), 0, "the search reached the '%s' signal" % point)
	assert_eq(result.faults.size(), 0, _explain(result))


func test_a_balance_listener_finds_the_whole_payment_and_its_order() -> void:
	_sim.begin("last_slot")
	var price := BotFabricator.robot_cost("scoopie", "verdance")
	var before := {}
	for id: String in price:
		before[id] = GameState.get_currency(id).to_float()
	var heard := []
	var listen := func(id: String, _amount: BigNum) -> void:
		var st := BotFabricator.state("verdance")
		heard.append(id)
		assert_eq(st.cur, "scoopie", "the order is written before the wallet is seen to move")
		assert_eq(st.get("paid"), price)
		for key: String in price:
			assert_almost_eq(GameState.get_currency(key).to_float(), float(before[key]) - float(price[key]), 1e-6, "%s is paid in full when %s reports" % [key, id])
	EventBus.currency_changed.connect(listen)
	watch_signals(EventBus)
	_sim.fab.tick(1.0)
	EventBus.currency_changed.disconnect(listen)
	assert_eq(heard, ["cubes", "parts"], "both balances still report, in the wallet's order")
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	assert_eq(_sim.ledger.check(), [] as Array[String])


func test_a_balance_listener_finds_the_whole_refund_and_no_order() -> void:
	_sim.begin("full_paused")
	var paid: Dictionary = BotFabricator.state("verdance").paid.duplicate()
	var before := {}
	for id: String in paid:
		before[id] = GameState.get_currency(id).to_float()
	var heard := []
	var listen := func(id: String, _amount: BigNum) -> void:
		var st := BotFabricator.state("verdance")
		heard.append(id)
		assert_eq(st.cur, "")
		assert_false(st.has("paid"))
		for key: String in paid:
			assert_almost_eq(GameState.get_currency(key).to_float(), float(before[key]) + float(paid[key]), 1e-6, "%s is back in full when %s reports" % [key, id])
	_sim.fleet = Interleave.CAP
	_sim.ledger.hire()  # the last slot went to someone else, at no cost to this wallet
	EventBus.currency_changed.connect(listen)
	watch_signals(EventBus)
	assert_true(_sim.fab.refund_full_order())
	assert_false(_sim.fab.refund_full_order(), "one refund per order")
	EventBus.currency_changed.disconnect(listen)
	assert_eq(heard.size(), 2)
	assert_signal_emit_count(EventBus, "fabricator_order_refunded", 1)
	assert_eq(_sim.ledger.check(), [] as Array[String])


func test_a_hire_into_the_last_slot_while_the_payment_reports_settles_once() -> void:
	_sim.begin("last_slot")
	var start := {}
	for id: String in HireLedger.IDS:
		start[id] = GameState.get_currency(id).to_float()
	var hired := [false]
	var listen := func(_id: String, _amount: BigNum) -> void:
		if not hired[0]:
			hired[0] = true
			_sim.apply("manual")
	EventBus.currency_changed.connect(listen)
	watch_signals(EventBus)
	_sim.fab.tick(1.0)
	EventBus.currency_changed.disconnect(listen)
	assert_true(hired[0])
	assert_eq(_sim.fleet, Interleave.CAP)
	assert_eq(BotFabricator.state("verdance").cur, "")
	assert_signal_emit_count(EventBus, "fabricator_order_refunded", 1)
	assert_signal_not_emitted(EventBus, "fabricator_order_paid", "a settled order is not announced as paid afterwards")
	for id: String in HireLedger.IDS:
		assert_almost_eq(GameState.get_currency(id).to_float(), float(start[id]) - float(Interleave.MANUAL[id]), 1e-6, "only the hand hire was paid")
	_sim.fab.tick(_sim.fab.build_seconds())
	assert_eq(_sim.delivered, 0)
	assert_eq(_sim.ledger.check(), [] as Array[String])


func test_the_robot_being_handed_over_cannot_also_be_refunded() -> void:
	_sim.begin("last_slot")
	var fab := _sim.fab
	var tried := []
	fab.spawn_fn = func(_type: String, _tier: int) -> bool:
		_sim.fleet += 1  # the crew has it: the fleet is full from here on
		tried.append(fab.refund_full_order())
		return true
	watch_signals(EventBus)
	fab.tick(1.0)
	fab.tick(fab.build_seconds())
	assert_eq(tried, [false])
	assert_eq(fab.built_count(), 1)
	assert_signal_not_emitted(EventBus, "fabricator_order_refunded")
	assert_eq(_sim.ledger.check(), [] as Array[String])


func test_a_failed_handover_keeps_the_order_and_the_refund_rule() -> void:
	_sim.begin("last_slot")
	var fab := _sim.fab
	var ready := [false]
	fab.spawn_fn = func(_type: String, _tier: int) -> bool:
		if ready[0]:
			_sim.fleet += 1
		return ready[0]
	fab.tick(1.0)
	fab.tick(fab.build_seconds())
	assert_eq(BotFabricator.state("verdance").cur, "scoopie", "still owed")
	assert_eq(_sim.ledger.check(), [] as Array[String])
	ready[0] = true
	fab.tick(1.0)
	assert_eq(fab.built_count(), 1)
	assert_eq(_sim.ledger.check(), [] as Array[String])
	# The guard is released after a handover: a later stranded order still gets its refund.
	_sim.apply("income")
	_sim.apply("income")
	fab.set_paused(true)
	_sim.fleet = Interleave.CAP - 1
	_sim.ledger.fleet_at_start -= 1
	fab.set_paused(false)
	fab.tick(1.0)
	assert_ne(BotFabricator.state("verdance").cur, "")
	_sim.apply("manual")
	assert_eq(BotFabricator.state("verdance").cur, "")
	assert_eq(_sim.ledger.check(), [] as Array[String])


func test_other_planets_still_report_both_balances_when_an_order_starts() -> void:
	_sim.begin("last_slot")
	var fab := _sim.fab
	fab.planet_id = "f001_planet"
	var st := BotFabricator.state(fab.planet_id)
	st["built"] = true
	watch_signals(EventBus)
	fab.tick(1.0)
	assert_eq(st.cur, "scoopie")
	assert_signal_emit_count(EventBus, "currency_changed", 2)
	assert_signal_not_emitted(EventBus, "fabricator_order_paid", "receipts are a Verdance rule")
	GameState.flags.fabricator.erase(fab.planet_id)


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	return crew


## The same books with the game's own crew, Bay prices and SphereFleet.build().
## Each seed plays eight short games on a new crew, with a different fleet cap.
func test_real_crew_and_bay_hires_balance_over_random_play(run_seed: int = use_parameters([11, 2026, 4099, 77001])) -> void:
	Research.grant("salvage_logic")
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var total := {"paid": 0, "robots": 0, "refunds": 0, "hires": 0, "continues": 0}
	for game: int in 8:
		var fault := _play(rng, 2 + game % 4, total)
		if fault != "":
			fail_test("seed %d game %d: %s" % [run_seed, game, fault])
			break
	gut.p("seed %d: %d paid orders, %d delivered, %d refunded, %d hand hires, %d continues" % [run_seed, total.paid, total.robots, total.refunds, total.hires, total.continues])
	assert_eq(int(total.paid), int(total.robots) + int(total.refunds), "every game ended with an empty table")
	assert_gt(int(total.robots), 0)
	assert_gt(int(total.refunds), 0, "a hand hire took the last slot from a paid order at least once")
	assert_gt(int(total.hires), 0)
	assert_gt(int(total.continues), 20)
	await get_tree().process_frame


func _play(rng: RandomNumberGenerator, cap: int, total: Dictionary) -> String:
	GameState.flags.erase("fabricator")
	GameState.flags.erase("whole_carry")
	var fleet := SphereFleet.new()
	fleet.crew = _crew()
	add_child_autofree(fleet)
	var yard := Node.new()
	add_child_autofree(yard)
	fleet.world = yard
	var sites := [{"cell": 100}]
	var crew := fleet.crew
	var make := func() -> BotFabricator:
		var old := yard.get_node_or_null("BotFabricator")
		if old:
			old.free()
		var f := BotFabricator.new()
		f.name = "BotFabricator"
		f.set_process(false)
		f.planet_id = "verdance"
		f.cap = cap
		f.only_types = ["scoopie", "haulbug"]
		f.count_fn = func() -> int: return crew.robots().size()
		f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
		yard.add_child(f)
		return f
	var fab: BotFabricator = make.call()
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["protected"] = true
	st["mix"] = {"scoopie": 2, "haulbug": 1}
	var keep := fab.reserve()
	GameState.currencies["cubes"] = BigNum.from_float(float(keep.cubes) + 2000.0)
	GameState.currencies["parts"] = BigNum.from_float(float(keep.parts) + 200.0)
	var ledger := HireLedger.new()
	ledger.fleet_fn = func() -> int: return crew.robots().size()
	ledger.watch(fab)
	var trace := PackedStringArray()
	var fault := ""
	for step: int in 90:
		var op := rng.randi_range(0, 10) if step < 84 else 2
		match op:
			0, 1:
				trace.append("tick")
				fab.tick(rng.randf_range(0.02, 40.0))
			2:
				trace.append("finish")
				fab.set_paused(false)
				fab.tick(fab.build_seconds())
			3, 4:
				var type := "scoopie" if rng.randf() < 0.6 else "haulbug"
				trace.append("hire " + type)
				if fleet.can_build(type):
					ledger.manual({"cubes": fleet.build_cost(type).to_float(), "parts": fleet.build_parts(type).to_float()})
					ledger.hire()
					total.hires += 1
					if fleet.build(type, Vector3.ZERO) == null:
						fault = "the Bay refused a hire it offered"
			5, 6:
				var pay := {"cubes": float(rng.randi_range(20, 2500)), "parts": float(rng.randi_range(0, 120))}
				trace.append("income")
				GameState.add_all(pay)
				ledger.income(pay)
			7:
				trace.append("pause" if not fab.paused() else "start")
				fab.set_paused(not fab.paused())
			8:
				trace.append("request")
				fab.prioritize("haulbug")
			9:
				trace.append("reserve")
				fab.set_protected_funds(not fab.protected_funds())
			10:
				trace.append("continue")
				total.continues += 1
				GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
				ledger.unwatch()
				fab = make.call()
				ledger.watch(fab)
		var wrong := ledger.check()
		if fault == "" and not wrong.is_empty():
			fault = wrong[0]
		if fault != "":
			fault = "step %d (%s): %s; last steps: %s" % [step, trace[-1], fault, ", ".join(trace.slice(maxi(0, trace.size() - 12)))]
			break
	ledger.unwatch()
	if fault == "" and str(BotFabricator.state("verdance").get("cur", "")) != "":
		fault = "an order is still on the table after six full build times"
	if fault == "" and crew.robots().size() != ledger.hires + ledger.robots:
		fault = "the crew has %d robots: %d hired, %d delivered" % [crew.robots().size(), ledger.hires, ledger.robots]
	total.paid += ledger.paid_orders
	total.robots += ledger.robots
	total.refunds += ledger.refunds
	return fault
