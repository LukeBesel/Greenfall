extends GutTest
## [verdance-finish] Verdance's film at 100% (story/finish/verdance_finish.gd): its table, the set
## before and after, played to the end, skipped, paused, left in the middle, and through the real
## director (systems/homeward_director.gd): the film once, then the title with the leaf, and no
## second film when that title is put off.

var _old_scale: float = 1.0
var _set: VerdanceFinishSet
var _flags: Dictionary
var _profile: Dictionary
var _persist: bool


class StubMusic extends Node:
	var cinematic: bool = false

	func set_cinematic(on: bool) -> void:
		cinematic = on


## A world as the story films need it (story/cine.gd).
class StubWorld extends Node3D:
	var launching := false
	var patch: Node3D
	var orbit: SliceOrbit
	var interactables: Node
	var hud := CanvasLayer.new()
	var music := StubMusic.new()

	func _init() -> void:
		add_child(hud)
		add_child(music)
		patch = Node3D.new()
		add_child(patch)


## The globe with nothing on it: the films only turn its input off and on.
class StubOrbit extends SliceOrbit:
	func set_input(_on: bool) -> void:
		pass


func before_all() -> void:
	_old_scale = Engine.time_scale
	_flags = GameState.flags.duplicate(true)
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	CradleMode.persist = false
	_set = VerdanceFinishSet.new()
	add_child(_set)
	await _set.build(get_tree().process_frame)


func after_each() -> void:
	Engine.time_scale = _old_scale


func after_all() -> void:
	_set.free()
	PlanetHooks.scripts = {}
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	GameState.flags.clear()
	GameState.flags.merge(_flags)


func _show(world: Node) -> VerdanceFinish:
	return VerdanceFinish.hook(world, {"planet": "verdance", "index": 0, "lumi": world.get("patch")}) as VerdanceFinish


func _until(what: Callable) -> void:
	var guard: int = 0
	while not what.call() and guard < 8000:
		await get_tree().process_frame
		guard += 1


func _until_on(show: VerdanceFinish) -> void:
	await _until(func() -> bool: return is_instance_valid(show) and show.film != null and show.film.ready_to_show and show.t > 0.0)


func _press(show: VerdanceFinish, action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	show._cine._unhandled_input(ev)


func _count(show: VerdanceFinish) -> Array[int]:
	var n: Array[int] = [0]
	show.finished.connect(func() -> void: n[0] += 1)
	return n


func test_the_table() -> void:
	var cfg: Dictionary = VerdanceFinishSet.load_cfg()
	var shots: Array = cfg["shots"]
	assert_eq(float(shots[0]["at"]), 0.0)
	for i: int in range(1, shots.size()):
		assert_gt(float(shots[i]["at"]), float(shots[i - 1]["at"]) + 3.0, "no hasty shot")
	assert_lte(float(cfg["end"]), 45.0, "with the fades and the build it stays under 50 s")
	assert_lt(float(cfg["end"]), VerdanceFinish.LONGEST_S)
	assert_lt(VerdanceFinish.LONGEST_S, HomewardDirector.FINISH_MAX_S - 3.0, "it is gone before the director stops waiting")
	var found: Dictionary = shots[1]
	var now: Dictionary = shots[2]
	assert_eq(float(now["at"]), float(cfg["turn"]), "the river turns on the cut")
	for key: String in ["from", "to", "look_from", "look_to", "fov"]:
		assert_eq(found[key], now[key], "the same camera before and after: %s" % key)
	assert_lte(VerdanceFinish.LINES.size(), 2)
	for line: String in VerdanceFinish.LINES:
		assert_lte(line.length(), 60)
		assert_false(line.contains("!"))
	for c: Array in cfg["cues"]:
		assert_true(str(c[1]).begins_with("sting:") or Audio.has_sound(str(c[1])), "the game has %s" % str(c[1]))


func test_the_dead_river_and_the_lit_one() -> void:
	_set.apply(7.0)
	assert_true(_set._before.all(func(n: Node3D) -> bool: return n.visible), "trash and the broken bridge")
	assert_false(_set._after.any(func(n: Node3D) -> bool: return n.visible))
	assert_eq(_lit(), 0, "not one window")
	assert_eq(float(_set._water.get_shader_parameter("clean")), 0.0)
	assert_false(_set.lumi_stand.visible)
	assert_gt(_set._pod_light.light_energy, 0.5, "only the light under the pod")
	var last: int = 0
	for t: float in [14.0, 17.0, 20.0, 24.0, 30.0, 36.0, 42.0]:
		_set.apply(t)
		assert_gte(_lit(), last, "the lights only spread (%.0f s)" % t)
		last = _lit()
	assert_eq(last, 256, "the whole town at the end")
	assert_false(_set._before.any(func(n: Node3D) -> bool: return n.visible), "nothing of the old river is left")
	assert_true(_set.lumi_stand.visible)
	assert_gt(_set._bridge_lamp.emission_energy_multiplier, 2.0, "the bridge's lamps are on")
	for nm: String in ["Town_west", "Town_east", "Water", "Banks", "Lanterns"]:
		assert_not_null(_set._site.get_node_or_null(nm), "%s is there" % nm)


func _lit() -> int:
	var n: int = 0
	for y: int in 16:
		for x: int in 16:
			n += int(_set._life.get_pixel(x, y).r > 0.05)
	return n


func test_the_wave_starts_where_lumi_stands() -> void:
	_set.apply(17.0)
	assert_gt(_set._life.get_pixel(7, 12).r, 0.3, "by Lumi")
	assert_eq(_set._life.get_pixel(7, 3).r, 0.0, "not yet far down the river")


func test_the_camera_moves_calmly_and_stays_out_of_the_ground() -> void:
	var inv: Transform3D = _set._site.transform.affine_inverse()
	var prev := Vector3.ZERO
	var shot: int = -1
	for i: int in 420:
		var t: float = i * 0.1
		_set.apply(t)
		var p: Vector3 = inv * _set.camera.position
		assert_gt(p.y, VerdanceFinishSet.bank_h(p.x) + 0.4, "over the ground at %.1f s" % t)
		if _set.shot_at(t) == shot:
			assert_lt(p.distance_to(prev), 0.75, "no jump at %.1f s" % t)
		shot = _set.shot_at(t)
		prev = p


func test_the_mirror_stands_under_the_camera() -> void:
	_set.apply(20.0)
	var inv: Transform3D = _set._site.global_transform.affine_inverse()
	var a: Vector3 = inv * _set.camera.global_position
	var b: Vector3 = inv * _set._mirror_cam.global_position
	assert_almost_eq(b.y, -a.y, 0.01)
	assert_almost_eq(Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)), 0.0, 0.01)
	assert_almost_eq(_set._mirror_cam.global_basis.determinant(), 1.0, 0.001, "a real camera, not an inside-out one")
	assert_eq(_set._mirror_cam.cull_mask & VerdanceFinishSet.WATER_LAYER, 0, "the water is not in its own reflection")


