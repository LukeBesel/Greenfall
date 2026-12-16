extends GutTest
## Rain falls only under a thick cloud deck in clear air (planet/rainfall.gd), so the dusty start
## of the game is dry and the first showers come over cleaned land.


func test_dusty_air_is_dry_whatever_the_clouds() -> void:
	assert_eq(Rainfall.wanted(0.85, 1.0), 0.0)
	assert_eq(Rainfall.wanted(0.85, 0.7), 0.0)


func test_thin_cloud_is_dry_whatever_the_air() -> void:
	assert_eq(Rainfall.wanted(0.35, 0.15), 0.0)
	assert_eq(Rainfall.wanted(0.6, 0.15), 0.0)


func test_thick_deck_over_clear_air_rains() -> void:
	assert_almost_eq(Rainfall.wanted(0.8, 0.4), 1.0, 0.0001)
	assert_gt(Rainfall.wanted(0.7, 0.4), 0.0)
	assert_lt(Rainfall.wanted(0.7, 0.4), 1.0)


func test_a_clean_patch_early_in_the_game_can_get_a_shower() -> void:
	var haze: float = LocalAir.haze_target(0.0, 0.0, 0.0, 1.0)
	assert_gt(Rainfall.wanted(0.75, haze), 0.0, "all clean round Lumi, nothing else on the planet")
	assert_eq(Rainfall.wanted(0.75, LocalAir.haze_target(0.0, 0.0, 0.0, 0.3)), 0.0, "a third clean: still dry")


func _precipitation(id: String) -> Rainfall:
	var world := Node3D.new()
	add_child_autofree(world)
	var sky := SkyDirector.new()
	world.add_child(sky)
	sky.set_process(false)
	sky.planet_sky = SkyDirector.load_planet_sky(id)
	sky.clouds = float(sky.planet_sky["weather"].get("start_clouds", 0.35))
	sky.eye_fn = func() -> Vector3: return Vector3(1000, 0, 0)
	var weather := Rainfall.attach(world, sky)
	weather.set_process(false)
	return weather


func test_rime_starts_clear_then_snow_settles_along_local_gravity() -> void:
	var weather := _precipitation("rime")
	var sky := weather.sky
	var wx: Dictionary = sky.planet_sky["weather"]
	weather._process(30.0)
	assert_false(weather.snowing)
	assert_eq(sky.snow, 0.0, "a clear first landing")
	assert_gt(Rainfall.snow_wanted(float(wx["cloud_max_clean"])), 0.0, "flurries remain possible on a healed Rime")
	sky.clouds = float(wx["cloud_max"])
	weather._process(4.0)
	assert_almost_eq(sky.snow, 0.2, 0.001, "ease into the snow")
	assert_true(weather.snowing)
	assert_true(weather.drops.emitting)
	assert_false(weather.drops.local_coords, "the flakes stay in the world when Lumi moves")
	assert_gt(weather.drops.global_position.x, 1000.0, "spawn above the local horizon")
	assert_lt((weather.drops.global_basis * weather.drops.direction).x, -0.85)
	assert_lt(weather.drops.initial_velocity_max, 2.0, "snow settles slowly")
	assert_eq(weather.wet, 0.0)
	assert_eq(sky.rain, 0.0)
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = true
	weather._process(0.05)
	assert_true(bool(weather._snow_mat.get_shader_parameter("gentle")))
	Settings.reduced_motion = reduced
	sky.fog_scale = 0.27
	weather._process(1.0)
	assert_false(weather.drops.visible, "no flakes on the map")
	sky.fog_scale = 1.0
	sky.space_fn = func() -> bool: return true
	weather._process(1.0)
	assert_false(weather.drops.emitting, "no snow in space")
	sky.clouds = 0.05
	weather._process(30.0)
	assert_eq(sky.snow, 0.0, "the same weather clock ends the shower")


