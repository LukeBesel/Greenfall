extends GutTest
## [anvil-finish] Anvil's finish moment (planet/planets/anvil/finish_scene.gd): the last furnace
## goes out and the sky clears. Rules its table keeps, and that the set builds, plays to its end,
## skips and frees without an error; and that the game's hook (AnvilFinish.hook, finish_show.gd)
## shows it over a world, gives the screen back and says `finished` once, never in the hook's own
## call, also when it is skipped, and through the real director (systems/homeward_director.gd).

var _stage: Node3D
var _scene: AnvilFinish
var _old_scale: float = 1.0
var _planet_was: String = ""
var _hour_was: Variant


## A world as the story films need it (story/cine.gd): a HUD to hide, music to turn down.
class StubWorld extends Node3D:
	var launching := false
	var patch: Node3D
	var orbit: SliceOrbit
	var interactables: Node
	var hud: CanvasLayer
	var music: StubMusic

	func _init() -> void:
		hud = CanvasLayer.new()
		add_child(hud)
		music = StubMusic.new()
		add_child(music)


## Stands in for audio/sound_log.gd: which sounds played and which were held back.
class Ear extends Node:
	var got: Array[String] = []

	func played(sound: String, _bus: String, _db: float, _len: float, _variant: String = "", _pitch: float = 1.0) -> void:
		got.append(sound)

	func dropped(sound: String) -> void:
		got.append("dropped " + sound)


class StubMusic extends Node:
	var cinematic: bool = false
	var calls: int = 0

	func set_cinematic(on: bool) -> void:
		cinematic = on
		calls += 1


func before_all() -> void:
	_old_scale = Engine.time_scale
	_planet_was = PlanetCfg.current
	_hour_was = GameState.flags.get("time_of_day")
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
	assert_lte(AnvilFinish.DURATION + 0.4 + 0.9 + 0.6 + 1.6, 50.0, "with its fades and its last hold it stays under fifty seconds")
	assert_eq(AnvilFinish.SHADOW_M.size(), AnvilFinish.SHOTS.size(), "each shot has its shadow reach")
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
	for nm: String in ["LavaChannel", "LavaPool", "TapHole", "TapCollar", "TapStream", "PourGlow", "RustHaze", "Stack0", "FarStacks", "Smoke", "Embers", "WorksGlow", "SmokeLid", "Vines", "Pot0", "Cranes0", "Sky_verdance", "Sky_ochre", "Sky_tidewell", "Sky_rime", "LastIngot/Ring", "LastIngot/SandBed", "LumiStand/Lumi", "Juno", "Growth_lichen", "Growth_redleaf", "Growth_green"]:
		assert_not_null(site.get_node_or_null(nm), "the set has %s" % nm)
	assert_gt(_scene._grass.size() + _scene._plants.size(), 3, "there is green to grow")
	for nm: String in ["Growth_lichen", "Growth_redleaf", "Growth_green"]:
		assert_gt((site.get_node(nm) as MultiMeshInstance3D).multimesh.instance_count, 100, "%s is planted" % nm)
	var stamp: Vector2 = _scene._ring_mat.get_shader_parameter("stamp_at")
	assert_between(stamp.length(), 0.25, 0.5, "the seed stamp sits on the ring's flat top")
	var to_cam: Vector3 = (AnvilFinish.STAMP_FACES - AnvilFinish.MOULD_AT).rotated(Vector3.UP, -AnvilFinish.MOULD_YAW)
	assert_gt(Vector2(to_cam.x, to_cam.z).normalized().dot(stamp.normalized()), 0.95, "on the side the close shot ends on")


