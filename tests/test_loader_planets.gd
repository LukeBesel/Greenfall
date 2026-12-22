extends GutTest
## [loader2] The loading screen's picture has colours for every planet of the system, and any
## planet without them (or a bad data override) still paints a valid picture.

const KEYS: Array[String] = ["land_a", "land_b", "land_dark", "sea_shallow", "sea_deep", "sea_level",
	"green_sea", "cloud", "cloud_amt", "haze", "sun_col", "sky_low"]


func test_every_system_planet_has_loader_colours() -> void:
	for p: Dictionary in Homeward.planets():
		var id: String = str(p.get("id", ""))
		assert_true(LoadingScreen.PLANET_LOOKS.has(id), "the loader has colours for %s" % id)


func test_flights_name_the_planet_and_plain_continue_uses_the_normal_loader() -> void:
	var path := "res://scenes/slice.tscn"
	for k: int in Homeward.planets().size():
		var id := str(Homeward.planet_def(k)["id"])
		assert_eq(LoadingScreen.flight_name(path, id, true), Homeward.planet_name(k))
		assert_eq(LoadingScreen.flight_name(path, id, false), "")
	assert_eq(LoadingScreen.flight_name("res://scenes/main_menu.tscn", "ochre", true), "")


func _covered_loader() -> LoadingScreen:
	var vp := SubViewport.new()
	add_child_autofree(vp)
	var layer := LoadingScreen.new()
	vp.add_child(layer)
	layer.set_process(false)
	layer._alpha = 1.0
	return layer


func test_an_idle_loading_gate_never_blocks_a_later_mouse_click() -> void:
	var layer := _covered_loader()
	layer._alpha = 0.0
	layer.active = true
	layer._process(1.0 / 30.0)
	layer._process(1.0 / 30.0)
	layer.active = false
	layer._process(0.1)
	assert_false(layer.visible, "no transition requested, so the workbench still owns the pointer")
	assert_eq(layer._alpha, 0.0)
	layer.active = true
	# Give a real transition its first visible frame without switching scenes.
	layer._stage = 6
	layer._process(1.0 / 30.0)
	assert_true(layer.visible, "a real load shields its scene")


func test_covered_draws_wait_for_every_material_and_ignore_one_hitch() -> void:
	var layer := _covered_loader()
	var vp := layer.get_viewport()
	for duration: int in [16667, 33333, 900000, 16667, 66667]:
		layer._skip_covered_draw(duration, true)
		assert_false(vp.disable_3d, "regular pacing and isolated hitches keep the scene drawing")
	layer._skip_covered_draw(200000, false)
	layer._skip_covered_draw(200000, false)
	assert_false(vp.disable_3d, "the shader rig still has work")
	layer._alpha = 0.99
	layer._skip_covered_draw(200000, true)
	assert_false(vp.disable_3d, "even a partly visible world must still render")
	layer._alpha = 1.0
	layer._skip_covered_draw(200000, true)
	assert_true(vp.disable_3d, "only the 2D loading picture needs to draw")
	layer.active = true
	layer._stage = 4
	layer._fade_out(1.0 / 60.0, 1000000)
	assert_false(vp.disable_3d, "the world draws before the first translucent frame")
	assert_almost_eq(layer._alpha, 0.5, 0.001, "a long draw still leaves an intermediate fade frame")
	layer._fade_out(1.0 / 60.0, 1000000)
	assert_false(layer.active, "the completed scene is playable after the fade")


func test_loader_teardown_only_restores_the_view_it_suspended() -> void:
	for already_covered: bool in [false, true]:
		var layer := _covered_loader()
		var vp := layer.get_viewport()
		vp.disable_3d = already_covered
		layer._skip_covered_draw(180000, true)
		layer._skip_covered_draw(180000, true)
		assert_true(vp.disable_3d)
		layer.free()
		assert_eq(vp.disable_3d, already_covered, "leave any cinematic's existing cover intact")


func test_shuttle_stays_on_actual_progress_and_holds_still_in_reduced_motion() -> void:
	var pilot := LoadingScreen.Flight
	var start := pilot.shuttle_pose(0.0, 0.0, false)
	var cruise := pilot.shuttle_pose(0.45, 0.7, false)
	var waiting := pilot.shuttle_pose(0.45, 1.8, false)
	var finish := pilot.shuttle_pose(1.0, 0.0, false)
	assert_lt(start.get_rotation(), 0.0)
	assert_gt(finish.get_rotation(), 0.0)
	assert_lt(cruise.origin.y, start.origin.y)
	assert_ne(cruise.origin.y, waiting.origin.y, "the flight is still alive during a hold")
	assert_eq(cruise.origin.x, waiting.origin.x, "no fake progress while waiting")
	assert_eq(pilot.shuttle_pose(0.45, 0.7, true), pilot.shuttle_pose(0.45, 1.8, true))
	assert_eq(pilot.shuttle_pose(2.0, 1.8, true).origin.x, 1.0)


