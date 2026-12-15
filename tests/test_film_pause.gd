extends GutTest
## [GF-040] Space / A pauses every story film the way it pauses the opening (StoryPause), and Esc
## skips it, also while paused. The ending of this release (VerdanceEnding) and the old campaign's
## ark finale (BloomFinale). Builds the real world once (scenes/slice.tscn, fresh, no film).

var _world: Node3D
var _args: Dictionary
var _was: bool

func before_all() -> void:
	_was = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null or _world.get("codex") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	while Loader.busy():
		await get_tree().process_frame
	for k: int in 30:
		await get_tree().physics_frame

func after_all() -> void:
	Engine.time_scale = 1.0
	_world.queue_free()
	await get_tree().process_frame
	DevHooks.args = _args
	SaveManager.enabled = _was

func _space() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = true
	return e

func _esc() -> InputEventAction:
	var e := InputEventAction.new()
	e.action = "ui_cancel"
	e.pressed = true
	return e

func test_ending_pauses_and_skips() -> void:
	var e: VerdanceEnding = VerdanceEnding.play(_world)
	assert_not_null(e)
	for k: int in 60:
		await get_tree().process_frame
	var t0: float = e._t
	Input.parse_input_event(_space())
	Input.flush_buffered_events()
	await get_tree().process_frame
	assert_true(e._pauser.paused, "Space pauses the ending")
	for k: int in 30:
		await get_tree().process_frame
	assert_almost_eq(e._t, t0, 0.2, "its clock stands still")
	Input.parse_input_event(_space())
	Input.flush_buffered_events()
	await get_tree().process_frame
	assert_false(e._pauser.paused)
	assert_eq(Engine.time_scale, 1.0)
	for k: int in 40:
		await get_tree().process_frame
	assert_gt(e._t, t0 + 0.2, "it plays on")
	Input.parse_input_event(_space())
	Input.flush_buffered_events()
	await get_tree().process_frame
	assert_true(e._pauser.paused)
	e._unhandled_input(_esc())
	assert_eq(Engine.time_scale, 1.0, "a skip while paused lets go of the clock")
	assert_true(e._restored)
	await get_tree().create_timer(3.0).timeout

func test_bloom_finale_pauses_and_skips() -> void:
	var f := BloomFinale.new()
	f.world = _world
	_world.add_child(f)
	f.play()
	for k: int in 40:
		await get_tree().process_frame
	f._unhandled_input(_space())
	assert_true(f._pauser.paused)
	assert_eq(Engine.time_scale, 0.0)
	f._unhandled_input(_space())
	assert_eq(Engine.time_scale, 1.0)
	f._unhandled_input(_esc())
	for k: int in 5:
		await get_tree().process_frame
	assert_true(f._restored, "Esc ends the finale")
	assert_false(BloomFinale.playing)
	var roll: Node = _world.find_child("*Credits*", true, false)
	if roll:
		roll.queue_free()