func test_rimes_weather_clock_can_bring_snow_and_clear_it_again() -> void:
	var weather := _precipitation("rime")
	var sky := weather.sky
	var flags := GameState.flags
	GameState.flags = flags.duplicate(true)
	sky.frozen = true  # Stop the sun, leave the weather clock running.
	var wx: Dictionary = sky.planet_sky["weather"]
	var clear := float(wx["start_clouds"])
	# Pick the top, then bottom of the real table's range deterministically.
	wx["cloud_min"] = wx["cloud_max"]
	sky._weather_t = 0.0
	sky._process_sphere(40.0)
	weather._process(40.0)
	assert_almost_eq(float(GameState.flags["orbit_clouds"]), float(wx["cloud_max"]), 0.001)
	assert_eq(sky.snow, 1.0)
	wx["cloud_min"] = clear
	wx["cloud_max"] = clear
	sky._weather_t = 0.0
	sky._process_sphere(40.0)
	weather._process(40.0)
	assert_eq(sky.snow, 0.0)
	assert_false(weather.drops.visible)
	GameState.flags = flags


func test_first_flight_and_repair_keep_the_skin_of_the_ship_clear() -> void:
	var weather := _precipitation("verdance")
	var sky := weather.sky
	sky.haze = 0.0
	sky.clouds = 0.9
	sky._settle_weather(1.0, true, false, false)
	sky._settle_weather(59.0, false, false, false)
	weather._process(59.0)
	assert_eq(sky.rain, 0.0, "a clear minute for the opening briefing")
	sky._settle_weather(2.0, false, false, false)
	weather._process(30.0)
	assert_eq(sky.rain, 1.0, "normal weather resumes")
	sky._settle_weather(1.0, false, true, false)
	weather._process(1.0)
	assert_eq(sky.rain, 0.0, "the flight clears the rain")
	for i: int in 3:
		sky._settle_weather(60.0, false, false, true)
		weather._process(60.0)
		assert_false(weather.drops.emitting, "take all the time you need to repair")
	sky._settle_weather(29.0, false, false, false)
	weather._process(29.0)
	assert_eq(sky.rain, 0.0, "a pause to recover after the repair")
	sky._settle_weather(2.0, false, false, false)
	weather._process(1.0)
	assert_almost_eq(sky.rain, 0.05, 0.001, "rain returns gradually")


func test_other_worlds_keep_liquid_rain_and_their_dry_landing() -> void:
	for id: String in ["verdance", "anvil", "ochre", "tidewell"]:
		var weather := _precipitation(id)
		weather.sky.haze = 0.0
		weather._process(30.0)
		assert_eq(weather.sky.rain, 0.0, id)
		weather.sky.clouds = 0.85
		weather._process(30.0)
		assert_eq(weather.sky.rain, 1.0, id)
		assert_false(weather.snowing)
		assert_eq(weather.sky.snow, 0.0)
		assert_gt(weather.wet, 0.0)


func test_ground_soaks_fast_and_dries_slowly() -> void:
	var w: float = 0.0
	for i: int in 30:
		w = Rainfall.soak(w, 1.0, 1.0)
	assert_almost_eq(w, 1.0, 0.0001, "soaked within half a minute of a full shower")
	for i: int in 60:
		w = Rainfall.soak(w, 0.0, 1.0)
	assert_gt(w, 0.6, "still wet a minute after the rain")
	for i: int in 200:
		w = Rainfall.soak(w, 0.0, 1.0)
	assert_eq(w, 0.0, "dry again in under five minutes")


func test_snow_front_preserves_settling_and_reduced_motion() -> void:
	var gust := Rainfall.snow_drift(3.5,1.0,false)
	assert_gt(gust.x,Rainfall.snow_drift(0,1.0,false).x)
	assert_lt(gust.y,0.0)
	assert_eq(Rainfall.snow_drift(3.5,1.0,true),Rainfall.snow_drift(0,0.1,true))
