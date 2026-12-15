extends GutTest
## F191: the real BotFabricator in a closed production chain (tools/fable/f191/chain.gd): every
## order of ticks, income bursts, tier changes, reserve changes and Continue, and the per-base
## reserve candidates in systems/fable/f191/chain_guard.gd. Full run: tools/fable/f191/chain.tscn.

const Chain := preload("res://tools/fable/f191/chain.gd")
const Guard := preload("res://systems/fable/f191/chain_guard.gd")

var c: Chain


func before_all() -> void:
	c = Chain.new(self)
	c.hold_game()


func after_all() -> void:
	c.restore_game()
	c = null


func test_every_order_of_three_steps_keeps_the_books_and_the_reserve() -> void:
	c.cap = 4
	var s := c.sweep(3)
	gut.p("%d runs, %d steps" % [s.runs, s.steps])
	assert_eq(int(s.runs), 4 * 11 * 11 * 11)
	assert_eq((s.faults as Array).size(), 0, str(s.faults))


## The checks can fail: a line that pays twice in a tick is caught.
func test_the_checker_catches_a_double_payment() -> void:
	c.cap = 4
	c.begin("seed_pair")
	c.apply("flood")
	c._earn(c.earnings(1.0))
	c.pays_in_op = 0
	c.fab.tick(1.0)
	c.fab.tick(c.fab.build_seconds())
	c.fab.tick(1.0)  # three engine ticks counted as one step
	if c.pays_in_op > 1:
		c.faults.append("C1 one tick paid for %d robots" % c.pays_in_op)
	assert_eq(c.faults.size(), 1)
	assert_eq(c.ledger.check().size(), 0, "the game itself did nothing wrong")


## Finite production: whatever the frame length and however large the sale, one robot a tick at
## most, the same total, and nothing after the fleet is full.
func test_a_flood_of_income_builds_one_robot_a_tick_and_stops_at_the_cap() -> void:
	var flood := {0.0: {"cubes": 5.0e6, "parts": 1.0e5}}
	var totals: Array[int] = []
	for dt: float in [0.5, 30.0, 600.0]:
		var r := c.campaign(3.0 * 3600.0, dt, {"cap": 12, "bursts": flood})
		gut.p("dt %s: made %d, full at %.0f s" % [dt, r.made, r.full_at_s])
		assert_eq((r.faults as Array).size(), 0, str(r.faults))
		assert_eq(int(r.max_made_in_tick), 1)
		assert_eq(int(r.fleet.scoopie) + int(r.fleet.haulbug), 12, "full, and never past the cap")
		totals.append(int(r.made))
	assert_eq(totals, [10, 10, 10] as Array[int])
	c.cap = 4


func test_arm_upgrades_mid_chain_change_no_order_and_no_total() -> void:
	var flood := {0.0: {"cubes": 5.0e6, "parts": 1.0e5}}
	var plain := c.campaign(3600.0, 1.0, {"cap": 12, "bursts": flood})
	var armed := c.campaign(3600.0, 1.0, {"cap": 12, "bursts": flood, "buy_arms": true})
	assert_eq((armed.faults as Array).size(), 0, str(armed.faults))
	assert_eq((armed.arm_bought_at_s as Array).size(), 2, "both arms bought")
	assert_eq(int(armed.made), int(plain.made))
	assert_lt(float(armed.full_at_s), float(plain.full_at_s), "faster arms fill the fleet sooner, not fuller")
	c.cap = 4


## The fixed reserve covers a wake only up to the third far base.
func test_the_fixed_reserve_stops_covering_the_next_base() -> void:
	c.cap = 4
	c.begin("seed_pair")
	var keep := c.fab.reserve()
	assert_lte(float(Hub.far_cost(2).cubes), float(keep.cubes))
	assert_gt(float(Hub.far_cost(3).cubes), float(keep.cubes), "wake 3 costs more than the line keeps")
	assert_gt(float(Hub.far_cost(8).parts), float(keep.parts))


## Counterexample in the game's rule, and the two candidates on the same inputs.
func test_the_game_spends_an_affordable_wake_and_the_latch_does_not() -> void:
	var results := {}
	for policy: String in ["game", "wake as reserve", "latch"]:
		var o := {"cap": 98, "rate": 0.5, "wake_n": 3, "guard_woken": -1 if policy == "game" else 3, "latched": policy == "latch",
			"wallet": {"cubes": 0.0, "parts": 5000.0}, "bursts": {600.0: {"cubes": float(Hub.far_cost(3).cubes)}}}
		results[policy] = c.campaign(3600.0, 1.0, o)
		assert_eq((results[policy].faults as Array).size(), 0, str(results[policy].faults))
		gut.p("%s: lost %d times, out of reach %.0f s" % [policy, results[policy].wake_lost_again, results[policy].wake_out_of_reach_s])
	assert_gt(int(results.game.wake_lost_again), 0, "the line takes the wake's money while protected")
	assert_gt(float(results.game.wake_out_of_reach_s), 300.0)
	assert_eq(int(results.latch.wake_lost_again), 0)
	assert_eq(float(results.latch.wake_out_of_reach_s), 0.0)
	c.cap = 4


## Holding the wake as a reserve all the time starves the chain; the latch costs nothing.
func test_the_latch_never_delays_the_wake_and_a_standing_wake_reserve_does() -> void:
	var at := {}
	for policy: String in ["game", "wake as reserve", "latch"]:
		var r := c.campaign(3.0 * 3600.0, 2.0, {"cap": 98, "wake_n": 3, "guard_woken": -1 if policy == "game" else 3, "latched": policy == "latch"})
		at[policy] = float(r.wake_affordable_at_s)
		assert_eq((r.faults as Array).size(), 0, str(r.faults))
	gut.p(str(at))
	assert_almost_eq(float(at.latch), float(at.game), 10.0)
	assert_gt(float(at["wake as reserve"]), float(at.game) * 1.4)
	c.cap = 4


func test_the_guard_counts_the_order_on_the_table_as_a_slot() -> void:
	c.cap = 4
	c.begin("last_slot")
	assert_true(Guard.slot_free(c.fab))
	c.apply("tick_s")
	assert_ne(str(BotFabricator.state("verdance").cur), "")
	assert_false(Guard.slot_free(c.fab), "three robots and one paid order fill four slots")
	assert_false(Guard.may_start_latched(c.fab, "scoopie", 3))
