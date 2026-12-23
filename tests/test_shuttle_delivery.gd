extends GutTest
## The failed climb, WREN's report and each earned component survive the
## same checkpoints as the pilot, even when skipping a flight.

var _old: Array
var _hop: HubHop
var _cam: SphereCam
var _lumi: Patch
var _pad: Transform3D


func before_each() -> void:
	_old = [GameState.to_dict(), CradleMode.profile, Settings.reduced_motion, PlanetCfg.current,
		HubPlan._data, HubPlan.active_planet, Settings.subtitles_enabled]
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	GameState.flags["signal_tower"] = 1
	PlanetCfg.current = "verdance"
	HubPlan.active_planet = "verdance"
	Settings.reduced_motion = false
	Settings.subtitles_enabled = true
	# Keep the live sites and fittings. Shorten the time travel takes in the fixture.
	HubPlan.planet_data("verdance")
	HubPlan._data = HubPlan._data.duplicate(true)
	HubPlan._data["verdance"]["hub_defaults"]["hop"] = {"spool_s": 0.45, "fade_s": 0.05}


func after_each() -> void:
	GameState.from_dict(_old[0])
	CradleMode.profile = _old[1]
	Settings.reduced_motion = _old[2]
	PlanetCfg.current = _old[3]
	HubPlan._data = _old[4]
	HubPlan.active_planet = _old[5]
	Settings.subtitles_enabled = _old[6]
	HubPlan._mods_for = "?"


func _pilot() -> void:
	_hop = add_child_autofree(HubHop.new())
	_cam = add_child_autofree(SphereCam.new())
	_lumi = add_child_autofree(Patch.new())
	_lumi.set_physics_process(false)
	_lumi.input = SphereInput.new()
	_lumi.enable_sphere(_cam.surface, _cam)
	_pad = Transform3D(Basis.IDENTITY, Vector3.UP * _cam.surface.radius)
	_lumi.place_on_sphere(_pad * HubHop.STEP_OFF, -_pad.basis.z)


func _radio(heard: Array[String]) -> Wren:
	var radio: Wren = add_child_autofree(Wren.new())
	radio.set_process(false)
	radio.line_out.connect(func(line: String, _s: int) -> void: heard.append(line))
	return radio


func _gantry_route() -> SiteManager:
	HubPlan.wake("verdance", 9)
	_pilot()
	var sites: SiteManager = add_child_autofree(SiteManager.new())
	sites.set_process(false)
	sites.planet_id = "verdance"
	sites.prefabs.resize(10)
	var yard := SitePrefab.new()
	sites.add_child(yard)
	var up := Vector3(0.5, 0.5, -0.7).normalized()
	yard.global_transform = Transform3D(SphereGrid.frame(up), up * _cam.surface.radius)
	yard.is_built = true
	sites.prefabs[7] = yard
	var garden := SitePrefab.new()
	sites.add_child(garden)
	garden.global_transform = _pad
	garden.is_built = true
	sites.prefabs[9] = garden
	return sites


func test_skipping_the_first_climb_then_continuing_resumes_only_unsent_lines() -> void:
	var sites := _gantry_route()
	var grid := SphereGrid.new()
	grid.radius_m = _cam.surface.radius
	var terrain := SphereTerrain.new(grid)
	var checkpoint := {}
	_hop.hopped.connect(func(_i: int) -> void: checkpoint.merge(GameState.to_dict()))
	get_tree().process_frame.connect(func() -> void: _hop._skipped = true, CONNECT_ONE_SHOT)
	assert_true(await _hop.hop_with(sites, _lumi, _cam, terrain, 9, 7))
	assert_true(_hop._divert and _hop._skipped)
	assert_true(checkpoint.flags.get("rocket_frame_bent", false))
	var heard: Array[String] = []
	GameState.from_dict(checkpoint)
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	var radio := _radio(heard)
	Subtitles.film_hold(true)
	radio._process(1.0)
	Subtitles.film_hold(false)
	bar.hush(5.0)
	radio._process(1.0)
	assert_true(heard.is_empty(), "never before gameplay has the radio back")
	assert_gt(radio.queued(), 0, "give the report priority over companion directions")
	bar.hush(0.0)
	radio._process(1.0)
	assert_eq(heard.size(), 1)
	GameState.from_dict(GameState.to_dict())
	var resumed := _radio(heard)
	resumed._process(1.0)
	resumed._process(30.0)
	assert_eq(heard.size(), 2)
	assert_string_contains(" ".join(heard), "gravity")
	assert_string_contains(" ".join(heard), "frame, guidance, a fuel cell and thrusters")
	assert_eq(resumed.queued(), 0)
	assert_false(GameState.flags.has("wren_gantry"))


