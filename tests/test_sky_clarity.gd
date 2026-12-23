extends GutTest
## [sky] The sky clears as the whole planet heals: SkyDirector.clarity follows the cleaned share
## (quick at first, full at 60%), reaches the sky shader, and thins the far haze; a loaded save
## starts with its own sky instead of fading in from dusty. The golden hour has an amber key.

var _flags: Dictionary
var _sd: SkyDirector
var _pos := Vector3(0, 0, 1840)
var _share: float = 0.0


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags = {}
	_sd = SkyDirector.new()
	add_child_autofree(_sd)


func after_each() -> void:
	GameState.flags = _flags


func _setup(t: float) -> void:
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	add_child_autofree(sun)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/orbit/orbit_sky.gdshader")
	_sd.player_fn = func() -> Vector3: return _pos
	_sd.clean_fn = func() -> float: return _share
	_sd.weather_frozen = true
	_sd.frozen = true
	_sd.setup_sphere(env, sun, mat, 1840.0, t)


func test_clarity_curve() -> void:
	assert_almost_eq(SkyDirector.clarity_of(0.0), 0.0, 0.0001)
	assert_almost_eq(SkyDirector.clarity_of(0.6), 1.0, 0.0001)
	assert_almost_eq(SkyDirector.clarity_of(1.0), 1.0, 0.0001)
	assert_gt(SkyDirector.clarity_of(0.05), 0.12, "the first hexes show in the sky")
	var last: float = -1.0
	for i: int in 13:
		var c: float = SkyDirector.clarity_of(i * 0.05)
		assert_true(c >= last, "never falls as the planet heals")
		last = c


func test_loaded_save_starts_clear_and_reaches_the_shader() -> void:
	_share = 0.45
	_setup(0.5)
	_sd._process(0.016)  # the first sample snaps: no fade from dusty on load
	assert_almost_eq(_sd.clarity, SkyDirector.clarity_of(0.45), 0.01)
	assert_almost_eq(float(_sd.sky_shader.get_shader_parameter("clarity")), _sd.clarity, 0.0001)


func test_a_healed_planet_has_clearer_air() -> void:
	_setup(0.5)
	_sd.haze = 0.2
	_sd.clarity = 0.0
	_sd._apply_sphere()
	var fog_dirty: float = _sd.env.fog_density
	_sd.clarity = 1.0
	_sd._apply_sphere()
	assert_lt(_sd.env.fog_density, fog_dirty, "far land clearer on a healed planet")


func test_golden_hour_key_is_amber() -> void:
	_setup(0.5)
	# Walk the clock until the primary stands low (about 8 degrees) in the west.
	var t: float = 0.5
	while t < 0.8:
		_sd.time_of_day = t
		_sd._process(0.0)
		var e1: float = SkyDirector.sphere_sun_dir(_sd.spin).dot(_pos.normalized())
		if e1 < 0.14:
			break
		t += 0.002
	assert_gt(_sd.sun.light_energy, 0.3, "still sunlit")
	var c: Color = _sd.sun.light_color
	assert_gt(c.r - c.b, 0.4, "amber, not white (%s)" % c)


func test_every_planet_sky_file_names_real_uniforms() -> void:
	var names: Dictionary = {}
	for u: Dictionary in (preload("res://planet/orbit/orbit_sky.gdshader") as Shader).get_shader_uniform_list(true):
		names[str(u["name"])] = true
	assert_true(names.has("clarity") and names.has("day_stars") and names.has("rime_on"), "the sky's own uniforms are listed")
	for id: String in ["verdance", "ochre", "tidewell", "anvil", "rime"]:
		var sky: Dictionary = SkyDirector.load_planet_sky(id)
		assert_false(sky.is_empty(), "data/globe_skies/%s.json parses" % id)
		for k: String in sky.get("shader", {}):
			assert_true(names.has(k.trim_suffix("_clean")), "%s: %s is a sky uniform" % [id, k])


func test_verdance_reuses_the_bank_texture_between_visits() -> void:
	_setup(0.249)
	_sd._load_planet_sky("verdance")
	var tex := _sd.sky_shader.get_shader_parameter("cloud_noise") as ImageTexture
	assert_not_null(tex)
	assert_eq(tex.get_size(), Vector2(256, 256))
	assert_same(tex, SkyDirector._bank_texture())
	assert_eq(tex.get_format(), Image.FORMAT_RG8)


func test_night_activity_varies_with_real_rotations_and_world() -> void:
	var bearings := {}
	for pid in ["verdance","ochre","tidewell","rime","anvil"]:
		var first := SkyDirector.night_activity(pid,0)
		assert_false(bearings.has(first.z), "distinct magnetic pole for " + pid)
		bearings[first.z] = true
		var next := SkyDirector.night_activity(pid,1)
		assert_gt(first.x,next.x)
		assert_eq(first,SkyDirector.night_activity(pid,0))
		assert_true(first.is_finite())
	assert_ne(SkyDirector.night_activity("rime",0),SkyDirector.night_activity("ochre",0))


func test_frozen_sky_does_not_advance_night_cycle() -> void:
	_setup(0.97)
	var start := _sd._sky_turns
	_sd._process_sphere(1.0)
	assert_eq(_sd._sky_turns,start)
	_sd.frozen = false
	_sd._process_sphere(1.0)
	assert_gt(_sd._sky_turns,start)
	assert_eq(GameState.flags["sky_turns_"+_sd._sky_world],_sd._sky_turns)


## Each new value has the graphics chip draw the sky's light map again (SkyDirector._put_sky).
func test_on_low_the_sky_follows_ten_times_a_second_and_at_once_when_lumi_moves() -> void:
	var was: int = Settings.quality
	Settings.quality = Settings.Quality.LOW
	_setup(0.5)
	var clock := func() -> float: return float(_sd.sky_shader.get_shader_parameter("cloud_t"))
	_sd._process(0.01)
	var first: float = clock.call()
	_sd._process(0.04)
	assert_eq(clock.call(), first, "two frames later the sky is the one that was drawn")
	_sd._process(0.07)
	assert_almost_eq(clock.call(), first + 0.11, 0.001, "a tenth of a second later it has moved on")
	_pos = _pos.rotated(Vector3.UP, 0.005)
	_sd._process(0.01)
	assert_almost_eq(clock.call(), first + 0.12, 0.001, "nine metres further")
	Settings.quality = Settings.Quality.MEDIUM
	_sd._process(0.01)
	assert_almost_eq(clock.call(), first + 0.13, 0.001, "on Medium in every frame")
	Settings.quality = was