func test_every_look_sets_every_uniform() -> void:
	var src: String = FileAccess.get_file_as_string("res://ui/loading_planet.gdshader")
	for id: String in LoadingScreen.PLANET_LOOKS:
		var look: Dictionary = LoadingScreen.PLANET_LOOKS[id]
		for k: String in KEYS:
			assert_true(look.has(k), "%s sets %s (a switch back from another planet resets it)" % [id, k])
			var re := RegEx.create_from_string("uniform\\s+\\w+\\s+%s\\b" % k)
			assert_not_null(re.search(src), "the shader has a uniform %s" % k)


func test_unknown_planet_falls_back_to_verdance() -> void:
	var ld: LoadingScreen = get_tree().root.get_node_or_null("Loader") as LoadingScreen
	if ld == null:
		pending("no Loader autoload in this run")
		return
	var was: String = ld.planet_id
	ld.set_planet("no_such_planet")
	assert_eq(ld.planet_id, "verdance")
	ld.set_planet("ochre")
	assert_eq(ld.planet_id, "ochre")
	ld.set_planet(was if was != "" else "verdance")


func test_data_look_tolerates_any_shape() -> void:
	assert_true(LoadingScreen._data_look("verdance") is Dictionary)
	assert_true(LoadingScreen._data_look("no_such_planet").is_empty())


func test_lumi_keeps_scooping_while_actual_load_progress_waits() -> void:
	var s := 0.4
	var start := LoadingScreen.Scoop.pickup_at(LoadingScreen.Scoop.phase(0.1, false))
	var lifted := LoadingScreen.Scoop.pickup_at(LoadingScreen.Scoop.phase(0.95, false))
	assert_lt(lifted.y, start.y - 8.0)
	assert_lt(lifted.x, start.x - 8.0)
	assert_eq(LoadingScreen.Scoop.phase(0.95, true), LoadingScreen.Scoop.phase(0.1, true), "reduced motion")
	for i: int in 100:
		s = LoadingScreen.progress_step(s, 0.4, 0.05)
	assert_eq(s, 0.4, "sorting animation never fakes progress")
	assert_eq(LoadingScreen.progress_step(s, 0.2, 0.1), s, "new stage cannot rewind the bar")
	assert_lte(LoadingScreen.progress_step(s, 1.0, 2.0), 0.441, "bounded travel on a late frame")
	for i: int in 200:
		s = LoadingScreen.progress_step(s, 1.0, 0.02)
	assert_eq(s, 1.0)


func test_title_descends_to_lumi_and_loops_without_a_cut() -> void:
	var high := TitleCinematic.camera_pose(0.0)
	var close := TitleCinematic.camera_pose(TitleCinematic.CLOSE)
	assert_gt(high.origin.y, 8.0)
	assert_lt(close.origin.y, 2.5)
	var prev := high
	var max_step := 0.0
	var max_angle := 0.0
	for i: int in range(1, int(TitleCinematic.LOOP * 30.0) + 1):
		var now := TitleCinematic.camera_pose(i / 30.0)
		max_step = maxf(max_step, prev.origin.distance_to(now.origin))
		max_angle = maxf(max_angle, prev.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion()))
		prev = now
	assert_lt(max_step, 0.11, "no jumps at the close pass or loop seam")
	assert_lt(max_angle, deg_to_rad(1.0), "the gaze also moves continuously")
	assert_true(prev.is_equal_approx(high))
	assert_true(TitleCinematic.camera_pose(2.0, true).is_equal_approx(close))
	assert_true(TitleCinematic.camera_pose(52.0, true).is_equal_approx(close))


