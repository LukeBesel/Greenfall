extends GutTest
## systems/tick_rate.gd: fewer physics ticks only while the computer is slow.


## A computer that draws `at_120` and `at_60` frames a second at the two rates, for `seconds`.
## Returns the rate at every look.
func _play(t: TickRate, at_120: float, at_60: float, seconds: float, hz: int = 120) -> Array[int]:
	var out: Array[int] = []
	for i: int in int(seconds / TickRate.LOOK_S):
		hz = t.pick(hz, at_120 if hz == 120 else at_60, TickRate.LOOK_S)
		out.append(hz)
	return out


func _changes(rates: Array[int]) -> int:
	var n: int = 0
	for i: int in range(1, rates.size()):
		n += int(rates[i] != rates[i - 1])
	return n


func test_a_slow_computer_gets_half_the_ticks() -> void:
	var t: TickRate = autofree(TickRate.new())
	assert_eq(_play(t, 15.0, 25.0, 60.0).count(120), 0)


func test_a_fast_one_keeps_them_all() -> void:
	var t: TickRate = autofree(TickRate.new())
	assert_eq(_play(t, 60.0, 60.0, 60.0).count(60), 0)
	assert_eq(_play(t, 144.0, 200.0, 60.0).count(60), 0)


## The 2019 MacBook in the start yard: 47 frames a second with 120 ticks, 60 with 60.
func test_a_computer_that_is_only_fast_at_sixty_settles_there() -> void:
	var t: TickRate = autofree(TickRate.new())
	var rates: Array[int] = _play(t, 47.0, 60.0, 600.0)
	assert_eq(rates[0], 60, "tried at the first look")
	assert_lt(rates.count(120), rates.size() * 0.05, "nearly always at the faster rate")
	assert_lte(_changes(rates), 14, "and it does not swing between the two")


func test_half_the_ticks_that_help_nothing_are_given_back() -> void:
	var t: TickRate = autofree(TickRate.new())
	var rates: Array[int] = _play(t, 40.0, 41.0, 300.0)
	assert_eq(rates[1], 120)
	assert_gt(rates.count(120), rates.size() * 0.9, "the graphics card holds it back: smoother with all of them")


## On the second MacBook the picture slowed further during a trial, and it went back up to 120 ticks at 29 frames a second.
func test_a_trial_that_ends_too_slow_for_120_keeps_60() -> void:
	var t: TickRate = autofree(TickRate.new())
	assert_eq(t.pick(120, 38.0, 1.5), 60)
	assert_eq(t.pick(60, 29.0, 1.5), 60)
	assert_eq(t.pick(60, 29.0, 1.5), 60)


func test_a_slow_moment_does_not_cost_a_fast_computer_its_ticks() -> void:
	var t: TickRate = autofree(TickRate.new())
	assert_eq(_play(t, 20.0, 40.0, 6.0)[-1], 60)
	var rates: Array[int] = _play(t, 60.0, 60.0, 30.0, 60)
	assert_eq(rates[-1], 120)
	assert_eq(_changes(rates), 1)


func test_the_engine_gets_its_own_settings_back() -> void:
	var hz: int = Engine.physics_ticks_per_second
	var steps: int = Engine.max_physics_steps_per_frame
	var t := TickRate.new()
	add_child(t)
	t._set_rate(TickRate.SLOW_HZ)
	assert_eq(Engine.physics_ticks_per_second, 60)
	assert_eq(Engine.max_physics_steps_per_frame, TickRate.SLOW_STEPS)
	t.free()
	assert_eq(Engine.max_physics_steps_per_frame, steps)
	assert_eq(Engine.physics_ticks_per_second, hz)