func test_low_quality_and_reduced_motion() -> void:
	var was: Array = [Settings.quality, Settings.reduced_motion]
	Settings.quality = 0
	Settings.reduced_motion = true
	var low := VerdanceFinishSet.new()
	add_child(low)
	await low.build(get_tree().process_frame)
	low.apply(31.0)
	var at: Vector3 = low.camera.position
	low.apply(41.0)
	assert_eq(low.camera.position, at, "with reduced motion every shot stands still")
	var tris := func(s: VerdanceFinishSet) -> int: return (s._site.get_node("Town_west") as MeshInstance3D).mesh.surface_get_array_len(0)
	assert_lt(tris.call(low), tris.call(_set), "less town on Low")
	low.free()
	Settings.quality = was[0]
	Settings.reduced_motion = was[1]


func test_the_games_clock_and_planet_are_left_alone() -> void:
	var planet: String = PlanetCfg.current
	GameState.flags["time_of_day"] = 0.31
	_set.apply(3.0)
	_set.apply(40.0)
	assert_eq(float(GameState.flags["time_of_day"]), 0.31)
	assert_eq(PlanetCfg.current, planet)


func test_without_lumi_there_is_no_film() -> void:
	var world: StubWorld = add_child_autofree(StubWorld.new())
	assert_null(VerdanceFinish.hook(world, {"lumi": null}))


func test_it_plays_through_and_gives_everything_back() -> void:
	var world: StubWorld = add_child_autofree(StubWorld.new())
	var flags: Dictionary = GameState.flags.duplicate(true)
	var show := _show(world)
	var said := _count(show)
	await get_tree().process_frame
	assert_eq(said[0], 0, "nothing is said before the director listens")
	Engine.time_scale = 12.0
	await _until_on(show)
	assert_false(world.hud.visible)
	assert_true(world.music.cinematic)
	assert_true(get_viewport().disable_3d)
	assert_ne(show._vp.find_world_3d(), get_viewport().find_world_3d(), "a world of its own")
	assert_eq(show.film._mirror.find_world_3d(), show._vp.find_world_3d(), "and its mirror shows that one")
	await _until(func() -> bool: return said[0] > 0)
	assert_eq(said[0], 1)
	assert_false(get_viewport().disable_3d)
	assert_true(world.hud.visible)
	assert_false(world.music.cinematic)
	assert_false(Subtitles.film_holds_toasts)
	assert_eq(GameState.flags, flags, "nothing is written")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(world.get_node_or_null("VerdanceFinishShow"))