## Lumi is on the title for the whole loop, right of the menu, on 16:9 and 16:10; so is Juno,
## who keeps clear of the big title; and the pod stands in the close picture.
func test_title_keeps_lumi_and_juno_in_the_picture() -> void:
	var up := tan(deg_to_rad(21.0))  # half of the title camera's 42 degree field of view
	var juno_at := Vector3(0.0, 0.32, 0.0) + Basis(Vector3.UP, TitleCinematic.FACE) * GlimBot.FOLLOW_OFFSET
	for aspect: float in [16.0 / 9.0, 16.0 / 10.0]:
		for i: int in int(TitleCinematic.LOOP * 4.0):
			var pose := TitleCinematic.camera_pose(i / 4.0)
			var lumi := _on_screen(pose, TitleCinematic.LUMI_AT, up, aspect)
			assert_between(lumi.x, 0.6, 0.85, "Lumi at %.2f s" % (i / 4.0))
			assert_between(lumi.y, 0.4, 0.75, "Lumi at %.2f s" % (i / 4.0))
			var juno := _on_screen(pose, juno_at, up, aspect)
			assert_between(juno.x, 0.54, 0.95, "Juno at %.2f s" % (i / 4.0))
			assert_between(juno.y, 0.1, 0.75, "Juno at %.2f s" % (i / 4.0))
		var pod := _on_screen(TitleCinematic.camera_pose(TitleCinematic.CLOSE), TitleCinematic.POD_AT + Vector3.UP, up, aspect)
		assert_between(pod.x, 0.6, 0.97)


## Where a point lands on the screen, 0..1 from the top left.
func _on_screen(pose: Transform3D, point: Vector3, up: float, aspect: float) -> Vector2:
	var p := pose.affine_inverse() * point
	return Vector2(0.5 + p.x / -p.z / (up * aspect) * 0.5, 0.5 - p.y / -p.z / up * 0.5)


func test_only_the_first_real_ochre_transfer_gets_the_first_orbit_caption() -> void:
	var receipt := {"home_first_orbit": true}
	assert_true(LoadingScreen.opening_flight("ochre", "Ochre", receipt))
	assert_false(LoadingScreen.opening_flight("ochre", "", receipt), "a Continue has no route")
	assert_false(LoadingScreen.opening_flight("ochre", "Ochre", {}), "a revisit has no first-flight flag")
	assert_false(LoadingScreen.opening_flight("verdance", "Verdance", receipt), "never stamped on return")


func test_orbital_transfer_carries_the_paid_ship_and_clears_it_before_landing() -> void:
	var flags := GameState.flags
	var profile := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {"ship_fittings": ShipModel.PIECES.duplicate()}
	for tier: int in [5, 6, 7]:
		Homeward.state()["drive"] = tier
		var layer := _covered_loader()
		assert_null(layer._flight, "ordinary loading has no second 3D world")
		layer.flight_destination = "Ochre"
		layer.first_orbit = true
		layer._flight = LoadingScreen.Flight.new()
		var view := layer._flight
		layer.add_child(view)
		assert_true(view.own_world_3d)
		assert_eq(view.ship.tier, tier)
		assert_eq(view.ship.pieces, HubPlan.rocket_fittings(GameState.flags))
		assert_eq(view.ship._glow_col, ShipStyle.glow_color())
		assert_eq(view.ship._legs_k, 0.0)
		assert_gte(view._engines.size(), 6, "both wing fittings burn alongside the main engines")
		for trail: MeshInstance3D in view.ship._banners:
			assert_false(trail.visible, "no second set of exhaust strips clipped to the portrait")
		var camera := view.get_camera_3d()
		var still := camera.transform
		view.track(1.0, true)
		assert_eq(camera.transform, still, "hold the bank in reduced motion and on slow renders")
		var frame := Rect2(Vector2.ZERO, Vector2(view.size)).grow(-5.0)
		for progress: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			view.track(progress, false)
			for jet: RocketPlume in view._engines:
				var bell := camera.unproject_position(jet.global_position)
				var radius := jet.radius * view.size.x / camera.size
				assert_true(frame.grow(-radius).has_point(bell), "Mk %d engine in frame at %.2f" % [tier, progress])
		assert_ne(camera.transform, still)
		Homeward.state()["drive"] = 0
		assert_eq(view.ship.tier, tier, "the destination cannot refit a ship already in flight")
		layer._fade_out(1.0, 16667)
		assert_null(layer._flight)
		assert_true(view.is_queued_for_deletion())
		assert_eq(layer.flight_destination, "")
		assert_false(layer.first_orbit)
	GameState.flags = flags
	CradleMode.profile = profile


