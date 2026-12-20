extends GutTest
## O234 (Opus 5.5, base 6762a034): refunded costs must never trigger chained unlocks through
## secondary income stats (lifetime earned, production earnings, the income-rate window, the crew
## sale rate) and the quotes and thresholds that read them.
##
## Real production calls: Research.start/cancel, GameState.settle_order (BotFabricator._pay_robot
## and refund_full_order use exactly this pair), Decor place payment + Decor.remove (O024's cycle),
## Goals (data/goals.json chain: value_of, complete), Achievements' cubes_earned thresholds
## (data/achievements.json), WorldEvents.progress_cubes (requests/events quote), LumiLevel.reward_plan.
## Fixture: a bare GameState (wallet 10,000, earned 999 so the first "Earn 1,000" thresholds sit one
## cube away), Goals without a world (only "earned" goals evaluated), no UI. No human play.
##
## Fingerprint = every secondary stat plus the set of earned thresholds crossed (goals + achievements).
## A refund cycle must leave the fingerprint exactly where it was.

const ITEM := "bird_bath"

var _keep: Dictionary = {}


func before_each() -> void:
	_keep = {"cur": GameState.currencies.duplicate(true), "stats": GameState.stats.duplicate(true),
		"flags": GameState.flags.duplicate(true), "world": GameState.world.duplicate(true), "clock": GameState._clock,
		"log": GameState._income_log.duplicate(), "crew": GameState._crew_sales.duplicate()}
	GameState._income_log.clear()
	GameState._crew_sales.clear()
	GameState.currencies["cubes"] = BigNum.from_float(10000.0)
	GameState.currencies["parts"] = BigNum.from_float(500.0)
	GameState.stats["cubes_earned_total"] = BigNum.from_float(999.0).serialize()
	GameState.stats["cubes_produced_total"] = BigNum.from_float(999.0).serialize()
	GameState.flags["goals_done"] = []


func after_each() -> void:
	GameState.currencies = _keep.cur
	GameState.stats = _keep.stats
	GameState.flags = _keep.flags
	GameState.world = _keep.world
	GameState._clock = _keep.clock
	GameState._income_log.assign(_keep.log)
	GameState._crew_sales.assign(_keep.crew)
	Research.reload()


func _thresholds() -> Array:
	var out: Array = []
	for g: Dictionary in (Economy.read_json("res://data/goals.json").get("goals", []) as Array):
		if str(g.get("type", "")) == "earned":
			out.append(["goal:" + str(g.id), float(g.target)])
	var a: Variant = Economy.read_json("res://data/achievements.json")
	for x: Variant in (a.get("achievements", []) as Array):
		if x is Dictionary and str((x as Dictionary).get("cond", {}).get("type", "")) == "cubes_earned":
			out.append(["ach:" + str(x.id), float(x.cond.target)])
	return out


func _fp() -> Dictionary:
	var earned := BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()
	var crossed: Array = []
	for t: Array in _thresholds():
		if earned >= float(t[1]):
			crossed.append(t[0])
	return {"wallet": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"earned": earned, "produced": GameState.production_earnings(), "rate": GameState.income_rate(),
		"crew_rate": GameState.crew_sale_rate(), "quote90": WorldEvents.progress_cubes(90.0),
		"lumi_l2": float(LumiLevel.reward_plan(2, WorldEvents.progress_cubes(30.0), earned, false).cubes),
		"crossed": crossed}


func test_thresholds_exist_in_shipped_data() -> void:
	var t := _thresholds()
	gut.p("[O234] earned thresholds: %s" % [t])
	assert_gt(t.size(), 3)


## Research start + cancel: Research.cancel uses refund_currency (Credit.REFUND).
func test_research_cancel_moves_no_secondary_stat() -> void:
	var id := ""
	for rid: String in Research.shown_ids():
		if Research.status(rid) == "available" and Research.cost(rid).to_float() <= 10000.0:
			id = rid
			break
	if id == "":
		pending("no available research in this fixture")
		return
	var a := _fp()
	for i: int in 10:
		assert_true(Research.start(id))
		assert_true(Research.cancel(id))
	assert_eq(_fp(), a, "10 start/cancel cycles of %s" % id)