func test_the_set_has_the_games_own_sky_and_leaves_the_games_clock_alone() -> void:
	assert_not_null(_scene.sky_director, "its own sky director")
	assert_true(_scene.sky_director.sphere, "the round planet's sky, as in play")
	assert_eq((_scene._env.sky.sky_material as ShaderMaterial).shader.resource_path, "res://planet/orbit/orbit_sky.gdshader")
	assert_false(_scene.sky_director.planet_sky.is_empty(), "with data/globe_skies/anvil.json")
	assert_false(_scene.sky_director.is_processing(), "the film sets it, it does not run the game's weather")
	_scene.seek(12.0)
	assert_eq(PlanetCfg.current, _planet_was, "the game's planet is not touched")
	assert_eq(GameState.flags.get("time_of_day"), _hour_was, "nor the game's hour")
	var up: Vector3 = _scene._site_root.global_basis.y
	var sun_up: float = _scene._sun.global_basis.z.dot(up)
	assert_between(sun_up, 0.08, 0.45, "a low afternoon sun")
	_scene.seek(AnvilFinish.DURATION)
	assert_lt(_scene.sky_director.sun.global_basis.z.dot(up), 0.02, "which has set by the end: the first evening")
	assert_eq(GameState.flags.get("time_of_day"), _hour_was, "and the game's hour is still its own")


func test_the_fire_goes_out_and_the_sky_clears() -> void:
	_scene.seek(8.5)
	var tap_hot: float = float(_scene._tap.get_shader_parameter("heat"))
	var ring_seen: bool = _scene._ring.visible
	var clear_from: float = float(_scene._sky_mat.get_shader_parameter("clarity"))
	var haze_from: float = float(_scene._sky_mat.get_shader_parameter("haze"))
	var cover_from: float = float(_scene._kit.terrain_mat.get_shader_parameter("restore"))
	assert_true(_scene._stream.visible, "the stream falls from the tap")
	assert_true(_scene._head_halo.visible and _scene._head_light.visible, "the pour's head glows")
	_scene.seek(AnvilFinish.DURATION)
	assert_gt(tap_hot, 0.8, "the tap burns at the start")
	assert_lt(float(_scene._tap.get_shader_parameter("heat")), 0.2, "and is out at the end")
	assert_false(_scene._tap_light.visible, "the furnace's glow is gone")
	assert_false(_scene._stream.visible, "the stream has stopped")
	for h: MeshInstance3D in [_scene._tap_halo, _scene._head_halo, _scene._pool_halo]:
		assert_false(h.visible, "no glow is left in the air (%s)" % h.name)
	assert_lt(float(_scene._pool.get_shader_parameter("pool_heat")), 0.15, "the pool has cooled")
	assert_gt(float(_scene._pour.get_shader_parameter("tail")), _scene._pour_len, "the whole channel has cooled")
	assert_false(ring_seen, "no ingot before the pour reaches the mould")
	assert_true(_scene._ring.visible, "the last ingot lies in its mould")
	assert_lt(float(_scene._ring_mat.get_shader_parameter("heat")), 0.05, "and has cooled")
	assert_eq([clear_from, haze_from], [0.0, 1.0], "the smog lid at the start")
	assert_eq(float(_scene._sky_mat.get_shader_parameter("clarity")), 1.0, "the planet's clean sky at the end")
	assert_eq(float(_scene._sky_mat.get_shader_parameter("haze")), 0.0)
	var zenith: Vector3 = _scene._sky_mat.get_shader_parameter("zenith_clear")
	assert_gt(zenith.z, zenith.x + 0.3, "which is blue (data/globe_skies/anvil.json zenith_clear_clean)")
	assert_between(float(_scene._sky_mat.get_shader_parameter("clouds")), 0.1, 0.5, "with some cloud in it")
	assert_gt(float(_scene._kit.terrain_mat.get_shader_parameter("restore")), cover_from + 0.3, "the ground has greened")
	assert_false((_scene.site().get_node("Smoke") as Node3D).visible, "the smoke is gone")
	assert_false(_scene.air.lid.visible, "and the lid with it")
	assert_false(_scene.air.embers.visible)
	assert_false(_scene.air.red.visible)
	assert_false(_scene._haze.visible, "the haze is gone")
	for gm: ShaderMaterial in _scene._grass:
		assert_gt(float(gm.get_shader_parameter("reach")), 100.0, "the green has reached the whole set")


