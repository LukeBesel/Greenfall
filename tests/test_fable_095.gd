extends GutTest
## F095: the money check of the home walk's save and reload (tools/walk_home.gd _reload), replayed
## on the real wallet with a robot payment and a manual sale landing at every offset.
## Today's rule fails honest reloads and passes faulty ones depending on when a payment lands;
## the state rule (systems/fable/f095/reload_money.gd) does neither. No game or tool file changed.

const Money := preload("res://systems/fable/f095/reload_money.gd")
const Replay := preload("res://tools/fable/f095/offset_replay.gd")
## [cubes, finishes a hex]: one crew bale, a Haul Bug's load of better bales, a finished hex,
## a finished hex with its research grant (the sizes tools/walk_home.gd's own notes name).
const AMOUNTS := [[1.7054296875, false], [60.0, false], [120.0, true], [620.0, true]]
const STARTS := [0.0, 200.0, 850.0]

var _cur: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_stats = GameState.stats.duplicate(true)


func after_each() -> void:
	GameState.currencies = _cur
	GameState.stats = _stats


func test_an_honest_reload_fails_today_when_a_payment_lands_in_two_windows() -> void:
	var s: Dictionary = Replay.sweep(AMOUNTS, STARTS, [""])
	var offsets: Array = s.false_fail_offsets.keys()
	offsets.sort()
	gut.p("[f095] honest reloads, one robot payment: %d runs, today's rule fails %d, state rule fails %d; failing offsets %s" % [
		s.honest, s.walk_false_fail, s.state_false_fail, str(offsets)])
	assert_eq(int(s.faulty), 0)
	assert_gt(int(s.walk_false_fail), 0, "today's rule fails honest reloads")
	assert_eq(int(s.state_false_fail), 0, "the state rule passes every honest reload")
	# The two windows: after the snapshot and up to the write, and from Continue until the wallet
	# is read. Nowhere else.
	for at: int in offsets:
		assert_true((at > Replay.SNAP and at <= Replay.WRITE) or (at >= Replay.QUIT and at <= Replay.UP), "offset %d is in a window" % at)
	assert_has(offsets, Replay.SNAP + 1)
	assert_has(offsets, Replay.QUIT)
	# The smallest case: 60 cubes of robot income one tick after the snapshot, price 900.
	var o: Dictionary = Replay.run({"start": 0.0, "robot": 60.0, "robot_at": Replay.SNAP + 1})
	assert_eq(str(o.pa[1]), "0 / 900")
	assert_eq(str(o.pb[1]), "60 / 900")
	assert_eq(Money.walk_rule(o), {"pass": false, "why": "count"}, "6.7% of the price moved the bar past the 6% band")
	assert_true(bool(Money.state_rule(o).pass))
	# One tick earlier (before the snapshot) or with 54 cubes instead, today's rule passes.
	assert_true(bool(Money.walk_rule(Replay.run({"start": 0.0, "robot": 60.0, "robot_at": Replay.SNAP})).pass))
	assert_true(bool(Money.walk_rule(Replay.run({"start": 0.0, "robot": 54.0, "robot_at": Replay.SNAP + 1})).pass))
	# A payment after the write and before the process leaves is not in the save: both rules pass.
	var lost: Dictionary = Replay.run({"start": 0.0, "robot": 60.0, "robot_at": Replay.WRITE + 1})
	assert_true(bool(Money.walk_rule(lost).pass))
	assert_true(bool(Money.state_rule(lost).pass))


func test_a_manual_sale_against_robot_income_at_every_pair_of_offsets() -> void:
	var s: Dictionary = Replay.sweep(AMOUNTS, [200.0], [""], 80.0)
	gut.p("[f095] honest reloads, an 80-cube manual sale and one robot payment: %d runs, today's rule fails %d, state rule fails %d" % [
		s.honest, s.walk_false_fail, s.state_false_fail])
	assert_gt(int(s.honest), 900)
	assert_gt(int(s.walk_false_fail), 0)
	assert_eq(int(s.state_false_fail), 0)
	# The sale alone, landing after the snapshot, is enough: 80 of 900 is 8.9%.
	var o: Dictionary = Replay.run({"start": 200.0, "sale": 80.0, "sale_at": Replay.SNAP + 2})
	assert_false(bool(Money.walk_rule(o).pass))
	assert_true(bool(Money.state_rule(o).pass))


