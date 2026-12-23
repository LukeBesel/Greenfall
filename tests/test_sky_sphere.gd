extends GutTest
## [orbE] SkyDirector's round-planet mode: the local clock follows the spin and the player's
## longitude, the inverse sets it back, the moon lights the night side, nights stay readable
## (ambient and exposure never drop to the flat sky's darkest), and the radius comes from the
## planet (globes differ in size).

var _flags: Dictionary
var _sd: SkyDirector
var _pos := Vector3(0, 1840, 0)


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags = {}
	_sd = SkyDirector.new()
	add_child_autofree(_sd)


func after_each() -> void:
	GameState.flags = _flags


func _setup(radius: float, p: Vector3, t: float) -> void:
	_pos = p
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	add_child_autofree(sun)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/orbit/orbit_sky.gdshader")
	_sd.player_fn = func() -> Vector3: return _pos
	_sd.weather_frozen = true
	_sd.setup_sphere(env, sun, mat, radius, t)


func test_local_time_round_trip() -> void:
	var p := Vector3(0.3, 0.8, -0.5).normalized() * 1840.0
	for t: float in [0.0, 0.1, 0.25, 0.5, 0.8, 0.99]:
		var s: float = SkyDirector.spin_for_local_time(t, p)
		assert_almost_eq(SkyDirector.local_time_at(s, p), t, 0.0001)


func test_noon_sun_overhead_and_quarter_lap_is_six_hours() -> void:
	var p := Vector3(0, 0, 1840)  # on the equator
	var s: float = SkyDirector.spin_for_local_time(0.5, p)
	assert_gt(SkyDirector.sphere_sun_dir(s).dot(p.normalized()), 0.9, "noon: sun high")
	var east := Vector3(1840, 0, 0)  # a quarter of the way round
	var dt: float = absf(SkyDirector.local_time_at(s, east) - 0.5)
	assert_almost_eq(dt, 0.25, 0.001)


func test_moon_on_the_night_side() -> void:
	var p := Vector3(0, 0, 1840)
	var s: float = SkyDirector.spin_for_local_time(0.0, p)  # midnight
	assert_gt(SkyDirector.sphere_moon_dir(s).dot(p.normalized()), 0.5)
	assert_lt(SkyDirector.sphere_sun_dir(s).dot(p.normalized()), 0.0)


func test_night_is_readable_and_day_is_lit() -> void:
	_setup(1840.0, Vector3(0, 0, 1840), 0.0)
	assert_almost_eq(_sd.time_of_day, 0.0, 0.001)
	assert_lt(_sd.daylight, 0.05)
	assert_gt(_sd.moon.light_energy, 0.3, "moonlight on the night side")
	assert_gt(_sd.env.ambient_light_energy, 0.85)
	assert_gt(_sd.env.tonemap_exposure, 1.5)
	_sd.time_of_day = 0.5  # photo mode / --time move the planet so the player's spot gets it
	_sd._process(0.0)
	assert_almost_eq(_sd.time_of_day, 0.5, 0.001)
	assert_gt(_sd.daylight, 0.95)
	assert_gt(_sd.sun.light_energy, 1.5)
	assert_false(_sd.moon.visible)


## SDFGI swaps the sky fill for its own probes, which left streets in shade pure black at noon.
func test_the_sky_fill_lights_the_shade_on_every_preset() -> void:
	_setup(1840.0, Vector3(0, 0, 1840), 0.5)
	var was: int = Settings.quality
	for q: int in 4:
		Settings.quality = q
		_sd.env.sdfgi_enabled = q >= Settings.Quality.HIGH  # what the preset asks for
		for t: float in [0.26, 0.5, 0.74, 0.0]:
			_sd.spin = SkyDirector.spin_for_local_time(t, _pos)
			_sd._apply_sphere()
			assert_false(_sd.env.sdfgi_enabled, "preset %d at %.2f" % [q, t])
			assert_gt(_sd.env.ambient_light_energy, 0.85)
	Settings.quality = was


func _lamp_layers() -> OrbitLayers:
	_setup(1840.0, Vector3(0, 0, 1840), 0.0)
	var layers := OrbitLayers.new()
	layers.sky = _sd
	layers.so = autofree(SliceOrbit.new())
	layers.so.w = add_child_autofree(Node3D.new())
	layers.so.day = add_child_autofree(OrbitDay.new())
	layers.so.day.set_process(false)
	layers.so.day.add_lamp(layers.so.w)
	add_child_autofree(layers)
	layers.set_process(false)
	return layers