func test_gantry_impact_keeps_the_camera_on_the_pilot_when_controls_change(
		action: String = use_parameters(["interact", "move_forward", "release", "watch"])) -> void:
	var sites := _gantry_route()
	HubPlan._data["verdance"]["hub_defaults"]["hop"].merge({"leg_s": 0.9, "land_s": 0.4})
	var grid := SphereGrid.new()
	grid.radius_m = _cam.surface.radius
	var terrain := SphereTerrain.new(grid)
	terrain.macro_amp = 0.0
	terrain.detail_amp = 0.0
	var zoom := _cam.distance
	var bar: Subtitles
	if action == "watch":
		# The fixture has no world HUD to hide. Supply the same low
		# placement as boarding, with all ordinary radio slots occupied.
		bar = add_child_autofree(Subtitles.new())
		bar.set_process(false)
		bar._clock = 20.0
		bar._starts.assign([0.0, 6.0, 12.0])
		Subtitles.force_low(true)
	if action == "release":
		Input.action_press("move_forward")
	var last := {}
	var watch := func() -> void:
		if not _hop._grounded:
			return
		if last.is_empty():
			if action == "release":
				Input.action_release("move_forward")
			elif action != "watch":
				Input.action_press(action)
		last.focus = _cam._focus
		last.zoom = _cam.distance
	get_tree().process_frame.connect(watch)
	assert_true(await _hop.hop_with(sites, _lumi, _cam, terrain, 9, 7))
	get_tree().process_frame.disconnect(watch)
	if bar:
		Subtitles.force_low(false)
		assert_eq(bar.current_text(), tr("Losing height. Set down at Gantry Works."))
		assert_eq(bar.starts_total, 1, "a single warning during the failed climb")
	Input.action_release("interact")
	Input.action_release("move_forward")
	assert_eq(_hop._skipped, action == "interact")
	assert_eq(_hop.parked().condition, ShipModel.COND_WRECK)
	assert_eq(GameState.flags.get("wren_gantry"), 1)
	assert_true(_lumi.can_process() and _lumi.visible and _cam.target == _lumi)
	assert_false(last.is_empty(), "the input landed during the hard touchdown")
	if last.is_empty():
		return
	assert_lt(_cam._focus.distance_to(last.focus), 0.02, "no jump between the cockpit and pad")
	assert_almost_eq(_cam.distance, float(last.zoom), 0.01)
	if action == "watch":
		assert_not_null(_hop._out_tw, "an idle pilot still climbs out")
		_hop._end_climb_out()
	else:
		assert_null(_hop._out_tw, "the pilot is already on foot")
		if _hop._walk_pan:
			_hop._walk_pan.custom_step(0.6)
	assert_eq(_cam.follow_focus_offset, Vector3.ZERO)
	assert_almost_eq(_cam.distance, zoom, 0.01)


func test_legacy_damage_and_prepaid_crane_never_request_missing_parts() -> void:
	var heard: Array[String] = []
	var radio := _radio(heard)
	GameState.flags["rocket_frame_bent"] = true
	radio._process(1.0)
	GameState.flags["wren_gantry"] = 2
	HubPlan.wake("verdance", 7)
	radio._process(30.0)
	assert_false(GameState.flags.has("wren_gantry"))
	assert_true(heard.is_empty())


