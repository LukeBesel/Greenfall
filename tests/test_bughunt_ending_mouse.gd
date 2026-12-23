extends GutTest
## After the Verdance ending (story/verdance_ending.gd) the mouse pointer stayed on the picture: the
## numbers card (ui/ending_stats.gd) and the way-on card (ui/to_be_continued.gd open_next) show the
## pointer, and the ending gave the game back with SliceOrbit.set_input(true), which never takes it
## again. A mouse player got the camera back at the first click; a controller player kept the
## pointer in the middle of the screen. Every other screen closes through SliceOrbit.on_modal_closed
## (controls, then OrbitCrews.on_view: the pointer follows the view).
##
## Two kinds of proof in one file. Headless has no mouse mode (Input.mouse_mode always reads
## VISIBLE), so there the tests count the game's own calls: OrbitCrews.view_syncs goes up each time
## the pointer is matched to the view. With a window (xvfb-run -a godot --rendering-driver opengl3)
## Input.mouse_mode is real and the same tests read it as well.
## Builds the real world once (scenes/slice.tscn, fresh, no opening film).

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _flags: Dictionary
var _mouse: Input.MouseMode


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	_mouse = Input.mouse_mode
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	await _wait(func() -> bool: return _world.get("orbit") != null and _so().layers != null and _world.get("codex") != null and HomewardDirector.of(_world) != null, 240.0)
	for k: int in 30:
		await get_tree().physics_frame


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	StorySfx.finish_pending()
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	Input.mouse_mode = _mouse
	GameState.new_game()


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)


func after_each() -> void:
	for n: Node in _world.get_children():
		if n is VerdanceEnding or n is CreditsRoll:
			n.free()
	get_tree().paused = false
	BloomFinale.wrapping_up = false
	DevHooks.args.erase("close-planets")
	DevHooks.args.erase("open-planets")
	_so().set_input(true)
	GameState.flags = _flags


