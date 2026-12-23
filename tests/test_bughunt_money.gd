extends GutTest
## Bug hunt (money and Parts): the wallet's own rules, checked over many random payments, and
## the reward paths that must not count as production (requests and events price from it).

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _events: int = 0


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.new_game()
	_events = 0


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats


func _f(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _carry() -> float:
	var c: Variant = GameState.flags.get("whole_carry")
	return float(c.get("parts", 0.0)) if c is Dictionary else 0.0


## Random gains, prices and refunds at every size the game reaches. The wallet never goes
## negative, never pays for what it cannot afford, and a refund returns exactly the price.
func test_wallet_ledger_over_random_payments() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	var bad: Array[String] = []
	for round_i: int in 40:
		GameState.new_game()
		var cubes := 0.0
		var parts := 0.0  # balance plus the hidden fraction
		var top := pow(10.0, rng.randi_range(1, 13))
		for step: int in 400:
			var kind := rng.randi_range(0, 5)
			var c := snappedf(rng.randf() * top, 0.25) if rng.randf() < 0.5 else floorf(rng.randf() * top)
			var p := snappedf(rng.randf() * 500.0, 0.1) if rng.randf() < 0.5 else floorf(rng.randf() * 500.0)
			match kind:
				0, 1:
					GameState.add_currency("cubes", BigNum.from_float(c))
					GameState.add_currency("parts", BigNum.from_float(p))
					cubes += c
					parts += p
				2:
					var price := {"cubes": c, "parts": p}
					var could := GameState.can_afford_all(price)
					var did := GameState.spend_all(price)
					if could != did:
						bad.append("spend_all disagreed with can_afford_all at %s" % str(price))
					if did:
						cubes -= c
						parts -= p
				3:
					var price := {"cubes": c, "parts": floorf(p)}
					var before_c := _f("cubes")
					var before_p := _f("parts")
					var carry := _carry()
					if GameState.settle_order(price):
						GameState.settle_order(price, true)
						if absf(_f("cubes") - before_c) > maxf(1.0, before_c) * 1.0e-12 or absf(_f("parts") - before_p) > 1.0e-6 or absf(_carry() - carry) > 1.0e-9:
							bad.append("refund of %s gave %.4f/%.4f for %.4f/%.4f" % [str(price), _f("cubes"), _f("parts"), before_c, before_p])
				4:
					var all := GameState.get_currency("cubes")
					if not all.is_zero():
						if not GameState.spend("cubes", all):
							bad.append("could not spend the whole balance %s" % all.to_float())
						elif _f("cubes") > 1.0e-9:
							bad.append("spending the whole balance left %s" % _f("cubes"))
						cubes = 0.0
				5:
					var over := BigNum.from_float(_f("cubes") + 1.0)
					if _f("cubes") < 1.0e14 and GameState.spend("cubes", over):
						bad.append("spent one more than the balance %s" % _f("cubes"))
			if _f("cubes") < 0.0 or _f("parts") < 0.0:
				bad.append("negative balance")
			if absf(_f("parts") - roundf(_f("parts"))) > 1.0e-6:
				bad.append("Parts not whole: %s" % _f("parts"))
			if absf(_f("cubes") - cubes) > maxf(1.0, cubes) * 1.0e-9:
				bad.append("cubes drifted: wallet %s, ledger %s" % [_f("cubes"), cubes])
				cubes = _f("cubes")
			if absf(_f("parts") + _carry() - parts) > 1.0e-6:
				bad.append("Parts drifted: wallet %s + %s, ledger %s" % [_f("parts"), _carry(), parts])
				parts = _f("parts") + _carry()
			if bad.size() > 8:
				break
		if bad.size() > 8:
			break
	assert_eq(bad, [] as Array[String])


## A price the wallet refuses always names a shortage of at least one whole unit, and a price
## shown as affordable is one the wallet takes: text and wallet read the same number.
func test_shown_shortage_matches_the_wallet() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad: Array[String] = []
	for i: int in 4000:
		var top := pow(10.0, rng.randi_range(0, 14))
		# Fractions of a unit exist up to millions; beyond that prices and sales are whole.
		var grain := 0.05 if top <= 1.0e6 else 1.0
		var have := snappedf(rng.randf() * top, grain)
		var need := have + snappedf((rng.randf() - 0.5) * minf(top, 20.0), grain)
		if need <= 0.0:
			continue
		GameState.currencies["cubes"] = BigNum.from_float(have)
		var ok := GameState.can_afford("cubes", BigNum.from_float(need))
		var missing := Currencies.missing("cubes", need)
		if not ok and missing < 1.0:
			bad.append("refused %s with %s but shows %s missing" % [need, have, missing])
		if ok != (have >= need):
			bad.append("can_afford(%s) with %s is %s" % [need, have, ok])
		var text := HubPanel.cost_text({"cubes": need})
		if not ok and not text.contains("("):
			bad.append("refused %s with %s but the price line shows no balance: %s" % [need, have, text])
		if bad.size() > 8:
			break
	assert_eq(bad, [] as Array[String])


## O109: 1,499 of a 1,500 price never reads "1.5K (have 1.5K)", and four short of 2.6e14 is short.
func test_o109_price_text_and_big_number_compare() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(1499.0)
	var text := HubPanel.cost_text({"cubes": 1500})
	assert_string_contains(text, "1")
	assert_true(text.contains("499"), "the balance is spelled out: %s" % text)
	assert_false(GameState.can_afford("cubes", BigNum.from_float(1500.0)))
	GameState.currencies["cubes"] = BigNum.from_float(2.6e14 - 4.0)
	assert_false(GameState.can_afford("cubes", BigNum.from_float(2.6e14)), "four short is short")
	assert_false(GameState.spend("cubes", BigNum.from_float(2.6e14)))
	assert_eq(Economy.max_affordable("compartment_size", BigNum.from_float(0.0)), 0)


## O159: one-time rewards (goal, Bloom milestone, landmark gift, Lumi level) are earned but are
## not production: the next request or event must not pay more because of them.
func test_o159_rewards_do_not_raise_request_pay() -> void:
	GameState.add_currency("cubes", BigNum.from_float(2000.0))
	var produced := GameState.production_earnings()
	var rate := GameState.income_rate()
	var quote := WorldEvents.progress_cubes(90.0)
	var g := Goals.new()
	add_child_autofree(g)
	g.set_process(false)
	var paid := 0.0
	for i: int in g.chain.size():
		if float(g.reward_of(i).get("cubes", 0.0)) >= 20000.0:
			paid = float(g.reward_of(i)["cubes"])
			g.complete(i)
			break
	assert_gt(paid, 0.0, "a large goal reward exists")
	assert_almost_eq(_f("cubes"), 2000.0 + paid, 0.01, "the goal paid")
	Bloom._pay({"cubes": 40000}, 1.0)
	HubPlan.grant({"cubes": 30000})
	assert_almost_eq(_f("cubes"), 2000.0 + paid + 70000.0, 0.01)
	assert_almost_eq(GameState.production_earnings(), produced, 0.01, "rewards are not production")
	assert_almost_eq(GameState.income_rate(), rate, 0.0001, "rewards are not income per second")
	assert_almost_eq(WorldEvents.progress_cubes(90.0), quote, 0.01, "the next request pays the same")
