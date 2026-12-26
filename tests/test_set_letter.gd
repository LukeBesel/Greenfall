extends GutTest
## The letter that opens a moment after the last of a planet's six keepsakes. It opened whatever was on
## screen by then, such as the map. And it was noted as read at the pickup, so leaving the base or
## closing the game in those two seconds lost it. It waits for a free screen, and stays owed until it
## opens.
## Builds the real world once (scenes/slice.tscn, fresh, no film).

const KEY := "treasures_set_verdance"

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_was_enabled = SaveManager.enabled
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	# These map and travel cases start after WREN's opening instructions.
	# test_letter_over_line.gd covers both directions while a line is due.
	GameState.flags["onboard_brief"] = true
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_so() == null or _so().layers == null or HomewardDirector.of(_world) == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	await wait_physics_frames(30)
	for d: Dictionary in Treasures.list("verdance"):
		Treasures.keep(str(d["id"]))


func after_all() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await wait_process_frames(2)
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _doc() -> DocumentView:
	return _world.get("doc_view") as DocumentView


func _treasures() -> Treasures:
	var t: Treasures = add_child_autofree(Treasures.new())
	t.world = _world
	t.planet = "verdance"
	return t


func _input_on() -> bool:
	return ((_world.get("patch") as Patch).input as PlayerInput).enabled


## Counts frames, not seconds: an open letter pauses the game.
func _until_open(s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not _doc().is_open and Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await get_tree().process_frame
	return _doc().is_open


func before_each() -> void:
	GameState.flags.erase(KEY)


func after_each() -> void:
	if _doc().is_open:
		_doc().close_doc()
	if _so().layers.survey.is_open:
		_so().layers.survey.close_view()
	get_tree().paused = false
	_so().set_input(true)


func test_the_letter_opens_in_play() -> void:
	assert_true(bool(GameState.flags.get("onboard_brief", false)), "the briefing was already heard")
	_treasures()._open_set_letter()
	assert_true(await _until_open(8.0), "the letter opens")
	assert_true(bool(GameState.flags.get(KEY, false)), "and is noted then")
	_doc().close_doc()
	assert_true(_input_on(), "closing it gives the controls back")


func test_the_letter_waits_for_the_map() -> void:
	_so().layers.open_survey()
	await wait_physics_frames(2)
	assert_true(_so().layers.survey.is_open, "the map is open")
	_treasures()._open_set_letter()
	assert_false(await _until_open(4.0), "nothing opens over the map")
	assert_false(bool(GameState.flags.get(KEY, false)), "still owed")
	if _doc().is_open:
		_doc().close_doc()
		assert_false(_input_on() and _so().layers.survey.is_open, "the controls did not come back under the map")
	_so().layers.survey.close_view()
	assert_true(await _until_open(4.0), "it opens once the map is closed")


func test_a_letter_missed_by_flying_off_comes_at_the_next_base() -> void:
	var t := _treasures()
	t._open_set_letter()
	await wait_process_frames(3)
	t.free()  # the base's own things go when Lumi flies off
	assert_false(await _until_open(3.5), "gone with the base")
	assert_false(bool(GameState.flags.get(KEY, false)), "still owed")
	var next := _treasures()
	next.hub_index = 99  # a base without finds of its own
	next.setup()
	assert_true(await _until_open(8.0), "the next base brings it")


func test_a_waiting_letter_ends_quietly_when_its_base_leaves() -> void:
	_so().layers.open_survey()
	await wait_physics_frames(2)
	var t := _treasures()
	t._open_set_letter()
	await wait_seconds(3.0)  # past the first pause: it waits for the map now
	remove_child(t)  # a base is taken out of the world before it is freed
	await wait_seconds(1.0)
	_so().layers.survey.close_view()
	assert_false(await _until_open(1.5), "gone with the base")
	assert_false(bool(GameState.flags.get(KEY, false)), "still owed")