func test_before_and_after_are_one_camera() -> void:
	var a: Array = AnvilFinish.SHOTS[0]
	var b: Array = AnvilFinish.SHOTS[-1]
	for i: int in [3, 5, 7]:
		assert_eq(a[i], b[i], "the first shot comes to rest where the last one does")


func test_the_stacks_go_out_one_after_another_and_none_smokes_under_the_open_sky() -> void:
	var prev: float = float((_scene.cfg["stacks"] as Dictionary)["chimney_out"])
	assert_gte(prev, AnvilFinish.shot_start(AnvilFinish.shot_named("stacks")), "the furnace's own chimney first, while we look")
	assert_gt(_scene.air.stacks.size(), 10, "many of them")
	for s: Array in _scene.air.stacks:
		assert_gt(float(s[3]), prev, "each a little later than the one before it")
		prev = float(s[3])
	assert_lt(prev, AnvilFinish.shot_start(AnvilFinish.shot_named("sky")), "all quiet before the lid tears")
	assert_eq(_scene.air.opened(prev), 0.0, "which has not begun yet")
	assert_eq(_scene.air.opened(AnvilFinish.shot_start(AnvilFinish.SHOTS.size() - 1)), 1.0, "and is gone before the last shot")


func test_the_other_worlds_stand_in_the_sky_as_this_save_has_them() -> void:
	var beats: Dictionary = (Homeward.state()["pct"] as Dictionary).duplicate()
	(Homeward.state()["pct"] as Dictionary)["rime"] = 0.4
	assert_almost_eq(_scene.sky.restored("rime"), 0.4, 0.001, "what the save says")
	(Homeward.state()["pct"] as Dictionary).clear()
	(Homeward.state()["pct"] as Dictionary).merge(beats)
	assert_eq(_scene.sky.worlds.size(), 4)
	_scene.seek(AnvilFinish.shot_start(AnvilFinish.shot_named("sky")) + 3.0)
	for i: int in 6:
		await get_tree().process_frame
	for w: Dictionary in _scene.sky.worlds:
		assert_false((w["node"] as Node3D).visible, "%s waits for the evening" % str(w["id"]))
		assert_eq((w["view"] as SubViewport).get_child_count(), 0, "its picture is taken, its little world put away")
	_scene.seek(AnvilFinish.DURATION)
	for w: Dictionary in _scene.sky.worlds:
		assert_true((w["node"] as Node3D).visible, "%s is up at the end" % str(w["id"]))
		assert_false(_scene.camera.is_position_behind((w["node"] as Node3D).global_position), "in front of the camera")


func test_the_robots_pots_are_numbered_but_the_last() -> void:
	var g: Dictionary = _scene.cfg["garden"]
	var said: Array[String] = []
	for k: int in int(g["pots"]) + 1:
		var tags: Array[Node] = _scene.site().get_node("Pot%d" % k).find_children("Number", "Label3D", true, false)
		said.append((tags[0] as Label3D).text if not tags.is_empty() else "")
	assert_true(said.has("214"), "214 is one of them (data/homeward.json anvil_half): %s" % str(said))
	assert_eq(said[-1], "", "he stopped counting")
	assert_false(said.slice(0, -1).has(""), "every other pot has its number")


func test_it_can_be_built_a_piece_a_frame() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var film: AnvilFinish = AnvilFinish.build(holder, {"in_pieces": true})
	assert_false(film.stands, "nothing yet")
	film.seek(20.0)  # asking for a picture before it stands is harmless
	film.raise()
	var frames: int = 0
	while not film.stands and frames < 200:
		await get_tree().process_frame
		frames += 1
	assert_true(film.stands)
	assert_gt(frames, 12, "over many frames")
	film.seek(44.0)
	holder.free()
	# And one that is freed in the middle just stops.
	var gone := Node3D.new()
	add_child(gone)
	var interrupted := AnvilFinish.build(gone, {"in_pieces": true})
	interrupted.raise()
	await get_tree().process_frame
	assert_false(interrupted.stands, "the set is still going up")
	gone.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(interrupted), "the unfinished set went away with its owner")


