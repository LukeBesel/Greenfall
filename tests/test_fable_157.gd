extends GutTest
## [F157] The trace reducer (tools/fable/f157/trace_reducer.gd) on its own rules, then on real
## SphereCrew runs that disagree: the same events with and without a save and reload in the
## middle. Every reduced trace must still disagree first on the very same event.

const Reducer := preload("res://tools/fable/f157/trace_reducer.gd")
const Trace := preload("res://tools/fable/f157/crew_trace.gd")

var _g: SphereGrid
var _t: SphereTerrain


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func _numbers(oracle: Callable) -> Reducer:
	var r := Reducer.new()
	r.oracle = oracle
	return r


func test_it_finds_the_two_events_that_matter_among_many() -> void:
	# Fails first on 7 only when 3 came before it; 9 after 3 is a different, later failure.
	var oracle := func(trace: Array) -> String:
		var armed := false
		for v: int in trace:
			if v == 3:
				armed = true
			elif armed and v == 7:
				return "seven"
			elif armed and v == 9:
				return "nine"
		return ""
	var r := _numbers(oracle)
	var out: Array = r.reduce([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
	assert_eq(out, [3, 7])
	assert_eq(r.target, "seven")


func test_it_never_trades_the_first_difference_for_another_one() -> void:
	# Dropping the 7 would still fail (on the 9), with fewer events to go. That is not allowed.
	var oracle := func(trace: Array) -> String:
		for v: int in trace:
			if v == 7:
				return "seven"
			if v == 9:
				return "nine"
		return ""
	var r := _numbers(oracle)
	assert_eq(r.reduce([7, 9, 9, 9]), [7])
	assert_eq(r.reduce([5, 7, 9, 9]), [7])


func test_merging_and_shrinking_reach_the_smallest_value_that_still_fails() -> void:
	# Fails once the waits before the mark add up to 37 or more.
	var oracle := func(trace: Array) -> String:
		var waited := 0.0
		for ev: Dictionary in trace:
			if ev.op == "run":
				waited += float(ev.s)
			elif ev.op == "save" and waited >= 37.0:
				return "late"
		return ""
	var r := Reducer.new()
	r.oracle = oracle
	r.merge = Trace.merge_events
	r.smaller = Trace.smaller_events
	var out: Array = r.reduce([{"op": "run", "s": 30.0}, {"op": "spawn", "kind": "haulbug"}, {"op": "run", "s": 40.0}, {"op": "run", "s": 20.0}, {"op": "save"}, {"op": "run", "s": 50.0}])
	assert_eq(out.size(), 2)
	assert_eq(out[1], {"op": "save"})
	assert_almost_eq(float(out[0].s), 37.0, 0.5)


func test_a_trace_that_agrees_comes_back_untouched() -> void:
	var r := _numbers(func(_trace: Array) -> String: return "")
	assert_eq(r.reduce([1, 2, 3]), [1, 2, 3])
	assert_eq(r.calls, 1)


func test_the_same_input_gives_the_same_output_and_the_same_work() -> void:
	var oracle := func(trace: Array) -> String: return "x" if trace.has(4) and trace.has(11) else ""
	var a := _numbers(oracle)
	var b := _numbers(oracle)
	var input: Array = range(16)
	assert_eq(a.reduce(input), b.reduce(input))
	assert_eq(a.reduce(input), [4, 11])
	assert_eq(a.calls, b.calls)


func test_real_crew_runs_are_repeatable() -> void:
	var runner := Trace.new(self, _g, _t)
	var trace: Array = Trace.seeded(2, 14)
	var first := runner.play(trace, true, 0.5)
	assert_gt(first.size(), 3, "the crew did something")
	assert_eq(runner.play(trace, true, 0.5), first)


func test_a_seeded_save_and_reload_divergence_shrinks_and_keeps_its_first_difference(seed_n: int = use_parameters([2, 8, 1])) -> void:
	var runner := Trace.new(self, _g, _t)
	var trace: Array = Trace.seeded(seed_n, 14)
	var r := Reducer.new()
	r.oracle = func(tr: Array) -> String: return runner.first_difference(tr, "continue")
	r.merge = Trace.merge_events
	r.smaller = Trace.smaller_events
	var t0 := Time.get_ticks_msec()
	var small: Array = r.reduce(trace)
	if r.target == "":
		pass_test("seed %d no longer diverges across a save and reload" % seed_n)
		return
	gut.p("[F157] seed %d: %d events -> %d, first difference kept: %s, %d crew runs, %d ms" % [seed_n, trace.size(), small.size(), r.target, runner.runs, Time.get_ticks_msec() - t0])
	gut.p("[F157]   reduced: %s" % JSON.stringify(small))
	for line: String in r.history:
		gut.p("[F157]   " + line)
	assert_lt(small.size(), trace.size())
	assert_eq(runner.first_difference(small, "continue"), r.target, "the reduced trace fails first on the same event")
	# 1-minimal: no single event can go.
	for i: int in small.size():
		var less: Array = small.duplicate(true)
		less.remove_at(i)
		assert_ne(runner.first_difference(less, "continue"), r.target, "event %d is needed" % i)
	# Deterministic: a second reduction is identical.
	var again := Reducer.new()
	again.oracle = r.oracle
	again.merge = r.merge
	again.smaller = r.smaller
	assert_eq(JSON.stringify(again.reduce(trace)), JSON.stringify(small))
	assert_eq(again.calls, r.calls)


func test_with_the_random_stream_pinned_the_difference_that_remains_is_the_reload_itself() -> void:
	# Both runs restart the global random stream at the save event, so what is left is state the
	# reload does not bring back (the robot's job, mode and claim: it starts again from idle).
	var runner := Trace.new(self, _g, _t)
	runner.reseed = true
	var trace: Array = Trace.seeded(8, 14)
	var r := Reducer.new()
	r.oracle = func(tr: Array) -> String: return runner.first_difference(tr, "continue")
	r.merge = Trace.merge_events
	r.smaller = Trace.smaller_events
	var small: Array = r.reduce(trace)
	if r.target == "":
		pass_test("seed 8 no longer diverges across a save and reload")
		return
	gut.p("[F157] pinned seed 8: %d events -> %d, kept %s: %s" % [trace.size(), small.size(), r.target, JSON.stringify(small)])
	assert_lte(small.size(), 7)
	assert_eq(runner.first_difference(small, "continue"), r.target)
	var saves: int = small.filter(func(ev: Dictionary) -> bool: return ev.op == "save").size()
	assert_eq(saves, 1, "one reload is enough")