func test_lumi_lamp_tracks_the_active_sky_until_juno_takes_over() -> void:
	var layers := _lamp_layers()
	var light := layers.so.day.lamp
	layers._process(0.0)
	assert_true(light.visible)
	assert_almost_eq(light.light_energy, 2.2, 0.001)
	_sd.time_of_day = 0.5
	_sd._process(0.0)
	layers._process(0.0)
	assert_false(light.visible)
	assert_almost_eq(light.light_energy, 0.0, 0.001)
	_sd.daylight = 0.5
	layers._process(0.0)
	assert_true(light.visible)
	assert_almost_eq(light.light_energy, 1.1, 0.001)
	var director := GlimDirector.new()
	director.name = "GlimDirector"
	layers.so.w.add_child(director)
	director.set_process(false)
	director.bot = autofree(GlimBot.new())
	Glim.set_found()
	layers._process(0.0)
	assert_same(director.bot.sky, _sd)
	assert_true(light.is_queued_for_deletion())
	assert_false(light.visible)
	assert_null(layers.so.day.lamp)
	_sd.daylight = 0.0
	layers._process(0.0)
	assert_null(layers.so.day.lamp, "the next night leaves the light to Juno")


func test_missing_lumi_lamp_is_safe_during_the_handoff() -> void:
	var layers := _lamp_layers()
	layers.so.day.lamp.free()
	layers._process(0.0)
	layers.so.day.release_lamp()
	assert_null(layers.so.day.lamp)


func test_clock_saves_and_advances() -> void:
	_setup(1840.0, Vector3(0, 0, 1840), 0.3)
	_sd.day_period_s = 100.0
	var t0: float = _sd.time_of_day
	_sd._process(10.0)
	assert_true(GameState.flags.has("orbit_spin"))
	assert_gt(_sd.time_of_day, t0)
	var spin: float = float(GameState.flags["orbit_spin"])
	var sd2 := SkyDirector.new()
	add_child_autofree(sd2)
	sd2.player_fn = func() -> Vector3: return _pos
	var sun := DirectionalLight3D.new()
	add_child_autofree(sun)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/orbit/orbit_sky.gdshader")
	sd2.setup_sphere(Environment.new(), sun, mat, 1840.0)  # no forced time: restore from the save
	assert_almost_eq(sd2.spin, spin, 0.0001)


func test_radius_comes_from_the_planet() -> void:
	_setup(2484.0, Vector3(0, 2484, 0), 0.5)  # Anvil-sized globe
	assert_almost_eq(float(_sd.sky_shader.get_shader_parameter("planet_r")), 2484.0, 0.01)
	assert_almost_eq(_sd.planet_radius, 2484.0, 0.01)


func test_one_turn_per_day_period() -> void:
	_setup(1840.0, Vector3(0, 0, 1840), 0.3)
	_sd.day_period_s = 1000.0
	Glim.set_found(true)  # no early-day clock multiplier
	var s0: float = _sd.spin
	for i: int in 100:
		_sd._process(1.0)  # 100 s = a tenth of a turn
	var turned: float = fposmod(_sd.spin - s0, TAU) / TAU
	# [v10pace] by day the clock runs at globe_day.day_speed (data/solar_system.json, item 107)
	assert_almost_eq(turned, 0.1 * float(SolarSystem.globe_day("verdance")["day_speed"]), 0.01, "the spin is the only clock (daytime, Juno found)")


func test_binary_sun_on_the_globe() -> void:
	_setup(1840.0, Vector3(0, 0, 1840), 0.5)
	assert_not_null(_sd.binary, "the globe has the BinarySun like every planet")
	assert_eq(_sd.binary.planet_id, "verdance")
	assert_eq(_sd.companion, _sd.binary.fill, "its fill is the companion light")
	assert_gt(_sd.binary.fill.light_energy, 0.0, "the companion's warm fill at noon")
	assert_false(_sd.binary.fill.shadow_enabled, "unshadowed (the primary carries shadows)")
	assert_gt(_sd.sun.light_energy, _sd.binary.fill.light_energy)
	_sd.time_of_day = 0.0
	_sd._process(0.0)
	assert_false(_sd.binary.fill.visible, "set with the suns at night")


