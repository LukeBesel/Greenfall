extends GutTest
## [moments] Between planets: the next world's star (story/finish/moment_sky.gd), the look back and
## the return on a flight (story/finish/moment_flight.gd), and Lumi's look round at touchdown
## (story/finish/moment_glad.gd). One real world, Ochre, built once.

var _world: Node3D
var _args: Dictionary
var _was_enabled: bool
var _profile: Dictionary
var _persist: bool


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_was_enabled = SaveManager.enabled
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	SaveManager.enabled = false
	CradleMode.persist = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _wait(func() -> bool: return _world.get("building") != true and MomentSky.can_show(_world) and HomewardDirector.of(_world) != null, 240.0)
	HomewardDirector.of(_world).set_process(false)
	await _wait(func() -> bool: return not StoryScene.busy(_world), 10.0)


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	StorySfx.finish_pending()
	get_tree().paused = false
	Engine.time_scale = 1.0
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	GameState.new_game()


func before_each() -> void:
	(Homeward.state()["beats"] as Array).erase("ochre_exit")
	var d := HomewardDirector.of(_world)
	d._queue.clear()
	d._busy = false
	d._sky_wait = 0.0
	var wr: Wren = _world.get("wren") as Wren
	if wr:
		wr._queue.clear()
	if is_instance_valid(Subtitles.current):
		Subtitles.current.clear()


func after_each() -> void:
	Engine.time_scale = 1.0
	MomentFlight.trip = {}


func _wait(until: Callable, s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(until.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _sky() -> SkyDirector:
	return _world.get("sky_director") as SkyDirector


## The way onward opens; the director starts the picture as soon as nothing else is up.
func _open() -> MomentSky:
	var d := HomewardDirector.of(_world)
	d._queue.append("exit")
	await _wait(func() -> bool:
		d._pump()
		return MomentSky.playing != null or Homeward.beat_done("ochre_exit"), 30.0)
	return MomentSky.playing


func _handed_back(what: String) -> void:
	assert_eq(_sky().film_sun, 0.0, what + ": the hour is the game's own")
	assert_false((_world.get("patch") as Patch).cine_hold, what + ": Lumi has himself back")
	assert_eq(MomentSky.playing, null, what + ": nothing plays")
	assert_false(StoryScene.busy(_world), what + ": the screen is free")
	assert_true((_world.get("hud") as CanvasLayer).visible, what + ": the HUD is back")


func test_only_the_planets_in_the_middle_have_a_star() -> void:
	assert_eq([0, 1, 2, 3, 4].map(func(k: int) -> int: return MomentSky.star_of(k)), [-1, 2, 3, 4, -1])


func test_the_star_plays_through_and_the_beat_follows_once() -> void:
	var m := await _open()
	assert_not_null(m, "the picture started")
	if m == null:
		return
	assert_eq(m.planet, 2, "Ochre looks at Tidewell")
	assert_false(Homeward.beat_done("ochre_exit"), "a quit now owes the picture and the words")
	Engine.time_scale = 4.0
	assert_true(await _wait(func() -> bool: return m._t > 4.0, 30.0))
	assert_ne(_sky().film_sun, 0.0)
	assert_eq(m._name.text, Homeward.planet_name(2).to_upper())
	assert_true(await _wait(func() -> bool: return Homeward.beat_done("ochre_exit"), 30.0))
	await get_tree().process_frame
	_handed_back("played through")
	var d := HomewardDirector.of(_world)
	assert_false(d._busy)
	d._looked_up(1)
	assert_eq((Homeward.state()["beats"] as Array).count("ochre_exit"), 1)


func test_escape_skips_the_star_and_the_beat_still_comes() -> void:
	var m := await _open()
	if m == null:
		fail_test("no picture")
		return
	await _wait(func() -> bool: return m._t > 0.5, 20.0)
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	m.film._unhandled_input(ev)
	assert_true(await _wait(func() -> bool: return Homeward.beat_done("ochre_exit"), 6.0))
	assert_lt(m._t if is_instance_valid(m) else 0.0, MomentSky.TOTAL_S)
	await get_tree().process_frame
	_handed_back("skipped")


func test_a_star_closed_midway_leaves_nothing_behind() -> void:
	var m := await _open()
	if m == null:
		fail_test("no picture")
		return
	await _wait(func() -> bool: return m._t > 0.5, 20.0)
	m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_handed_back("freed")
	assert_true(Homeward.beat_done("ochre_exit"), "the news is not lost with the picture")
	assert_false(HomewardDirector.of(_world)._busy)


func test_the_star_waits_while_lumi_is_busy_but_not_for_ever() -> void:
	var lumi: Patch = _world.get("patch") as Patch
	lumi.cine_hold = true  # what patch_busy sees of any hold
	assert_false(MomentSky.calm(_world, 0.0))
	assert_true(await _wait(func() -> bool: return MomentSky.calm(_world, MomentSky.PATIENCE_S), 5.0))
	lumi.cine_hold = false


func test_a_flight_knows_the_share_he_leaves_and_the_bases() -> void:
	var sm: SiteManager = (_world.get("orbit") as SliceOrbit).sites.sm
	var f := MomentFlight.prepare(sm, 2)
	assert_eq(f.from_id, "ochre")
	assert_almost_eq(f.from_share, sm.planet_fraction(), 0.0001)
	assert_eq(f.from_bases.size(), Array(sm.built).filter(func(b: int) -> bool: return b != 0).size())
	assert_false(f.gained(), "a planet he has never been to has nothing new")
	assert_false(bool(MomentFlight.trip["known"]))
	f.board()  # no flight on the loading screen: it frees itself
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(f))
	MomentFlight.landed(_world.get("orbit") as SliceOrbit)
	assert_true(MomentFlight.trip.is_empty(), "read once")


## The picture itself, without a load: he leaves Ochre and comes back to a greener Tidewell.
func test_the_look_back_and_the_return_fill_the_screen() -> void:
	var screen := Control.new()
	screen.size = Vector2(960, 540)
	add_child_autofree(screen)
	var f := MomentFlight.new()
	f.from_id = "ochre"
	f.from_share = 0.3
	f.from_bases = [Vector3.BACK]
	f.to_id = "tidewell"
	f.was = 0.2
	f.now = 0.4
	f.to_bases = [Vector3.BACK, Vector3.RIGHT]
	screen.add_child(f)
	f.set_process(false)
	assert_eq(f.size, screen.size, "as large as the screen")
	assert_eq(f._globe.planet_id, "ochre")
	assert_almost_eq(float(f._green.get_shader_parameter("share")), 0.3, 0.0001)
	for i: int in 70:
		f._step(0.1)
	assert_eq(f._globe.planet_id, "tidewell")
	assert_almost_eq(float(f._green.get_shader_parameter("share")), 0.2, 0.01, "first as he left it")
	for i: int in 60:
		f._step(0.1)
	assert_almost_eq(float(f._green.get_shader_parameter("share")), 0.4, 0.0001, "then today's")
	f.queue_free()  # the landing takes it away at any moment
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(f))


