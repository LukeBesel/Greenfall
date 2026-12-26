extends GutTest
## Less flashing (Settings.calm_light): what blinks and flickers holds still, at once when the option
## is turned on, and is what it was without it. The rates are counted from the lights' own functions.

const RATE: int = 240  # samples a second

var _kept: Dictionary = {}


func before_each() -> void:
	for key: String in ["reduce_flashing", "reduced_motion", "shake_intensity"]:
		_kept[key] = Settings.get(key)
	Settings.reduce_flashing = false
	Settings.reduced_motion = false


func after_each() -> void:
	for key: String in _kept:
		Settings.set(key, _kept[key])


## The most flashes in any one second of `light` (second -> brightness): a flash is a rise and a fall
## (or the other way round) of more than `step`.
func _flashes(light: Callable, step: float, seconds: float = 12.0) -> float:
	var turns: Array[float] = []
	var hi: float = light.call(0.0)
	var lo: float = hi
	var way: int = 0
	for i: int in int(seconds * RATE):
		var t: float = float(i) / RATE
		var v: float = light.call(t)
		hi = maxf(hi, v)
		lo = minf(lo, v)
		if way <= 0 and v - lo > step:
			turns.append(t)
			way = 1
			hi = v
		elif way >= 0 and hi - v > step:
			turns.append(t)
			way = -1
			lo = v
	var most: int = 0
	for i: int in turns.size():
		var n: int = 0
		for k: int in range(i, turns.size()):
			if turns[k] < turns[i] + 1.0:
				n += 1
		most = maxi(most, n)
	return most * 0.5


## name -> [the light at second t (t, calm), its highest value]
func _lights() -> Dictionary:
	return {
		"rocket flame": [RocketPlume.flick, 1.14],
		"launch pad beacon": [func(t: float, calm: bool) -> float: return LaunchPad.beacon_energy(t, false, calm), 7.0],
		"launch pad alarm": [func(t: float, calm: bool) -> float: return LaunchPad.beacon_energy(t, true, calm), 7.0],
		"recycler furnace": [Recycler.furnace_flicker, 1.0],
		"recycler beacon": [Recycler.beacon_energy, 5.0],
		"conveyor lamp": [Conveyor.lamp_energy, 4.0],
		"robot work light": [RobotVisual.work_light, 3.0],
		"robot beacon": [RobotVisual.beacon_blink, 1.0],
		"robot beam": [RobotVisual.beam_core, 0.4],
		"robot eye": [func(t: float, calm: bool) -> float: return 0.3 if RobotVisual.eye_sputters(t, 0.0, 0.35, calm) else 1.0, 1.0],
		"pod wires": [EscapePod.wire_glow, 1.0],
		"pod alarm": [EscapePod.alarm_glow, 3.0],
		"pod fins": [func(t: float, calm: bool) -> float: return EscapePod.fin_strobe(t, 0, calm), 4.0],
		"pod fin chase": [func(t: float, calm: bool) -> float: return EscapePod.fin_chase(t, 0, calm), 3.2],
		"vault lamps": [SpaceStage.alarm_flicker, 1.0],
	}


func test_the_counter_counts() -> void:
	assert_almost_eq(_flashes(func(t: float) -> float: return sin(t * TAU * 5.0), 0.1), 5.0, 0.51)
	assert_eq(_flashes(func(_t: float) -> float: return 1.0, 0.1), 0.0)


func test_nothing_flashes_when_calm() -> void:
	var lights: Dictionary = _lights()
	for nm: String in lights:
		var light: Callable = lights[nm][0]
		var step: float = 0.1 * float(lights[nm][1])
		assert_lte(_flashes(func(t: float) -> float: return light.call(t, true), step), 0.5, "%s holds still" % nm)
		assert_gte(_flashes(func(t: float) -> float: return light.call(t, false), step * 0.5), 0.5, "%s: (it does move without the option)" % nm)


func test_without_the_option_the_lights_are_what_they_were() -> void:
	for t: float in [0.0, 0.13, 0.71, 2.9]:
		assert_almost_eq(RocketPlume.flick(t, false), 1.0 + 0.08 * sin(t * 53.0) + 0.06 * sin(t * 31.0 + 1.3), 0.0001)
		assert_almost_eq(Recycler.beacon_energy(t, false), 3.0 + 2.0 * sin(t * 10.0), 0.0001)
		assert_almost_eq(Conveyor.lamp_energy(t, false), 2.5 + sin(t * 9.0) * 1.5, 0.0001)
	assert_eq(LaunchPad.beacon_energy(0.05, false, false), 7.0)
	assert_eq(LaunchPad.beacon_energy(0.2, false, false), 0.4)
	assert_almost_eq(RobotVisual.work_light(0.1, false), 3.0, 0.0001)
	assert_almost_eq(RobotVisual.work_light(0.3, false), 0.6, 0.0001)
	assert_eq(Rocket.flash_alpha(0.9, false), 0.9)


