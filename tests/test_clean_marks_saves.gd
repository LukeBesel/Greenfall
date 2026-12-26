extends GutTest
## A mark of the "Clean N%" steps in the real game (scenes/slice.tscn) on Ochre and on Rime: the example of
## tests/fixtures/marks/ stands and plays, the game is saved and left, and after Continue it stands again, without
## its moment. The mark is there for the test only. Everything is in a scratch save folder, never the player's.

const DIR: String = "res://tests/fixtures/marks/"
const ID: String = "example"

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, PlanetCfg.current, Economy.planet["name"]]
	_state = GameState.to_dict()


func before_each() -> void:
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = "clean_marks_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.enabled = true
	SaveManager.damage_notice = ""


func after_each() -> void:
	await _close()
	SaveManager.enabled = false
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.damage_notice = ""


func after_all() -> void:
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	PlanetCfg.use_planet(_keep[7])
	Economy.planet["name"] = _keep[8]
	GameState.from_dict(_state)
	SteamService.detach()


## A new world on a campaign planet, as after the first flight there (CradleMode, --planet-start).
func _land_on(planet: String) -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Homeward.make_planet_world(Homeward.planet_index(planet))
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	CradleMode.profile["unlocked"] = true
	CradleMode.apply_current()
	CradleMode.prepare_new_world_state({"rocket_tier": 1})
	GameState.orbit["rocket_owned"] = true
	GameState.orbit["rocket_site"] = 0


func _open() -> void:
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _until(func() -> bool: return _world.get("orbit") != null and _world.get("planet") != null, 240.0)
	for i: int in 10:
		await get_tree().physics_frame


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


func _until(ok: Callable, most_s: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while not bool(ok.call()) and Time.get_ticks_msec() - t0 < most_s * 1000.0:
		await get_tree().process_frame


## The planet's director with the example as its only mark. The test makes its looks round.
func _marks(planet: String) -> CleanMarks:
	var m: CleanMarks = CleanMarks.of(_world)
	assert_eq(m.planet, planet)
	m.set_process(false)
	for own: CleanMark in m.marks.values():
		own.free()
	m.marks.clear()
	m.setup(planet, Economy.read_json(DIR + "marks.json"), DIR)
	m.set_process(false)
	assert_eq(m.marks.keys(), [ID])
	await _until(func() -> bool: return m.can_stand(m.marks[ID]), 120.0)
	assert_true(m.can_stand(m.marks[ID]), "%s: the home base is built" % planet)
	return m


func _look(m: CleanMarks, s: float) -> void:
	for i: int in ceili(s / 0.33):
		while m.tick(0.33):
			pass


func test_a_mark_survives_save_quit_and_continue_on_ochre() -> void:
	await _there_and_back("ochre")


func test_a_mark_survives_save_quit_and_continue_on_rime() -> void:
	await _there_and_back("rime")


func _there_and_back(planet: String) -> void:
	_land_on(planet)
	await _open()
	assert_eq(PlanetCfg.current, planet)
	var m: CleanMarks = await _marks(planet)
	var s: Dictionary = CleanMarks.st()  # its share is reached, its moment is still to come
	s["planet"] = planet
	s["top"] = 0.12
	s["seen"] = []
	s["wait"] = [ID]
	m._start(m.marks[ID])
	assert_true((m.marks[ID] as CleanMark).standing, "%s: it stands" % planet)
	var t: Array = [Time.get_ticks_msec()]
	await _until(func() -> bool:
		var now: int = Time.get_ticks_msec()
		m.tick((now - int(t[0])) / 1000.0)
		t[0] = now
		return m.playing_id == "", 90.0)
	assert_eq(m.playing_id, "", "%s: its moment is over" % planet)
	assert_eq(int(CleanMarks.state_of(ID).get("lit", 0)), 1, "%s: it played" % planet)

	assert_true(SaveManager.save_game(), "%s: saved" % planet)
	await _close()
	SaveManager.enabled = false
	GameState.new_game()
	SaveManager.enabled = true
	assert_false(GameState.flags.has(CleanMarks.STATE), "nothing is left in memory")
	await _open()

	assert_eq(PlanetCfg.current, planet, "Continue opens the same planet")
	m = await _marks(planet)
	assert_true(m.reached(ID), "%s: the share it saw is kept" % planet)
	_look(m, 60.0)
	var mark: CleanMark = m.marks[ID]
	assert_true(mark.standing, "%s: it stands again" % planet)
	assert_eq(m.playing_id, "", "%s: without its moment" % planet)
	assert_true(ID in (CleanMarks.st()["seen"] as Array))
	assert_false(ID in (CleanMarks.st().get("wait", []) as Array))
	assert_eq(int(CleanMarks.state_of(ID).get("lit", 0)), 1, "%s: it does not play twice" % planet)
	assert_eq((_world.get("interactables") as Interactables).prompt(mark.stand_point()), "E   ring the post", "%s: E works at it" % planet)