func test_verdance_shade_lift_is_stable_and_does_not_raise_the_key() -> void:
	_setup(1840.0, Vector3(0, 0, 1840), 0.0)
	for t: float in [0.0, 0.5]:
		_sd.spin = SkyDirector.spin_for_local_time(t, _pos)
		_sd.planet_sky = {}
		_sd._apply_sphere()
		var fill: float = _sd.env.ambient_light_energy
		var key: float = _sd.sun.light_energy
		_sd.planet_sky = SkyDirector.load_planet_sky("verdance")
		_sd._apply_sphere()
		var lifted: float = _sd.env.ambient_light_energy
		assert_gt(lifted, fill)
		assert_lte(_sd.sun.light_energy, key)
		_sd._apply_sphere()
		assert_almost_eq(_sd.env.ambient_light_energy, lifted, 0.0001)


func test_gold_in_the_air_follows_clear_low_sun_without_altering_the_key() -> void:
	_setup(1840.0, Vector3(0, 0, 1840), 0.0)
	_sd.spin = SkyDirector.spin_for_local_time(0.278, _pos)
	_sd.planet_sky = SkyDirector.load_planet_sky("verdance")
	_sd._apply_sphere()
	var key: Color = _sd.sun.light_color
	var shade: Color = _sd.env.ambient_light_color
	var scatter: float = _sd.env.fog_sun_scatter
	var blur: float = _sd.sun.shadow_blur
	assert_gt(scatter, 0.0)
	assert_gt(blur, _sd._shadow_blur)
	_sd._apply_sphere()
	assert_eq(_sd.env.ambient_light_color, shade)
	assert_eq(_sd.sun.shadow_blur, blur)
	_sd.rain = 1.0
	_sd._apply_sphere()
	assert_eq(_sd.env.fog_sun_scatter, 0.0)
	assert_gt(_sd.env.ambient_light_color.r, shade.r)
	assert_eq(_sd.sun.light_color, key)
	assert_eq(_sd.sun.shadow_blur, _sd._shadow_blur)
	_sd.rain = 0.0
	_sd.spin = SkyDirector.spin_for_local_time(0.5, _pos)
	_sd._apply_sphere()
	assert_eq(_sd.env.fog_sun_scatter, 0.0)


func test_rotated_morning_and_far_side_share_one_clock() -> void:
	var home := Vector3(0.70827, 0.164034, -0.686619).normalized()
	_sd.align_sky(home, PlanetCfg.value("verdance", "sky_axis", {}))
	var axis := _sd.sky_frame
	assert_almost_eq(axis.determinant(), 1.0, 0.0001)
	assert_almost_eq((axis.transposed() * home).y, sin(deg_to_rad(44.0)), 0.001)
	for p: Vector3 in [home, Vector3.RIGHT, Vector3.UP, Vector3.FORWARD]:
		for t: float in [0.249, 0.50, 0.97]:
			var s: float = _sd.phase_for(t, p)
			var near: float = SkyDirector.local_time_at(s, axis.transposed() * p)
			var far: float = SkyDirector.local_time_at(s, axis.transposed() * -p)
			assert_almost_eq(near, t, 0.0001)
			assert_almost_eq(absf(near - far), 0.5, 0.0001)
	var noon := axis * SkyDirector.sphere_sun_dir(_sd.phase_for(0.5, home))
	assert_gt(noon.dot(home), 0.5)
	assert_lt(noon.dot(-home), -0.5)
	_sd.align_sky(home, {})
	assert_eq(_sd.sky_frame, Basis.IDENTITY)


## Lucas, 23 Dec: "I see shadows like moving back and forth". A shadow map turned a hair every frame
## lands on other pixels each time. The lights with shadows hold still between small steps.
func test_shadows_hold_still_between_small_steps_of_the_sun() -> void:
	_setup(1840.0, Vector3(0, 0, 1840), 0.4)
	for light: DirectionalLight3D in [_sd.sun, _sd.moon]:
		_sd.spin = SkyDirector.spin_for_local_time(0.4, _pos)
		_sd._apply_sphere()
		var turns: int = 0
		var last: Basis = light.global_basis
		var first: Basis = last
		for k: int in 600:  # ten seconds of a normal day
			_sd.spin += TAU / _sd.day_period_s * 0.7 / 60.0
			_sd._apply_sphere()
			var sky: Vector3 = SkyDirector.sphere_sun_dir(_sd.spin) if light == _sd.sun else SkyDirector.sphere_moon_dir(_sd.spin)
			assert_lt(rad_to_deg(light.global_basis.z.angle_to(_sd.sky_frame * sky)), 0.3, "never far behind the sky")
			turns += 1 if light.global_basis != last else 0
			last = light.global_basis
		assert_between(turns, 2, 8, "it follows in a few small steps, not in 600")
		assert_gt(rad_to_deg(light.global_basis.z.angle_to(first.z)), 0.5, "and it does follow")