## The Bot Bay's order payment and its full refund (BotFabricator._pay_robot / refund_full_order):
## GameState.settle_order(price) then settle_order(price, true). Balance only.
func test_bot_bay_order_refund_moves_no_secondary_stat() -> void:
	var price := BotFabricator.robot_cost("scoopie", "verdance")
	gut.p("[O234] scoopie order price %s" % [price])
	GameState.currencies["parts"] = BigNum.from_float(1e5)
	GameState.currencies["cubes"] = BigNum.from_float(1e6)
	var a := _fp()
	for i: int in 10:
		assert_true(GameState.settle_order(price))
		assert_true(GameState.settle_order(price, true))
	assert_eq(_fp(), a)
	assert_eq(float(GameState.stats.get("robots_built", 0.0)), 0.0, "robots_built only on delivery")


func _decor_cycle(decor: Decor) -> void:
	GameState.spend_all(Decor.cost(ITEM))
	decor._add({"t": ITEM, "x": 0, "z": 0, "r": 0}, false)
	GameState.inc_stat("decor_placed")
	decor._store()
	decor.remove(0)


func _patched() -> bool:
	return FileAccess.get_file_as_string("res://systems/decor.gd").contains("refund_currency")


## Garden Mode pick-up (O024 on this base): one cycle crosses every earned threshold up to the
## item's price, and the goals it completes pay rewards booked as income: the chain continues.
func test_decor_refund_chain_on_this_base() -> void:
	var decor := Decor.new()
	add_child_autofree(decor)
	var goals := Goals.new()
	add_child_autofree(goals)
	goals.set_process(false)
	var a := _fp()
	_decor_cycle(decor)
	var b := _fp()
	gut.p("[O234] one %s cycle: wallet %+.0f, earned %.0f -> %.0f, crossed %s -> %s, quote90 %.0f -> %.0f" % [ITEM,
		b.wallet - a.wallet, a.earned, b.earned, a.crossed, b.crossed, a.quote90, b.quote90])
	if _patched():
		assert_eq(b, a, "O024 patch: a refund moves nothing")
		return
	assert_eq(b.wallet, a.wallet, "net free")
	assert_gt(b.crossed.size(), a.crossed.size(), "RECORDED: refunds cross earned thresholds")
	# Chain: complete the earned goals that now hold, as Goals.check would one per beat.
	var paid := 0.0
	var chain: Array[String] = []
	for i: int in goals.chain.size():
		if str(goals.chain[i].get("type", "")) == "earned" and not goals.is_done(i) and goals.value_of(i) >= goals.target_of(i):
			var w0 := GameState.get_currency("cubes").to_float()
			goals.complete(i)
			paid += GameState.get_currency("cubes").to_float() - w0
			chain.append(str(goals.chain[i].id))
	var c := _fp()
	gut.p("[O234] chain after the refund: goals %s paid %.0f; earned %.0f, rate %.1f/s, quote90 %.0f, crossed %s" % [chain, paid, c.earned, c.rate, c.quote90, c.crossed])
	assert_gt(paid, 0.0, "RECORDED: a pick-up completes paid goals")
	assert_gt(c.quote90, b.quote90, "RECORDED: and their rewards raise the next request quote")


## Independent of refunds: a goal's cube reward is credited as INCOME (Goals.complete ->
## add_currency), so it feeds the income window and production earnings that requests, events and
## Lumi levels pay from. Events, requests, levels and hub pay use award_scaled_cubes instead.
func test_goal_reward_feeds_the_next_quote() -> void:
	var goals := Goals.new()
	add_child_autofree(goals)
	goals.set_process(false)
	GameState.stats["cubes_earned_total"] = BigNum.from_float(50000.0).serialize()
	GameState.stats["cubes_produced_total"] = BigNum.from_float(50000.0).serialize()
	var i := -1
	for k: int in goals.chain.size():
		if str(goals.chain[k].id) == "earn_50k":
			i = k
	assert_gte(i, 0, "earn_50k in the chain")
	var a := _fp()
	goals.complete(i)
	var b := _fp()
	var reward := float(goals.reward_of(i).get("cubes", 0.0))
	gut.p("[O234] goal earn_50k reward %.0f: rate %.1f -> %.1f /s, produced %.0f -> %.0f, quote90 %.0f -> %.0f, Lumi L2 %.0f -> %.0f" % [
		reward, a.rate, b.rate, a.produced, b.produced, a.quote90, b.quote90, a.lumi_l2, b.lumi_l2])
	assert_almost_eq(b.wallet - a.wallet, reward, 0.001)
	if FileAccess.get_file_as_string("res://story/goals.gd").contains("award_scaled_cubes"):
		assert_eq(b.quote90, a.quote90, "patched: a goal reward does not feed the next quote")
		assert_eq(b.rate, a.rate)
		assert_eq(b.produced, a.produced)
	else:
		assert_gt(b.quote90, a.quote90, "RECORDED: the reward raises the next request quote")