func _wait(until: Callable, s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(until.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _real() -> bool:
	return DisplayServer.get_name() != "headless"


func _find(type: Variant, under: Node) -> Node:
	for n: Node in under.get_children():
		if is_instance_of(n, type):
			return n
	return null


## Closes the numbers, the credits and the card as they come up, until the ending is over.
## `seen` collects what was shown; `pointer_shown` says whether the pointer was free under each
## card that needs a click (only readable with a window).
func _through(e: VerdanceEnding, to_map: bool = false) -> Dictionary:
	var out: Dictionary = {"seen": [], "captured_under_a_card": []}
	var over: Array = [false]
	e.finished.connect(func() -> void: over[0] = true)
	var t0: int = Time.get_ticks_msec()
	while not over[0] and is_instance_valid(e) and Time.get_ticks_msec() - t0 < (300000 if _real() else 60000):  # a software-drawn window runs at a few pictures a second
		var numbers: EndingStats = _find(EndingStats, e) as EndingStats
		var roll: CreditsRoll = _find(CreditsRoll, _world) as CreditsRoll
		var card: ToBeContinued = _find(ToBeContinued, e) as ToBeContinued
		if numbers and not bool(numbers.get("_done")):
			(out["seen"] as Array).append("stats")
			if _real() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				(out["captured_under_a_card"] as Array).append("stats")
			numbers.close()
		elif roll and not bool(roll.get("_done")):
			(out["seen"] as Array).append("credits")
			roll.skip()
		elif card and card.is_open and float(card.get("_t")) >= 0.5:
			(out["seen"] as Array).append("card")
			if _real() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				(out["captured_under_a_card"] as Array).append("card")
			card.call("_answer", to_map)
		await get_tree().process_frame
	out["over"] = over[0]
	return out


## The game has the screen back: not paused, Lumi's controls on, and the pointer matched to the
## view since `syncs_before` (with a window: really captured, or asked for behind another one).
func _assert_handed_back(syncs_before: int, what: String) -> void:
	assert_false(get_tree().paused, "%s: the game runs again" % what)
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled, "%s: Lumi's controls are back" % what)
	assert_true(_so().cam.input_enabled, "%s: the camera is back" % what)
	assert_gt(_so().crews.view_syncs, syncs_before, "%s: the pointer was given back to the camera (OrbitCrews.on_view ran)" % what)
	if _real():
		assert_eq(Input.mouse_mode, InputGuard.mode_for(DisplayServer.window_is_focused()), "%s: the mouse is the camera's again" % what)


func test_the_cradle_ending_resumed_at_the_numbers_gives_the_pointer_back() -> void:
	DevHooks.args["close-planets"] = true
	GameState.flags[VerdanceEnding.FLAG] = true
	GameState.flags[VerdanceEnding.STEP] = "film"  # the game was closed on the numbers card
	var before: int = _so().crews.view_syncs
	var e: VerdanceEnding = VerdanceEnding.resume(_world)
	assert_not_null(e, "the rest of the ending is owed")
	if e == null:
		return
	var got: Dictionary = await _through(e)
	assert_true(got["over"], "the ending came to its end")
	assert_eq(got["seen"], ["stats", "credits"], "numbers, then credits, no card where the game ends here")
	assert_eq(got["captured_under_a_card"], [], "the pointer is free under every card that needs a click")
	_assert_handed_back(before, "Cradle ending, resumed")


func test_the_onward_ending_skipped_gives_the_pointer_back() -> void:
	DevHooks.args["open-planets"] = true
	GameState.flags.erase(VerdanceEnding.STEP)
	var before: int = _so().crews.view_syncs
	var e: VerdanceEnding = VerdanceEnding.play(_world)
	assert_not_null(e, "the film starts")
	if e == null:
		return
	assert_true(e.onward, "the onward cut")
	for k: int in 5:
		await get_tree().process_frame
	e.set("_skipped", true)  # Esc / B (the _input branch, without the one-second guard)
	e.call("_end")
	var got: Dictionary = await _through(e)
	assert_true(got["over"], "the ending came to its end")
	assert_eq(got["seen"], ["stats", "credits", "card"], "numbers, credits, then the way on")
	assert_eq(got["captured_under_a_card"], [], "the pointer is free under every card that needs a click")
	assert_true(VerdanceEnding.onward_done())
	_assert_handed_back(before, "onward ending, Stay")


func test_the_onward_ending_resumed_at_the_card_gives_the_pointer_back() -> void:
	DevHooks.args["open-planets"] = true
	GameState.flags[VerdanceEnding.STEP] = "credits"  # closed on the card: only the card is owed
	var before: int = _so().crews.view_syncs
	var e: VerdanceEnding = VerdanceEnding.resume(_world)
	assert_not_null(e)
	if e == null:
		return
	var got: Dictionary = await _through(e)
	assert_eq(got["seen"], ["card"])
	assert_eq(got["captured_under_a_card"], [])
	_assert_handed_back(before, "onward ending, resumed at the card")


## A world torn down in the middle of the wrap-up (quit to the title) must not grab the pointer.
func test_an_ending_cut_short_by_leaving_does_not_take_the_pointer() -> void:
	DevHooks.args["close-planets"] = true
	GameState.flags[VerdanceEnding.FLAG] = true
	GameState.flags[VerdanceEnding.STEP] = "film"
	var e: VerdanceEnding = VerdanceEnding.resume(_world)
	assert_not_null(e)
	if e == null:
		return
	await get_tree().process_frame
	var before: int = _so().crews.view_syncs
	_world.remove_child(e)  # what a scene change does to it
	assert_eq(_so().crews.view_syncs, before, "leaving: the pointer stays as it is")
	assert_false(get_tree().paused, "but the game is not left paused")
	e.free()


## The same slip beside the ending: the Locker (ui/locker_panel.gd open_overlay) shows the pointer
## and pauses the game, and closing it (Esc / B or Close) only unpaused it.
func test_closing_the_locker_gives_the_pointer_back() -> void:
	var before: int = _so().crews.view_syncs
	var cl: CanvasLayer = LockerPanel.open_overlay(_world)
	for k: int in 3:
		await get_tree().process_frame
	assert_true(get_tree().paused, "the Locker stops the game")
	if _real():
		assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "the pointer is free over the Locker")
	assert_eq(_so().crews.view_syncs, before, "nothing takes the pointer while it is open")
	(cl.get_meta("shut") as Callable).call()  # what Close and Esc / B call
	assert_false(get_tree().paused, "the game runs again")
	assert_gt(_so().crews.view_syncs, before, "the pointer was given back to the camera (OrbitCrews.on_view ran)")
	if _real():
		assert_eq(Input.mouse_mode, InputGuard.mode_for(DisplayServer.window_is_focused()), "the mouse is the camera's again")
	var id: int = cl.get_instance_id()  # (a lambda must not hold the layer: it is freed under it)
	await _wait(func() -> bool: return not is_instance_id_valid(id), 5.0)
