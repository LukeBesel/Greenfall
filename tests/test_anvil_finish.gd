extends GutTest
## [anvil-finish] Anvil's finish moment (planet/planets/anvil/finish_scene.gd): the last furnace
## goes out and the sky clears. Rules its table keeps, and that the set builds, plays to its end,
## skips and frees without an error.

var _stage: Node3D
var _scene: AnvilFinish
var _old_scale: float = 1.0


func before_all() -> void:
	_old_scale = Engine.time_scale
	_stage = Node3D.new()
	add_child(_stage)
	_scene = AnvilFinish.build(_stage, {})
	await get_tree().process_frame


func after_all() -> void:
	Engine.time_scale = _old_scale
	if is_instance_valid(_stage):
		_stage.free()


func test_shots_run_in_order_and_cover_the_film() -> void:
	assert_eq(float(AnvilFinish.SHOTS[0][1]), 0.0, "the first shot starts the film")
	for i: int in range(1, AnvilFinish.SHOTS.size()):
		assert_gt(float(AnvilFinish.SHOTS[i][1]), float(AnvilFinish.SHOTS[i - 1][1]) + 3.0, "no shot shorter than three seconds")
	assert_eq(AnvilFinish.shot_at(0.0), 0)
	assert_eq(AnvilFinish.shot_at(AnvilFinish.DURATION), AnvilFinish.SHOTS.size() - 1)
	assert_between(AnvilFinish.DURATION, 20.0, 30.0, "about 20 to 30 seconds")
	var wide: float = float(AnvilFinish.SHOTS[-1][1])
	assert_gte(AnvilFinish.DURATION - (wide + AnvilFinish.WIDE_SETTLE_S), 1.5, "the last shot is held still at the end")


func test_the_line_is_short_and_points_nowhere_else() -> void:
	assert_lte(AnvilFinish.LINE.length(), 60, "one line of 60 characters or fewer")
	for word: String in ["Verdance", "Ochre", "Tidewell", "Rime", "Cradle", "home", "WREN"]:
		assert_false(AnvilFinish.LINE.contains(word), "it is Anvil's own moment, not the ending (%s)" % word)
	assert_gte(AnvilFinish.LINE_AT, float(AnvilFinish.SHOTS[-1][1]), "the line comes over the held wide shot")
	assert_gte(AnvilFinish.DURATION - AnvilFinish.LINE_AT - AnvilFinish.LINE_FADE_S, 2.5, "and is fully up for a few seconds")


func test_cues_are_in_order_inside_the_film() -> void:
	var prev: float = -1.0
	var ids: Dictionary = {}
	for c: Array in AnvilFinish.CUES:
		assert_gte(float(c[0]), prev, "cues in order: %s" % str(c[1]))
		assert_lt(float(c[0]), AnvilFinish.DURATION)
		assert_false(ids.has(c[1]), "each cue id once: %s" % str(c[1]))
		ids[c[1]] = true
		prev = float(c[0])


func test_the_set_is_built_from_the_pour() -> void:
	assert_not_null(_scene.camera, "it has its own camera")
	assert_eq(_scene.duration_s, AnvilFinish.DURATION)
	var site: Node3D = _scene.get_node_or_null("Site/AnvilSite_lava_forge") as Node3D
	assert_not_null(site, "the restored Lava Forge set")
	assert_eq(int(site.get_meta("stage")), 5)
	for nm: String in ["LavaChannel", "LavaPool", "TapHole", "LastSmoke", "RustHaze", "LastIngot/Ring/SeedStamp", "Lumi", "Juno"]:
		assert_not_null(site.get_node_or_null(nm), "the set has %s" % nm)
	assert_gt(_scene._grass.size() + _scene._plants.size(), 0, "there is green to grow")


func test_the_fire_goes_out_and_the_sky_clears() -> void:
	_scene.seek(2.0)
	var tap_hot: float = _scene._tap.emission_energy_multiplier
	var ring_seen: bool = _scene._ring.visible
	var sky_from: Color = (_scene._env.sky.sky_material as PhysicalSkyMaterial).rayleigh_color
	var cover_from: float = float(_scene._kit.terrain_mat.get_shader_parameter("restore"))
	_scene.seek(AnvilFinish.DURATION)
	assert_gt(tap_hot, 0.8, "the tap burns at the start")
	assert_lt(_scene._tap.emission_energy_multiplier, 0.2, "and is out at the end")
	assert_false(_scene._tap_light.visible, "the furnace's glow is gone")
	assert_lt(float(_scene._pool.get_shader_parameter("heat")), 0.15, "the pool has cooled")
	assert_gt(float(_scene._pour.get_shader_parameter("tail")), _scene._pour_len, "the whole channel has cooled")
	assert_false(ring_seen, "no ingot before the pour reaches the mould")
	assert_true(_scene._ring.visible, "the last ingot lies in its mould")
	assert_lt(_scene._ring_mat.emission_energy_multiplier, 0.05, "and has cooled")
	var sky_to: Color = (_scene._env.sky.sky_material as PhysicalSkyMaterial).rayleigh_color
	assert_gt(sky_from.r, sky_from.b, "a rust sky at the start")
	assert_gt(sky_to.b, sky_to.r + 0.3, "a blue sky at the end")
	assert_gt(float(_scene._kit.terrain_mat.get_shader_parameter("restore")), cover_from + 0.3, "the ground has greened")
	assert_false(_scene._smoke.visible, "the smoke is gone")
	assert_false(_scene._haze.visible, "the haze is gone")
	var restored: Dictionary = AnvilEnv.planet_entry().get("restored", {})
	var want: Color = AnvilEnv.col(restored.get("rayleigh"), Color.BLACK)
	assert_almost_eq(sky_to.b, want.b, 0.15, "the pale blue of data/planets.json anvil.restored")