func test_reduced_motion_holds_the_camera_still() -> void:
	var was: bool = Settings.reduced_motion
	Settings.reduced_motion = true
	_scene.seek(6.0)
	var a: Vector3 = _scene.camera.position
	_scene.seek(11.0)
	assert_eq(_scene.camera.position, a)
	Settings.reduced_motion = was


func test_the_camera_never_jumps_inside_a_shot() -> void:
	var prev := Vector3.ZERO
	var prev_shot: int = -1
	var steps: int = int(AnvilFinish.DURATION * 10.0)
	for i: int in steps + 1:
		var at: float = i * 0.1
		_scene.seek(at)
		var p: Vector3 = _scene._site_root.transform.affine_inverse() * _scene.camera.position  # site metres
		var shot: int = AnvilFinish.shot_at(at)
		if shot == prev_shot:
			assert_lt(p.distance_to(prev), 0.12, "a slow, steady camera (%.1f s)" % at)
		assert_gt(p.y, 0.5, "never under the ground")
		prev = p
		prev_shot = shot
	_scene.seek(AnvilFinish.DURATION - 1.0)
	var hold: Vector3 = _scene.camera.position
	_scene.seek(AnvilFinish.DURATION)
	assert_eq(_scene.camera.position, hold, "the last second is held still")
	# Every move starts and ends gently: the first and last tenth of a shot move less than its middle.
	for i: int in range(1, AnvilFinish.SHOTS.size() - 1):
		var a: float = float(AnvilFinish.SHOTS[i][1])
		var b: float = float(AnvilFinish.SHOTS[i + 1][1])
		var step := func(at: float) -> float:
			_scene.seek(at)
			var p0: Vector3 = _scene.camera.position
			_scene.seek(at + 0.1)
			return p0.distance_to(_scene.camera.position)
		assert_lt(float(step.call(a)), float(step.call((a + b) * 0.5)), "shot %s eases in" % str(AnvilFinish.SHOTS[i][0]))
		assert_lt(float(step.call(b - 0.11)), float(step.call((a + b) * 0.5)), "and eases out")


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
	assert_null(bare.get_node_or_null("Site/AnvilSite_lava_forge/LumiStand"))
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


func test_it_builds_lighter_on_low() -> void:
	var was: int = Settings.quality
	Settings.quality = 0
	var holder := Node3D.new()
	add_child(holder)
	var low: AnvilFinish = AnvilFinish.build(holder, {})
	Settings.quality = was
	await get_tree().process_frame
	var site_full: Node3D = _scene.get_node("Site/AnvilSite_lava_forge")
	var site_low: Node3D = low.get_node("Site/AnvilSite_lava_forge")
	for nm: String in ["Growth_lichen", "Growth_redleaf", "Growth_green"]:
		assert_lt((site_low.get_node(nm) as MultiMeshInstance3D).multimesh.instance_count, (site_full.get_node(nm) as MultiMeshInstance3D).multimesh.instance_count, "fewer of %s on Low" % nm)
	assert_lt((site_low.get_node("Smoke") as MultiMeshInstance3D).multimesh.instance_count, (site_full.get_node("Smoke") as MultiMeshInstance3D).multimesh.instance_count, "less smoke on Low")
	for at: float in [0.0, 8.0, 14.0, 19.0, 26.0, 31.0, 36.0, 45.0]:
		low.seek(at)
	assert_eq(low.t, AnvilFinish.DURATION, "and the whole film can be shown")
	holder.free()


# --- The game's hook ---------------------------------------------------------------------------