func test_pause_holds_it_and_esc_ends_it() -> void:
	var world: StubWorld = add_child_autofree(StubWorld.new())
	var show := _show(world)
	var said := _count(show)
	await _until_on(show)
	_press(show, &"ui_accept")
	await get_tree().process_frame
	var at: float = show.t
	for i: int in 5:
		await get_tree().process_frame
	assert_eq(show.t, at, "paused")
	_press(show, &"ui_accept")
	_press(show, &"ui_cancel")
	await _until(func() -> bool: return said[0] > 0)
	assert_eq(said[0], 1)
	assert_true(world.hud.visible)
	assert_false(get_viewport().disable_3d)


func test_leaving_in_the_middle_gives_the_screen_back() -> void:
	for early: bool in [true, false]:  # while the town is still being built, and later
		var world := StubWorld.new()
		add_child(world)
		var show := _show(world)
		var said := _count(show)
		if early:
			await _until(func() -> bool: return show.film != null and show.film._task >= 0)
		else:
			await _until_on(show)
		world.free()
		await get_tree().process_frame
		assert_eq(said[0], 0, "half a film counts for nothing")
		assert_false(get_viewport().disable_3d)
		assert_false(Subtitles.film_holds_toasts)
		assert_eq(Engine.time_scale, _old_scale)


# --- Through the director ----------------------------------------------------------------------

func _full_verdance() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags.clear()
	PlanetHooks.scripts = {}
	Homeward.store_current(0.15)
	for k: int in range(1, 5):
		Homeward.state()["pct"][str(Homeward.planet_def(k)["id"])] = 0.25
		Homeward.grant_techs(k)
	Homeward.store_current(1.0)


func _director(world: StubWorld) -> HomewardDirector:
	world.orbit = StubOrbit.new()
	world.add_child(world.orbit)
	world.orbit.set_process(false)
	world.orbit.sites = OrbitSites.new()
	world.orbit.add_child(world.orbit.sites)
	world.orbit.sites.set_process(false)
	var town := HubPurpose.new()
	town.planet = "verdance"
	world.add_child(town)
	town.set_process(false)
	world.orbit.sites.purpose = town
	town._build_ui()
	var d := HomewardDirector.new()
	d.world = world
	d.set_process(false)
	world.add_child(d)
	d._queue.clear()
	d._restore_records()
	return d


func test_the_director_plays_it_once_then_the_title() -> void:
	_full_verdance()
	assert_true(Homeward.restored(0) and Homeward.beat_done(Homeward.GREEN_LOG))
	var world := StubWorld.new()
	add_child(world)
	var d := _director(world)
	assert_eq(d._queue, ["restored:0"] as Array[String])
	d._pump()
	var show := world.get_node_or_null("VerdanceFinishShow") as VerdanceFinish
	assert_not_null(show, "the film first")
	if show == null:
		world.free()
		return
	assert_true(d._busy)
	assert_null(world.orbit.sites.purpose.title_node(), "no title over the film")
	await _until_on(show)
	# Quit in the middle: the next load owes it again.
	world.free()
	assert_false(Homeward.beat_done("verdance_finish_seen"))
	world = StubWorld.new()
	add_child(world)
	d = _director(world)
	assert_eq(d._queue, ["restored:0"] as Array[String], "still owed after a quit")
	d._pump()
	show = world.get_node_or_null("VerdanceFinishShow") as VerdanceFinish
	assert_not_null(show, "and it plays again")
	await _until_on(show)
	_press(show, &"ui_cancel")
	await _until(func() -> bool: return Homeward.beat_done("verdance_finish_seen"))
	var town: HubPurpose = world.orbit.sites.purpose
	assert_not_null(town.title_node(), "then the title with the leaf")
	assert_false(Homeward.beat_done(Homeward.GREEN_SHOWN))
	# Put the title off before the leaf is open: it comes again, the film does not.
	town.dismiss_title()
	await _until(func() -> bool: return town.title_node() == null)
	assert_eq(d._queue.front(), "restored:0")
	assert_eq(d._queue.count("restored:0"), 1)
	assert_false(d._busy)
	await get_tree().process_frame
	d._pump()
	assert_null(world.get_node_or_null("VerdanceFinishShow"), "no second film")
	assert_not_null(town.title_node(), "the title again")
	await _until(func() -> bool: return Homeward.beat_done(Homeward.GREEN_SHOWN))
	assert_true(Homeward.beat_done(Homeward.GREEN_SHOWN), "seen")
	assert_true(Codex.is_unlocked("homeward:verdance_lights"), "and the letter is there")
	world.free()
