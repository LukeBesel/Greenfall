extends GutTest
## F202: the bounded invitation cooldown. Rules, bounds, the trip through the save's JSON and
## paused time. The comparison on the real director runs in tools/fable/f202/cooldown.tscn.

const Cool := preload("res://systems/fable/f202/invite_cooldown.gd")


func _json(st: Dictionary) -> Variant:
	return JSON.parse_string(JSON.stringify(st))


func test_budget_and_per_thing_rules() -> void:
	var c := Cool.cfg()
	var st := Cool.fresh(c)
	for i: int in 3:
		assert_true(Cool.allows(st, c))
		Cool.invited(st, "s:%d" % i, c)
	assert_false(Cool.allows(st, c), "three in a burst, then wait")
	assert_almost_eq(Cool.wait_s(st, c), 1200.0, 0.001)
	Cool.tick(st, 1199.0, c)
	assert_false(Cool.allows(st, c))
	Cool.tick(st, 1.0, c)
	assert_true(Cool.allows(st, c))
	# ignored: 15 min, then 30, 60, 120 and never more
	var want := [900.0, 1800.0, 3600.0, 7200.0, 7200.0, 7200.0]
	for i: int in want.size():
		Cool.outcome(st, "s:7", false, c)
		assert_true(Cool.blocked(st, "s:7"))
		assert_almost_eq(float(st.things["s:7"].left), float(want[i]), 0.001, "ignore %d" % (i + 1))
		Cool.tick(st, float(want[i]) - 0.5, c)
		assert_true(Cool.blocked(st, "s:7"))
		Cool.tick(st, 0.5, c)
		assert_false(Cool.blocked(st, "s:7"))
	assert_false(Cool.blocked(st, "s:8"), "another thing is not held back")
	Cool.outcome(st, "s:7", true, c)
	assert_false(st.things.has("s:7"), "following it clears the count")
	Cool.outcome(st, "s:7", false, c)
	assert_almost_eq(float(st.things["s:7"].left), 900.0, 0.001, "and the next ignore starts small again")
	# each rule alone
	var only_budget := Cool.cfg({"ignored_s": 0.0})
	var b := Cool.fresh(only_budget)
	Cool.outcome(b, "x", false, only_budget)
	assert_false(Cool.blocked(b, "x"))
	var only_things := Cool.cfg({"refill_s": 0.0})
	var t := Cool.fresh(only_things)
	for i: int in 50:
		Cool.invited(t, "x", only_things)
	assert_true(Cool.allows(t, only_things))


func test_the_state_survives_the_save_and_paused_time_costs_nothing() -> void:
	var c := Cool.cfg()
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	for round: int in 200:
		var a := Cool.fresh(c)  # ticked straight through
		var b := Cool.fresh(c)  # same play, cut by saves, loads and pauses
		for step: int in 60:
			var op := rng.randi() % 6
			var what := "s:%d" % (rng.randi() % 5)
			match op:
				0:
					if Cool.allows(a, c):
						Cool.invited(a, what, c)
						Cool.invited(b, what, c)
				1:
					var followed := rng.randf() < 0.4
					Cool.outcome(a, what, followed, c)
					Cool.outcome(b, what, followed, c)
				2:
					b = Cool.clean(_json(b), c)  # quit and Continue
				3:
					pass  # a pause of any length: nobody ticks
				_:
					var dt := rng.randf_range(0.01, 900.0)
					Cool.tick(a, dt, c)
					# the same seconds in uneven frames with a save in the middle
					var first := dt * rng.randf()
					Cool.tick(b, first, c)
					b = Cool.clean(_json(b), c)
					Cool.tick(b, dt - first, c)
			assert_almost_eq(float(b.tokens), float(a.tokens), 1e-6, "round %d step %d tokens" % [round, step])
			assert_eq(b.things.size(), a.things.size())
			for k: String in a.things:
				assert_almost_eq(float(b.things[k].left), float(a.things[k].left), 1e-6)
				assert_eq(int(b.things[k].n), int(a.things[k].n))
			assert_eq(Cool.allows(b, c), Cool.allows(a, c))


func test_no_saved_value_can_silence_invitations_past_the_bound() -> void:
	var c := Cool.cfg()
	var bad: Array = [null, 7, "x", [], {"tokens": -5, "things": 3}, {"tokens": 1e30, "things": {"a": {"left": 1e30, "n": 1e9}}},
		{"tokens": NAN, "things": {"a": {"left": NAN, "n": -3}, "b": "no", "c": {"left": -100.0, "n": 2}}},
		{"tokens": "3", "things": {"a": {"left": INF}}}]
	for raw: Variant in bad:
		var st := Cool.clean(raw, c)
		assert_between(float(st.tokens), 0.0, 3.0)
		for k: String in st.things:
			assert_between(float(st.things[k].left), 0.0, 7200.0)
			assert_between(int(st.things[k].n), 0, 64)
		assert_lte(Cool.wait_s(st, c, "a"), 7200.0, "raw %s" % str(raw))
		Cool.tick(st, 7200.0, c)
		assert_true(Cool.allows(st, c) and not Cool.blocked(st, "a"), "after the bound everything is free again")
	# never more than max_things remembered; the one closest to free goes first
	var st := Cool.fresh(c)
	for i: int in 40:
		Cool.outcome(st, "s:%d" % i, false, c)
		Cool.tick(st, 10.0, c)
	assert_eq(st.things.size(), 16)
	assert_false(st.things.has("s:0"))
	assert_true(st.things.has("s:39"))
	var big := {"tokens": 3.0, "things": {}}
	for i: int in 500:
		big.things["s:%d" % i] = {"left": float(i + 1), "n": 1}
	assert_eq(Cool.clean(big, c).things.size(), 16)
	# a good state is returned as it was
	var good := Cool.fresh(c)
	Cool.invited(good, "a", c)
	Cool.outcome(good, "a", false, c)
	assert_eq(Cool.clean(_json(good), c), good)
