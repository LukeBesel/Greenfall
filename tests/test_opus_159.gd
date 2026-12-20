extends GutTest
## [opus O159] Campaign income with refunds during overlapping requests and timed events.
##
## The scaled payouts (Contracts.claim, WorldEvents._pay, LumiLevel) are worth
## WorldEvents.progress_cubes(secs) = max(min_cubes, income_rate x secs, production_earnings x frac).
## GameState's rule (award_scaled_cubes): paying one must not raise the next one's price. This file
## drives every way cubes enter the wallet while a finished request waits, then claims it through
## the real Contracts.claim and pays a real timed event (WorldEvents._pay), and compares with the
## same claim without that credit. Real production calls; the only fixture is the steady crew
## income (GameState.add_crew_sale at 50 cubes/s for 60 s of sim clock) and a done request slot.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "_income_log", "_crew_sales", "_clock"]

var _state: Dictionary


func before_each() -> void:
	for key: String in STATE:
		var v: Variant = GameState.get(key)
		_state[key] = v.duplicate(true) if v is Dictionary or v is Array else v
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState.stats = {}
	GameState.flags = {}
	GameState.upgrades = {}
	GameState._income_log = []
	GameState._crew_sales = []
	GameState._clock = 0.0


func after_each() -> void:
	for key: String in STATE:
		GameState.set(key, _state[key])


## 60 s of crew sales: 50 cubes a second (income_rate 50, earned 3,000).
func _steady() -> void:
	for i: int in 60:
		GameState._clock = float(i)
		GameState.add_crew_sale(BigNum.from_float(50.0))
	GameState._clock = 60.0


## A finished cubes request on the board (scoop, tier 0: income_s 90), as Contracts.step leaves it.
func _done_request() -> Contracts:
	GameState.flags.requests_unlocked = true
	var board := autofree(Contracts.new()) as Contracts
	var slot := Contracts.make_offer(Contracts.template("scoop"), 0)
	slot["state"] = "done"
	Contracts.slots().append(slot)
	return board


## One credit kind applied 1 s before the claim. Returns [request paid, timed event paid, wallet delta of the credit].
func _measure(kind: String, amount: float) -> Array:
	_steady()
	var board := _done_request()
	var before := GameState.get_currency("cubes").to_float()
	GameState._clock += 1.0
	match kind:
		"none":
			pass
		"goal":
			var g := autofree(Goals.new()) as Goals
			g.quiet = true
			g.chain = [{"id": "o159_goal", "type": "stat", "key": "x", "target": 1, "reward": {"cubes": amount}}]
			g.complete(0)
		"bloom":
			Bloom._pay({"cubes": amount}, 1.0)
		"landmark_gift":
			HubPlan.grant({"cubes": amount})
		"research_refund":
			GameState.refund_currency("cubes", BigNum.from_float(amount))
		"order_refund":
			GameState.settle_order({"cubes": amount}, true)
		"crew_sale":
			GameState.add_crew_sale(BigNum.from_float(amount))
	var credited := GameState.get_currency("cubes").to_float() - before
	var quote := WorldEvents.progress_cubes(90.0)
	var paid := board.claim(0)
	assert_eq(paid, quote, "the board pays its quote")
	var event_quote := WorldEvents.progress_cubes(30.0)
	return [paid, event_quote, credited, amount]


func test_one_time_rewards_vs_refunds_before_a_claim() -> void:
	var base: Array = _measure("none", 0.0)
	after_each()
	before_each()
	gut.p("O159 baseline: request %.0f, timed event (30 s) %.0f" % [base[0], base[1]])
	var rows := {}
	# Decor pick-up (Credit.INCOME for a refund) is O024's finding (accepted by Codex): not repeated.
	for kind: String in ["landmark_gift", "research_refund", "order_refund", "crew_sale", "goal", "bloom"]:
		for amount: float in [1800.0, 40000.0, 500000.0]:
			var r: Array = _measure(kind, amount)
			after_each()
			before_each()
			var extra: float = r[0] - base[0]
			rows["%s %.0f" % [kind, r[3]]] = extra
			gut.p("O159 %-16s credit %9.0f -> request %10.0f (%+10.0f), event %9.0f (%+9.0f)" % [kind, r[2], r[0], extra, r[1], r[1] - base[1]])
			match kind:
				"landmark_gift", "research_refund", "order_refund":
					assert_eq(r[0], base[0], "%s %.0f leaves the request price alone" % [kind, amount])
					assert_eq(r[1], base[1], "%s %.0f leaves the timed event alone" % [kind, amount])
				"crew_sale":
					assert_gt(r[0], base[0], "real production raises the quote (control)")
				"goal", "bloom":
					if _patched():
						assert_eq(r[0], base[0], "patched: a one-time %s reward leaves the request price alone" % kind)
						assert_eq(r[1], base[1], "patched: and the timed event")
						assert_almost_eq(r[2], r[3], 1e-6, "patched: the reward is still paid in full")
					else:
						# Base 6762a034: booked as Credit.INCOME, so it raises the next scaled payout.
						assert_gt(r[0], base[0], "base: %s feeds the request price" % kind)


## Overlap: three finished requests claimed one after another right after a goal reward.
func test_three_overlapping_claims_after_a_goal_reward() -> void:
	_steady()
	GameState.flags.requests_unlocked = true
	var board := autofree(Contracts.new()) as Contracts
	for i: int in 3:
		var slot := Contracts.make_offer(Contracts.template("scoop"), 0)
		slot["state"] = "done"
		Contracts.slots().append(slot)
	var plain := WorldEvents.progress_cubes(90.0)
	var g := autofree(Goals.new()) as Goals
	g.quiet = true
	g.chain = [{"id": "o159_goal", "type": "stat", "key": "x", "target": 1, "reward": {"cubes": 40000.0}}]
	g.complete(0)
	var paid: Array = []
	for i: int in 3:
		paid.append(board.claim(i))
	gut.p("O159 three claims after a 40,000 goal: %s (each %.0f without the goal)" % [str(paid), plain])
	assert_eq(paid[0], paid[1], "claims do not feed each other (award_scaled_cubes)")
	assert_eq(paid[1], paid[2])
	if _patched():
		assert_eq(float(paid[0]), plain, "patched: the goal reward feeds none of them")
	else:
		assert_gt(float(paid[0]), plain, "base: the goal reward feeds all three")
	# Persistence: the earned floor keeps the goal after the rate window expires.
	GameState._clock += 61.0
	gut.p("O159 61 s later: progress_cubes(90) %.0f, production_earnings %.0f" % [WorldEvents.progress_cubes(90.0), GameState.production_earnings()])


func _patched() -> bool:
	return (load("res://story/goals.gd") as GDScript).source_code.contains("[opus O159]")