func test_the_call_after_the_crash_comes_before_her_other_lines() -> void:
	var heard: Array[String] = []
	var radio := _radio(heard)
	GameState.flags["rocket_frame_bent"] = true
	GameState.flags["wren_gantry"] = 1
	radio.speak("Half charged.", 1)
	for k: int in 3:
		radio._process(30.0)
	assert_eq(heard.size(), 3, str(heard))
	assert_string_contains(heard[0], tr("Lumi? There you are. Verdance's gravity is stronger than I calculated."))
	assert_eq(heard[2], "Half charged.")


func test_the_fitted_dish_turns_on_its_mount_and_only_the_fitted_cell_charges() -> void:
	var ship: ShipModel = add_child_autofree(ShipModel.new())
	HubPlan.wake("verdance", 7)
	ship.refit(1)
	ship.set_preflight(0.45)
	assert_null(ship._guide_dish)
	HubPlan.wake("verdance", 8)
	ship.refit(2)
	var resting := ship._guide_dish.transform
	ship.set_preflight(0.45)
	assert_eq(ship._guide_dish.get_parent(), ship.piece_node("chart"))
	assert_true(ship._guide_dish.position.is_equal_approx(resting.origin))
	assert_gt(absf(ship._guide_dish.rotation.y), 0.3)
	assert_eq(ship._cell_power, 0.0)
	HubPlan.wake("verdance", 2)
	GameState.from_dict(GameState.to_dict())
	ship.refit(3)
	var window := ship._mats["cellglow"] as StandardMaterial3D
	ship._process(0.01)
	var idle := window.emission_energy_multiplier
	ship.set_preflight(0.5)
	ship._process(0.01)
	var charging := window.emission_energy_multiplier
	assert_gt(charging, idle)
	ship.set_preflight(1.0)
	ship._process(0.01)
	assert_gt(window.emission_energy_multiplier, charging)
	assert_true(ship._guide_dish.basis.is_equal_approx(Basis.IDENTITY))
	Settings.reduced_motion = true
	ship.set_preflight(0.45)
	assert_true(ship._guide_dish.basis.is_equal_approx(Basis.IDENTITY))


func test_normal_and_skipped_boarding_end_with_the_same_lock_and_power() -> void:
	for site: int in [9, 7, 8, 2, 4]:
		HubPlan.wake("verdance", site)
	Homeward.state()["drive"] = 5
	GameState.from_dict(GameState.to_dict())
	_pilot()
	_hop._board(_pad, _lumi, _cam, false)
	var ship := _hop.ship
	for skip: bool in [false, true]:
		_hop._grounded = false
		_hop._skipped = skip
		if skip:
			ship.set_preflight(0.2)
		await _hop._spool(_pad, _cam, _lumi)
		assert_eq(ship._cell_power, 1.0)
		assert_true(ship._guide_dish.basis.is_equal_approx(Basis.IDENTITY))
		_hop._touch_down(_pad, true)
		assert_eq(ship._cell_power, 0.0)
	_hop._release_radio()


func test_garden_radio_stays_local_and_remembers_what_lumi_heard() -> void:
	var heard: Array[String] = []
	var radio := _radio(heard)
	radio._garden_site = 8
	radio._garden_call(2)
	assert_eq(radio.queued(), 0, "leaving cancels the previous town's line")
	for site: int in [7, 8, 2, 4]:
		radio._garden_site = site
		var line := radio.garden_line(site)
		assert_ne(line, "")
		assert_false(heard.has(line))
		radio._garden_call(site)
		assert_false(GameState.flags.has("wren_garden_%d" % site))
		radio._process(30.0)
		assert_has(heard, line)
		assert_eq(radio.garden_line(site), "")
	assert_eq(heard.size(), 4)
	GameState.flags.erase("wren_garden_8")
	PlanetCfg.current = "ochre"
	assert_eq(radio.garden_line(8), "")