## How often `finished` came (the show frees itself after it, so the count is kept here).
func _count_finished(show: Node) -> Array[int]:
	var n: Array[int] = [0]
	show.connect("finished", func() -> void: n[0] += 1)
	return n


func _film_of(show: Node) -> AnvilFinish:
	return show.get("film") as AnvilFinish


## Frames until the film is on screen (the set is built under the black).
func _until_playing(show: Node) -> void:
	var guard: int = 0
	while is_instance_valid(show) and (_film_of(show) == null or not _film_of(show).playing) and guard < 2000:
		await get_tree().process_frame
		guard += 1


func _until_over(show: Node) -> void:
	var guard: int = 0
	while is_instance_valid(show) and not bool(show.get("over")) and guard < 6000:
		await get_tree().process_frame
		guard += 1


## A stand-in for Lumi in the stub world.
func _lumi(world: StubWorld) -> Node3D:
	if world.patch == null:
		world.patch = Node3D.new()
		world.add_child(world.patch)
	return world.patch


func test_without_lumi_there_is_no_moment() -> void:
	var world: StubWorld = add_child_autofree(StubWorld.new())
	assert_null(AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": null}), "the director goes on to the letter")
	assert_false(world.has_node("AnvilFinishShow"), "and nothing is left behind")


func _press(show: Node, action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	(show.get("_cine") as Cine)._unhandled_input(ev)


func test_the_hook_plays_it_over_the_world_and_gives_the_screen_back() -> void:
	var world: StubWorld = add_child_autofree(StubWorld.new())
	var show: Node = AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": _lumi(world), "site": 3})
	assert_not_null(show, "the hook returns its node")
	assert_true(show.has_signal("finished"), "with a signal finished")
	assert_eq(show.get_parent(), world, "it lives in the world, so it goes with it")
	var said: Array[int] = _count_finished(show)
	assert_eq(said[0], 0, "nothing is said inside the hook's own call")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(said[0], 0)
	assert_true(bool(show.get("playing")))
	assert_true(StoryScene.busy(world), "no other story picture starts over it")
	assert_false(get_tree().paused, "the tree keeps running")
	Engine.time_scale = 12.0
	await _until_playing(show)
	var film: AnvilFinish = _film_of(show)
	assert_not_null(film, "the film is up")
	if film == null:
		Engine.time_scale = _old_scale
		return
	assert_false(world.hud.visible, "the HUD is hidden")
	assert_true(world.music.cinematic, "the music is down")
	assert_true(get_viewport().disable_3d, "the world behind is not drawn")
	assert_true(Subtitles.film_holds_toasts, "toasts wait")
	var vp: SubViewport = film.get_viewport() as SubViewport
	assert_not_null(vp, "in a viewport of its own")
	assert_ne(vp.find_world_3d(), get_viewport().find_world_3d(), "with a world of its own")
	assert_true(vp.gui_disable_input, "that takes no input")
	assert_null(film._label, "the line goes to the game's subtitles, not a label of its own")
	await _until_over(show)
	Engine.time_scale = _old_scale
	assert_eq(said[0], 1, "finished once, at the end")
	assert_false(get_viewport().disable_3d, "the world is drawn again")
	assert_true(world.hud.visible, "the HUD is back")
	assert_false(world.music.cinematic, "the music is back")
	assert_false(Subtitles.film_holds_toasts, "toasts come again")
	assert_false(get_tree().paused)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(show), "and it is gone")
	assert_null(world.get_node_or_null("AnvilFinishShow"))


func test_esc_while_it_is_still_being_built_gives_everything_back() -> void:
	var world: StubWorld = add_child_autofree(StubWorld.new())
	var show: Node = AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": _lumi(world)})
	var said: Array[int] = _count_finished(show)
	var guard: int = 0
	while _film_of(show) == null and guard < 2000:
		await get_tree().process_frame
		guard += 1
	assert_false(_film_of(show).stands, "still being built")
	_press(show, &"ui_cancel")
	Engine.time_scale = 12.0
	await _until_over(show)
	Engine.time_scale = _old_scale
	assert_eq(said[0], 1)
	assert_false(get_viewport().disable_3d)
	assert_true(world.hud.visible)


func test_leaving_while_it_is_being_built_is_clean() -> void:
	var world := StubWorld.new()
	add_child(world)
	var show: Node = AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": _lumi(world)})
	var guard: int = 0
	while _film_of(show) == null and guard < 2000:
		await get_tree().process_frame
		guard += 1
	await get_tree().process_frame
	world.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(get_viewport().disable_3d, "the next scene is drawn")
	assert_false(Subtitles.film_holds_toasts)


func test_esc_skips_the_hooks_film() -> void:
	var world: StubWorld = add_child_autofree(StubWorld.new())
	var show: Node = AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": _lumi(world)})
	var said: Array[int] = _count_finished(show)
	await _until_playing(show)
	for i: int in 5:
		await get_tree().process_frame
	assert_lt(_film_of(show).t, 5.0, "still near its start")
	_press(show, &"ui_cancel")
	Engine.time_scale = 12.0
	await _until_over(show)
	Engine.time_scale = _old_scale
	assert_eq(said[0], 1, "a skipped film still says finished, once")
	assert_false(get_viewport().disable_3d)
	assert_true(world.hud.visible)


## The sounds are recorded on another branch: with the files here they are heard as film sounds,
## without them the film is silent and nothing complains. Both are checked: names the game lacks
## stand in with one of its own sounds.
func test_each_cue_plays_its_sound_and_a_skip_ends_them() -> void:
	var ids: Array = AnvilFinish.CUES.map(func(c: Array) -> String: return str(c[1]))
	var table: Dictionary = (load("res://planet/planets/anvil/finish_show.gd") as GDScript).get_script_constant_map()["SOUNDS"]
	for id: String in table:
		assert_true(ids.has(id), "%s is one of the film's cues" % id)
	for id: String in ["tap_close", "wide", "line"]:
		assert_false(table.has(id), "%s has no sound of its own" % id)
	var real: bool = Audio.has_sound("anvil_furnace")
	var lent: Array[String] = []
	var log_was: Node = Audio.sound_log
	var ear: Ear = autofree(Ear.new())
	Audio.sound_log = ear
	var world: StubWorld = add_child_autofree(StubWorld.new())
	var show: Node = AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": _lumi(world)})
	await _until_playing(show)
	for i: int in 3:
		await get_tree().process_frame
	if not real:
		assert_eq(Audio._film_players.size(), 0, "no files, no sound, no error")
		for id: String in table:
			if not Audio.has_sound(str(table[id])):
				Audio._sounds[str(table[id])] = Audio._sounds["fanfare"]
				lent.append(str(table[id]))
		show.call("_on_cue", "furnace_bed", 0.0)
	assert_eq(Audio._film_players.size(), 1, "the furnace is heard as a film's sound")
	show.call("_on_cue", "tap_close", 10.6)
	assert_eq(Audio._film_players.size(), 1, "the tap closing plays nothing")
	_press(show, &"ui_accept")
	assert_true(Audio.is_world_paused(), "a pause holds the sounds")
	_press(show, &"ui_accept")
	assert_false(Audio.is_world_paused())
	_press(show, &"ui_cancel")
	assert_false(Audio._film_players.values().has(null), "a skip fades every one of them out")
	var n: int = Audio._film_players.size()
	show.call("_on_cue", "ingot", 28.5)
	assert_eq(Audio._film_players.size(), n, "and no new one starts under the fade")
	Engine.time_scale = 12.0
	await _until_over(show)
	Engine.time_scale = _old_scale
	await get_tree().create_timer(0.4, true, false, true).timeout
	assert_eq(Audio._film_players.size(), 0, "all quiet after a skip")
	# And the whole film gives each of them once.
	ear.got.clear()
	var again: Node = AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": _lumi(world)})
	await _until_playing(again)
	Engine.time_scale = 6.0
	await _until_over(again)
	Engine.time_scale = _old_scale
	Audio.stop_film_cues()
	Audio.sound_log = log_was
	gut.p("sounds from %s: %s" % ["the files" if real else "a stand-in", str(ear.got)])
	for id: String in table:
		assert_eq(ear.got.count("film:" + str(table[id])), 1, "%s plays %s once" % [id, table[id]])
	for nm: String in lent:
		Audio._sounds.erase(nm)


func test_the_arrival_card_and_base_titles_stay_under_the_film() -> void:
	var world: StubWorld = add_child_autofree(StubWorld.new())
	var card: WorldBanner = WorldBanner.show_world(world, {"index": 4, "name": "Anvil", "type": "rust", "modifiers": []})
	var show: Node = AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": _lumi(world)})
	await _until_playing(show)
	var stage: CanvasLayer = show.get("_layer")
	assert_gt(stage.layer, card.layer if card else 14, "the film covers the planet's arrival card")
	assert_lt(stage.layer, 18, "and stays under the game's menus")
	_press(show, &"ui_cancel")
	Engine.time_scale = 12.0
	await _until_over(show)
	Engine.time_scale = _old_scale


func test_leaving_the_world_in_the_middle_gives_the_screen_back_and_says_nothing() -> void:
	var world := StubWorld.new()
	add_child(world)
	var show: Node = AnvilFinish.hook(world, {"planet": "anvil", "index": 4, "lumi": _lumi(world)})
	var said: Array[int] = _count_finished(show)
	await _until_playing(show)
	assert_true(get_viewport().disable_3d)
	world.free()  # a quit to the title
	assert_eq(said[0], 0, "nothing is given for half a film")
	assert_false(get_viewport().disable_3d, "the next scene is drawn")
	assert_false(Subtitles.film_holds_toasts)
	assert_eq(Engine.time_scale, _old_scale, "and time runs")
	assert_false(is_instance_valid(show))


## Through the real director and Anvil's real hooks file: the film first, then the toast, relic and
## letter (the beat "anvil_restored"); until then the moment stays owed ("anvil_restored_due").
func test_the_director_plays_it_at_100_and_only_then_gives_the_letter() -> void:
	var profile: Dictionary = CradleMode.profile.duplicate(true)
	var persist: bool = CradleMode.persist
	var flags: Dictionary = GameState.flags.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags.clear()
	Homeward.make_planet_world(4)
	CradleMode.profile["current"] = 1
	PlanetHooks.scripts = {}
	var world: StubWorld = add_child_autofree(StubWorld.new())
	var d := HomewardDirector.new()
	_lumi(world)
	d.world = world
	d.set_process(false)
	world.add_child(d)
	d._queue.clear()
	d.record_survey(1.0)
	while not d._busy and not d._queue.is_empty():
		d._pump()
	var show: Node = world.get_node_or_null("AnvilFinishShow")
	assert_not_null(show, "Anvil's own moment started (planet/planets/anvil/hooks.gd)")
	if show != null:
		assert_true(d._busy, "the director waits for it")
		assert_false(Homeward.beat_done("anvil_restored"), "the letter waits for the moment")
		assert_true(Homeward.beat_done("anvil_restored_due"), "a quit now plays it again")
		await _until_playing(show)
		_press(show, &"ui_cancel")
		Engine.time_scale = 12.0
		await _until_over(show)
		Engine.time_scale = _old_scale
		assert_true(Homeward.beat_done("anvil_restored"), "then the toast, relic and letter")
		assert_false(Homeward.beat_done("anvil_restored_due"), "and nothing is owed")
		assert_false(d._busy)
		assert_eq((Homeward.state()["beats"] as Array).count("anvil_restored"), 1)
	PlanetHooks.scripts = {}
	CradleMode.profile = profile
	CradleMode.persist = persist
	GameState.flags.clear()
	GameState.flags.merge(flags)