func test_the_camera_never_jumps_inside_a_shot() -> void:
	var prev := Vector3.ZERO
	var prev_shot: int = -1
	var steps: int = int(AnvilFinish.DURATION * 10.0)
	for i: int in steps + 1:
		var at: float = i * 0.1
		_scene.seek(at)
		var p: Vector3 = _scene.camera.position
		var shot: int = AnvilFinish.shot_at(at)
		if shot == prev_shot:
			assert_lt(p.distance_to(prev), 0.25, "a slow, steady camera (%.1f s)" % at)
		assert_gt(p.y, 0.5, "never under the ground")
		prev = p
		prev_shot = shot
	_scene.seek(AnvilFinish.DURATION - 1.0)
	var hold: Vector3 = _scene.camera.position
	_scene.seek(AnvilFinish.DURATION)
	assert_eq(_scene.camera.position, hold, "the last second is held still")


func test_it_plays_to_the_end() -> void:
	var cues: Array[String] = []
	var lines: Array[String] = []
	var on_cue := func(id: String, _at: float) -> void: cues.append(id)
	var on_line := func(text: String) -> void: lines.append(text)
	_scene.cue.connect(on_cue)
	_scene.line.connect(on_line)
	watch_signals(_scene)
	Engine.time_scale = 12.0
	_scene.play()
	assert_true(_scene.playing)
	var guard: int = 0
	while not _scene.done and guard < 3000:
		await get_tree().process_frame
		guard += 1
	Engine.time_scale = _old_scale
	_scene.cue.disconnect(on_cue)
	_scene.line.disconnect(on_line)
	assert_true(_scene.done, "it reaches its end")
	assert_false(_scene.playing)
	assert_almost_eq(_scene.t, AnvilFinish.DURATION, 0.001)
	assert_signal_emit_count(_scene, "finished", 1)
	assert_eq(cues.size(), AnvilFinish.CUES.size(), "every sound cue was given once")
	assert_eq(lines.size(), 1, "the line was given once")
	assert_eq(_scene._label.modulate.a, 1.0, "the line is up on the last frame")


func test_skip_goes_to_the_last_frame_once() -> void:
	_scene.play()
	await get_tree().process_frame
	watch_signals(_scene)
	_scene.skip()
	assert_true(_scene.done)
	assert_eq(_scene.t, AnvilFinish.DURATION)
	assert_signal_emit_count(_scene, "finished", 1)
	_scene.skip()
	assert_signal_emit_count(_scene, "finished", 1, "a second skip does nothing")
	assert_false(_scene._tap_light.visible, "the skipped film ends on the same picture")


func test_it_works_without_its_own_sky_cast_or_caption_and_frees_cleanly() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var bare: AnvilFinish = AnvilFinish.build(holder, {"stage": false, "cast": false, "caption": false})
	await get_tree().process_frame
	assert_null(bare.sky_director, "no sky of its own")
	assert_null(bare.get_node_or_null("Site/AnvilSite_lava_forge/Lumi"))
	bare.play()
	await get_tree().process_frame
	bare.skip()
	assert_true(bare.done)
	holder.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(bare), "freed with its parent")


func test_it_plays_in_a_viewport_of_its_own() -> void:
	# How the shared finish-film frame will show it: its own little world, as story/space_stage.gd.
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(320, 180)
	add_child(vp)
	var stage := Node3D.new()
	vp.add_child(stage)
	var film: AnvilFinish = AnvilFinish.build(stage, {})
	await get_tree().process_frame
	film.play()
	await get_tree().process_frame
	assert_eq(vp.get_camera_3d(), film.camera, "its camera is that viewport's camera")
	assert_eq(film.camera.get_world_3d(), vp.find_world_3d(), "it lives in that viewport's world")
	assert_ne(film.camera.get_world_3d(), get_viewport().find_world_3d(), "so its sky is not the game's")
	assert_ne(get_viewport().get_camera_3d(), film.camera, "the game's own view is left alone")
	film.skip()
	assert_true(film.done)
	vp.free()
	assert_false(is_instance_valid(film))
