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

## GF-040: once played, the ending and the finale can be watched again from the Codex; a rewatch
## writes none of the film's own flags, shows no toast and leaves the parked ark where it was.
func test_rewatch_ending_and_finale_write_nothing() -> void:
	await get_tree().create_timer(2.5).timeout  # the finale above rolls its credits 1.5 s after it ends
	for n: Node in _rolls():
		n.free()
	get_tree().paused = false  # the finale test above left its credits roll paused over the game
	await get_tree().create_timer(1.0).timeout
	var c: Vector3 = (_world.get("patch") as Node3D).global_position
	GameState.flags[VerdanceEnding.FLAG] = true
	GameState.flags[VerdanceEnding.FLAG_AT] = [c.x, c.y, c.z]
	GameState.flags["cradle_park"] = [c.x, c.y, c.z]
	GameState.flags["credits_seen"] = true
	var ids: Array = FilmRewatch.available().map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_true("ending" in ids and "finale" in ids, str(ids))
	var keys: Array[String] = [VerdanceEnding.FLAG, VerdanceEnding.FLAG_AT, "credits_seen", "bloom_finale_seen", "cradle_park"]
	var before: Dictionary = {}
	for k: String in keys:
		before[k] = GameState.flags.get(k, null)
	var toasts: Array = []
	var cb := func(t: String, _kind: String) -> void: toasts.append(t)
	EventBus.toast.connect(cb)
	assert_true(FilmRewatch.play("ending", _world))
	var e: VerdanceEnding = _world.get_node_or_null("VerdanceEnding") as VerdanceEnding
	assert_not_null(e)
	assert_true(e.rewatching)
	await get_tree().create_timer(1.5).timeout  # the film takes no skip in its first second
	e._unhandled_input(_esc())
	await get_tree().create_timer(2.0).timeout
	assert_false(VerdanceEnding.playing)
	var park: Node3D = _world.get_node_or_null("CradleParked") as Node3D
	assert_not_null(park, "the ark is parked again")
	assert_true(FilmRewatch.play("finale", _world))
	for k: int in 40:
		await get_tree().process_frame
	var f: BloomFinale = null
	for n: Node in _world.get_children():
		if n is BloomFinale:
			f = n
	assert_not_null(f)
	f._unhandled_input(_esc())
	await get_tree().create_timer(2.0).timeout
	assert_false(BloomFinale.playing)
	EventBus.toast.disconnect(cb)
	for k: String in keys:
		assert_eq(GameState.flags.get(k, null), before[k], "a rewatch leaves %s alone" % k)
	assert_false(tr(VerdanceEnding.AFTER_TOAST) in toasts, "no after-film toast")
	assert_eq(_rolls().size(), 0, "no credits on a rewatch")
	assert_not_null(_world.get_node_or_null("CradleParked"), "the parked ark stays")


func _rolls() -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CreditsRoll:
			out.append(n)
		stack.append_array(n.get_children())
	return out
