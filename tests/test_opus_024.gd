extends GutTest
## O024 (docs/opus/O024.md): buy / refund / trade cycles that create unearned value. Real
## production calls: Decor (systems/decor.gd) place payment and remove(), Research start/cancel,
## GameState's ledgers (income_rate, cubes_earned_total, cubes_produced_total) and the reward
## formulas that read them (WorldEvents.progress_cubes: requests and events; LumiLevel.reward_plan).
##
## test_now_*: base 6762a034 as it is. test_contract_*: the invariant "a full refund leaves every
## earnings ledger where it was"; pending until Decor.remove refunds with GameState.refund_currency
## (the O024 patch), then they run.

const ITEM: String = "bird_bath"

var _keep: Dictionary = {}
var _decor: Decor


func before_each() -> void:
	_keep = {"cur": GameState.currencies.duplicate(true), "stats": GameState.stats.duplicate(true),
		"flags": GameState.flags.duplicate(true), "world": GameState.world.duplicate(true), "clock": GameState._clock,
		"log": GameState._income_log.duplicate(), "crew": GameState._crew_sales.duplicate()}
	GameState._income_log.clear()
	GameState._crew_sales.clear()
	GameState.currencies["cubes"] = BigNum.from_float(10000.0)
	GameState.stats["cubes_earned_total"] = BigNum.from_float(50000.0).serialize()
	GameState.stats["cubes_produced_total"] = BigNum.from_float(50000.0).serialize()
	_decor = Decor.new()
	add_child_autofree(_decor)


func after_each() -> void:
	GameState.currencies = _keep.cur
	GameState.stats = _keep.stats
	GameState.flags = _keep.flags
	GameState.world = _keep.world
	GameState._clock = _keep.clock
	GameState._income_log.assign(_keep.log)
	GameState._crew_sales.assign(_keep.crew)


func _patched() -> bool:
	return FileAccess.get_file_as_string("res://systems/decor.gd").contains("refund_currency")


func _ledgers() -> Dictionary:
	return {"wallet": GameState.get_currency("cubes").to_float(), "rate": GameState.income_rate(),
		"earned": BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float(),
		"produced": GameState.production_earnings(), "request_90s": WorldEvents.progress_cubes(90.0),
		"placed": float(GameState.stats.get("decor_placed", 0))}


## One Garden Mode cycle as the player does it: put the item down (Decor.place's payment and
## record, without the yard geometry check) and pick it up again (GardenPlacer.pick_up -> remove).
func _cycle() -> void:
	assert_true(Decor.buy_block_reason(ITEM) == "", "affordable")
	GameState.spend_all(Decor.cost(ITEM))
	_decor._add({"t": ITEM, "x": 0, "z": 0, "r": 0}, false)
	GameState.inc_stat("decor_placed")
	_decor._store()
	var it: Dictionary = _decor.remove(0)
	assert_eq(str(it.get("t", "")), ITEM)


func test_now_a_garden_pick_up_is_booked_as_new_income() -> void:
	if _patched():
		pending("the O024 patch books it as a refund")
		return
	var price: float = float(Decor.cost(ITEM)["cubes"])
	var a: Dictionary = _ledgers()
	for i: int in 10:
		_cycle()
	var b: Dictionary = _ledgers()
	gut.p("O024 now: 10 place/pick-up cycles of a %s (%.0f cubes): wallet %+.0f, income rate %.1f -> %.1f /s, earned %+.0f, produced %+.0f, request (90 s) %.0f -> %.0f cubes, decor_placed %+.0f" % [
		ITEM, price, b.wallet - a.wallet, a.rate, b.rate, b.earned - a.earned, b.produced - a.produced, a.request_90s, b.request_90s, b.placed - a.placed])
	assert_almost_eq(b.wallet, a.wallet, 0.001, "the player paid nothing net")
	assert_almost_eq(b.earned - a.earned, 10.0 * price, 0.001, "yet lifetime earnings grew by every refund")
	assert_almost_eq(b.produced - a.produced, 10.0 * price, 0.001, "and production earnings too")
	# GameState._rate divides the last minute's income by its span, never less than 10 s: churn
	# inside one tick reads as ten seconds of income.
	assert_almost_eq(b.rate, 10.0 * price / 10.0, 0.001, "the income rate is all refunds")
	assert_gt(b.request_90s, 100.0 * a.request_90s, "a request claimed now pays for the refunds")