func test_made_up_and_lost_cubes_pass_today_and_never_pass_the_state_rule() -> void:
	var faults: Array = ["plus:25", "plus:900", "minus:25", "stale"]
	var s: Dictionary = Replay.sweep(AMOUNTS, STARTS, faults)
	gut.p("[f095] faulty reloads: %d runs, today's rule passes %d (%s), state rule passes %d" % [
		s.faulty, s.walk_missed, str(s.missed_by_fault), s.state_missed])
	assert_gt(int(s.faulty), 900)
	assert_eq(int(s.state_missed), 0, "the state rule refuses every faulty reload")
	assert_gt(int(s.missed_by_fault.get("plus:25", 0)), 0, "25 made-up cubes sit inside today's 6% band")
	assert_gt(int(s.missed_by_fault.get("minus:25", 0)), 0, "25 lost cubes too")
	assert_gt(int(s.missed_by_fault.get("plus:900", 0)), 0, "a whole made-up price passes when a hex finishes during the load")
	# The whole price made up by the load, while a robot finishes a hex as the world comes up.
	var o: Dictionary = Replay.run({"start": 200.0, "fault": "plus:900", "robot": 120.0, "robot_hex": true, "robot_at": Replay.QUIT + 2})
	assert_eq(Money.walk_rule(o), {"pass": true, "why": "earned"})
	var verdict: Dictionary = Money.state_rule(o)
	assert_false(bool(verdict.pass))
	assert_string_contains(str(verdict.faults), "900.00 cubes no payment explains")
	# No timing hides a fault from the state rule: the smallest one at every offset.
	for at: int in range(Replay.SNAP - 2, Replay.CMP + 2):
		for fault: String in ["plus:1", "minus:1"]:
			var one: Dictionary = Replay.run({"start": 200.0, "fault": fault, "robot": 60.0, "robot_at": at})
			assert_false(bool(Money.state_rule(one).pass), "%s with the payment at tick %d" % [fault, at])


func test_unearned_does_not_drift_over_many_real_payments() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(137.0)
	GameState.stats["cubes_earned_total"] = BigNum.from_float(5000.0).serialize()
	var u: float = Money.unearned_now()
	var worst := 0.0
	for i: int in 3000:
		match i % 4:
			0: GameState.add_crew_sale(BigNum.from_float(1.7054296875))
			1: GameState.add_currency("cubes", BigNum.from_float(5.457375))
			2: GameState.award_scaled_cubes(120.0 + i * 0.37)
			3: GameState.add_away_cubes(0.3125 * i)
		worst = maxf(worst, absf(Money.unearned_now() - u))
	gut.p("[f095] unearned after 3,000 payments of four kinds: largest drift %.9f cubes (limit %.2f)" % [worst, Money.TOLERANCE])
	assert_lt(worst, Money.TOLERANCE * 0.1, "payments never move it")
	# What does move it: a refund (not income) and a spend. Neither happens inside a reload.
	GameState.refund_currency("cubes", BigNum.from_float(10.0))
	assert_almost_eq(Money.unearned_now() - u, 10.0, 0.001)
	assert_true(GameState.spend("cubes", BigNum.from_float(10.0)))
	assert_almost_eq(Money.unearned_now() - u, 0.0, 0.001)
	# And it reads the same from a save.
	var sv := {"currencies": {"cubes": GameState.get_currency("cubes").serialize()}, "stats": {"cubes_earned_total": GameState.stats["cubes_earned_total"]}}
	assert_almost_eq(Money.unearned_of_save(JSON.parse_string(JSON.stringify(sv))), Money.unearned_now(), 0.001)


## walk_rule() is a copy. If the walk's own lines change, this fails and the copy must follow.
func test_the_copied_rule_is_still_the_walk_s_rule() -> void:
	var walk: String = FileAccess.get_file_as_string("res://tools/walk_home.gd")
	for line: String in [
			"var kept_money: bool = absf(cubes_loaded - cubes_file) <= 1.0 or hexes_loaded > hexes_file",
			"var earned: bool = pc > 0.0 and float(b[\"_cubes\"]) >= pc and float(a[\"_cubes\"]) < pc and kept_money",
			"var saving: bool = pc > 0.0 and absf(cubes_loaded - cubes_file) <= 1.0 and float(b[\"_cubes\"]) > cubes_loaded + 0.5 and float(b[\"_cubes\"]) < pc \\",
			"and str(pb[1]) == \"%s / %s\" % [Currencies.have_text(float(b[\"_cubes\"])), Settings.fmt(BigNum.from_float(pc))]",
			"elif absf(float(pa[0]) - float(pb[0])) > 0.06 or (float(pa[0]) < 0.0 and str(pa[1]) != str(pb[1])):"]:
		assert_true(walk.contains(line), "tools/walk_home.gd still has: %s" % line)