func test_the_screen_flash_is_capped() -> void:
	assert_eq(Rocket.flash_alpha(0.9, true), 0.15)
	assert_eq(Rocket.flash_alpha(0.1, true), 0.1)


func test_the_old_television() -> void:
	assert_eq(TvBroadcast.snow_rate(false), 30.0)
	assert_eq(TvBroadcast.snow_rate(true), 4.0)
	assert_eq(TvBroadcast.snow_grey(0.9, false), 0.9)
	assert_lt(TvBroadcast.snow_grey(1.0, true) - TvBroadcast.snow_grey(0.0, true), 0.25, "pale specks")


# --- Lights that come back on -----------------------------------------------------------------------

## What one stutter that starts at `at` shows at second `t`.
func _stutter(t: float, at: float) -> float:
	var p: float = 0.0
	for s: Array in PowerFx.STUTTER:
		if t < at:
			break
		p = s[0]
		at += float(s[1])
	return p


func test_a_whole_street_coming_on_stays_under_three_flashes_a_second() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var turns: Array[float] = []
	var starts: Array[float] = []
	for k: int in 40:  # as StreetPower.apply hands them over
		var delay: float = 0.25 + k * 0.35 + rng.randf() * 0.2
		if PowerFx.book(turns, 100.0, delay):
			starts.append(delay)
	assert_gt(starts.size(), 3, "some of them do stutter")
	var all := func(t: float) -> float:
		var sum: float = 0.0
		for at: float in starts:
			sum += _stutter(t, at)
		return sum
	assert_lt(_flashes(all, 0.1, 20.0), 3.0)


func test_two_lamps_of_one_beat_stutter_together() -> void:
	var turns: Array[float] = []
	assert_true(PowerFx.book(turns, 10.0, 0.5))
	assert_true(PowerFx.book(turns, 10.01, 0.5), "the bench and the bay's lamp")
	assert_false(PowerFx.book(turns, 10.0, 1.0), "another soon after fades")
	assert_true(PowerFx.book(turns, 20.0, 0.5), "and later it is free again")


func test_calm_lamps_come_up_in_one_fade() -> void:
	Settings.reduce_flashing = true
	assert_false(PowerFx.may_stutter(0.0))
	var lamp := OmniLight3D.new()
	lamp.light_energy = 2.0
	add_child_autofree(lamp)
	PowerFx.flicker_on(self, [], [lamp])
	var last: float = 0.0
	var fell: bool = false
	for i: int in 60:
		await wait_process_frames(1)
		fell = fell or lamp.light_energy < last - 0.001
		last = lamp.light_energy
		if last >= 1.999:
			break
	await wait_seconds(0.5)
	assert_false(fell, "it only ever gets brighter")
	assert_almost_eq(lamp.light_energy, 2.0, 0.001, "and holds")


# --- Live, and in the shaders ----------------------------------------------------------------------

func test_a_burning_engine_goes_steady_the_moment_it_is_turned_on() -> void:
	var plume := RocketPlume.new()
	add_child_autofree(plume)
	plume.set_process(false)
	plume.power = 1.0
	var spread := func() -> float:
		var lo: float = INF
		var hi: float = -INF
		for i: int in 40:
			plume._process(0.013)
			lo = minf(lo, plume.light.light_energy)
			hi = maxf(hi, plume.light.light_energy)
		return hi - lo
	assert_gt(float(spread.call()), 0.5)
	Settings.reduce_flashing = true
	assert_almost_eq(float(spread.call()), 0.0, 0.001)
	Settings.reduce_flashing = false
	Settings.reduced_motion = true
	assert_almost_eq(float(spread.call()), 0.0, 0.001, "Reduced motion has it too")


func test_the_shaders_that_flicker_read_the_option() -> void:
	assert_true(ProjectSettings.has_setting("shader_globals/calm_light"))
	for nm: String in ["tractor_beam", "neon", "street_glass", "holo_sign", "rocket_plume"]:
		var sh := load("res://art/shaders/%s.gdshader" % nm) as Shader
		assert_string_contains(sh.code, "global uniform float calm_light;")


## Lumi's scoop had no calm version: its light, the glint, his eyes and the pool under him all beat with it.
func test_the_scoop_leaves_eyes_and_floor_steady() -> void:
	var model := PatchModel.new()
	model.preview_variant = "aurora"
	add_child_autofree(model)
	Settings.reduce_flashing = true
	var least: float = INF
	var most: float = 0.0
	for i: int in 60:
		if i % 10 == 0:
			model.hopper_pulse(0.7)
		model._update_ground(1.0 / 60.0)
		model._update_hopper(1.0 / 60.0)
		var l: float = model._pool_mat.albedo_color.get_luminance()
		least = minf(least, l)
		most = maxf(most, l)
	assert_lt(most - least, 0.02)