func test_localized_transfer_captions_clear_the_wing_and_exhaust() -> void:
	var original := TranslationServer.get_locale()
	for code: String in Settings.SYSTEM_LOCALES:
		TranslationServer.set_locale(code)
		CJKFallback.apply(code)
		for screen: Vector2 in [Vector2(854, 480), Vector2(1024, 768), Vector2(1920, 1080)]:
			var k := minf(screen.y / 720.0, screen.x / 1110.0)
			var width := screen.x * (LoadingScreen.Flight.CAPTION_END - 0.09)
			var title := UITheme.face("semibold", roundi(5 * k))
			var detail := UITheme.face("cond", roundi(3 * k))
			for k_planet: int in Homeward.planets().size():
				var dest := Homeward.planet_name(k_planet).to_upper()
				var fs := LoadingScreen.flight_text_size(title, dest, 62 * k, width)
				assert_lte(title.get_string_size(dest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, width)
			var status := tr("Approaching the landing pad").to_upper()
			var ss := LoadingScreen.flight_text_size(detail, status, 16 * k, width)
			assert_lte(detail.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x, width)
	TranslationServer.set_locale(original)
	CJKFallback.apply(original)


func test_progress_reports_real_work_and_holds_100_for_completion() -> void:
	assert_eq(LoadingScreen.status_line("Loading", 0.0, false), "Loading  ·  0%")
	assert_eq(LoadingScreen.status_line("Loading", 0.423, false), "Loading  ·  42%")
	assert_eq(LoadingScreen.status_line("Loading", 1.0, false), "Loading  ·  99%")
	assert_eq(LoadingScreen.status_line("Ready", 0.99, true), "Ready  ·  100%")


func test_measured_worker_group_finishes_only_its_own_progress_span() -> void:
	var budget := BuildBudget.begin(get_tree())
	BuildBudget.span(0.15, 0.40)
	BuildBudget.sub(0.4)
	var done := [false, false, false, false]
	var work := func(i: int) -> void:
		OS.delay_msec(3)
		done[i] = true
	var group := BuildBudget.add_group_task(work, done.size(), "progress check", 1)
	await BuildBudget.join_group(group, done.size())
	BuildBudget.end()
	assert_false(done.has(false))
	assert_almost_eq(budget.progress(), 0.40, 0.001)
	assert_false(BuildBudget._groups.has(group))


func test_heavy_mac_frame_does_not_starve_the_next_loading_update() -> void:
	assert_eq(BuildBudget.loading_slice_us(0, true), 24000)
	assert_eq(BuildBudget.loading_slice_us(16000, true), 32000)
	assert_eq(BuildBudget.loading_slice_us(316000, true), 48000)
	assert_eq(BuildBudget.loading_slice_us(316000, false), BuildBudget.MAX_SLICE_US)
	assert_lte(BuildBudget.loading_slice_us(316000, false), 60000, "a slow draw must not allow another long freeze on Windows or Linux")
	var budget := BuildBudget.begin_play(get_tree(), 1000)
	await BuildBudget.pause("first frame")
	assert_eq(budget._slice_us, 1000)
	BuildBudget.end()


func _spend_shared_slice(budget: BuildBudget) -> void:
	await BuildBudget.pause("first builder")
	# Model a long operation deterministically, without sleeping.
	budget._since -= 50000


func test_builders_waking_together_share_the_frame_budget() -> void:
	var budget := BuildBudget.begin_play(get_tree(), 24000)
	_spend_shared_slice(budget)
	await BuildBudget.pause("second builder")
	assert_eq(budget.frames, 1)
	assert_true(BuildBudget.due(), "the second builder must yield before starting another expensive job")
	await BuildBudget.check("next frame")
	assert_eq(budget.frames, 2)
	assert_eq(budget._slice_us, 24000)
	BuildBudget.end()


func test_continue_and_flight_block_hidden_overlays_only_until_fade_ends() -> void:
	var layer := LoadingScreen.new()
	add_child_autofree(layer)
	layer.set_process(false)
	var key := InputEventAction.new()
	for destination in ["", "Ochre"]:
		layer.flight_destination = destination
		layer.active = true
		for action in ["open_command", "open_globe", "open_codex", "open_upgrades", "pause", "photo_mode", "toggle_goals", "lens_view"]:
			key.action = action
			key.pressed = true
			assert_true(layer.blocks_shortcut(key), action)
			key.pressed = false
			assert_false(layer.blocks_shortcut(key), action)
		key.action = "ui_accept"
		key.pressed = true
		assert_false(layer.blocks_shortcut(key))
		layer._alpha = 0.01
		layer._fade_out(1.0, 1000000)
		key.action = "open_command"
		assert_false(layer.blocks_shortcut(key))
