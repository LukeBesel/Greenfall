extends GutTest
## systems/tick_rate.gd: fewer physics ticks only while the computer is slow.


func test_a_slow_computer_gets_half_the_ticks() -> void:
	assert_eq(TickRate.pick(120, 15.0, 100.0), 60)
	assert_eq(TickRate.pick(120, 60.0, 100.0), 120)


func test_it_does_not_swing_between_the_two() -> void:
	assert_eq(TickRate.pick(120, 40.0, 100.0), 120, "a middling frame rate changes nothing")
	assert_eq(TickRate.pick(60, 40.0, 100.0), 60)
	assert_eq(TickRate.pick(60, 90.0, 2.0), 60, "not straight after a change")
	assert_eq(TickRate.pick(60, 90.0, TickRate.STAY_S), 120)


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