func test_the_green_covers_exactly_the_share() -> void:
	var img: Image = MomentFlight.growth_map([Vector3(0, 0, 1), Vector3(1, 0.4, 0).normalized()]).get_image()
	for share: float in [0.1, 0.35, 0.8]:
		var green: float = 0.0
		var all: float = 0.0
		for y: int in img.get_height():
			var area: float = sin(PI * (y + 0.5) / img.get_height())
			for x: int in img.get_width():
				all += area
				green += area if img.get_pixel(x, y).r <= share else 0.0
		assert_almost_eq(green / all, share, 0.005)


func test_lumi_looks_round_only_on_greener_ground() -> void:
	var so: SliceOrbit = _world.get("orbit") as SliceOrbit
	var now: float = so.sites.sm.planet_fraction()
	MomentFlight.trip = {"to": "ochre", "was": now, "now": now, "known": true}
	MomentFlight.landed(so)
	assert_null(_world.get_node_or_null("MomentGlad"), "nothing changed, nothing happens")
	MomentFlight.trip = {"to": "ochre", "was": now - 0.02, "now": now, "known": true}
	MomentFlight.landed(so)
	var g: Node = _world.get_node_or_null("MomentGlad")
	assert_not_null(g)
	if g == null:
		return
	var model: PatchModel = (_world.get("patch") as Patch).model
	assert_true(await _wait(func() -> bool: return model._happy_target > 0.8, 6.0), "happy eyes")
	g.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_almost_eq(model._happy_target, 0.5, 0.001, "and his own again")