func test_now_research_cancel_is_a_true_refund() -> void:
	# The control: research cancellation already uses GameState.refund_currency.
	var id: String = ""
	for rid: String in Research.shown_ids():
		if Research.status(rid) == "available" and Research.cost(rid).to_float() <= 10000.0:
			id = rid
			break
	if id == "":
		pending("no available research node in this fixture")
		return
	var a: Dictionary = _ledgers()
	assert_true(Research.start(id), "start %s" % id)
	assert_true(Research.cancel(id), "cancel %s" % id)
	var b: Dictionary = _ledgers()
	assert_almost_eq(b.wallet, a.wallet, 0.001)
	assert_eq(b.rate, a.rate)
	assert_eq(b.earned, a.earned)
	assert_eq(b.produced, a.produced)


func test_now_the_scaled_rewards_this_reaches() -> void:
	# What one minute of churn is worth through each reward that reads those ledgers.
	var price: float = float(Decor.cost(ITEM)["cubes"])
	var lines: Array[String] = []
	for n: int in [1, 10, 60]:
		var rate: float = n * price / 10.0  # n cycles inside the 10 s minimum span
		var earned: float = 50000.0 + n * price
		var req: float = WorldEvents.scaled_cubes(rate, earned, 90.0, 0.004 * 90.0 / 90.0, 40.0)
		var lumi: Dictionary = LumiLevel.reward_plan(20, WorldEvents.scaled_cubes(rate, earned, 30.0, 0.004 * 30.0 / 90.0, 40.0), earned, false)
		lines.append("%d cycles in 10 s: rate %.0f/s, request(90 s) %.0f, Lumi level-20 reward %.0f" % [n, rate, req, float(lumi.cubes)])
	gut.p("O024 reach: " + "; ".join(lines))
	assert_true(true)


func test_contract_a_full_refund_leaves_every_ledger_alone() -> void:
	if not _patched():
		pending("needs the O024 patch (Decor.remove -> GameState.refund_currency)")
		return
	var a: Dictionary = _ledgers()
	for i: int in 10:
		_cycle()
	var b: Dictionary = _ledgers()
	assert_almost_eq(b.wallet, a.wallet, 0.001)
	assert_eq(b.rate, a.rate, "a refund is not income")
	assert_eq(b.earned, a.earned)
	assert_eq(b.produced, a.produced)
	assert_eq(b.request_90s, a.request_90s)


func test_contract_parts_priced_decor_refunds_exactly() -> void:
	if not _patched():
		pending("needs the O024 patch")
		return
	# Every currency in a cost comes back, through the same refund path, folded like add_all did.
	for t: String in Decor.type_ids():
		var cost: Dictionary = Currencies.fold(Decor.cost(t))
		var before: Dictionary = {}
		for id: String in Currencies.IDS:
			before[id] = GameState.get_currency(id).to_float()
		GameState.currencies["cubes"] = BigNum.from_float(1e7)
		GameState.currencies["parts"] = BigNum.from_float(1e5)
		var w0: Dictionary = {}
		for id: String in Currencies.IDS:
			w0[id] = GameState.get_currency(id).to_float()
		GameState.spend_all(cost)
		_decor._add({"t": t, "x": 0, "z": 0, "r": 0}, false)
		_decor.remove(0)
		for id: String in Currencies.IDS:
			assert_almost_eq(GameState.get_currency(id).to_float(), float(w0[id]), 0.001, "%s %s" % [t, id])
