extends GutTest
## A quit between a story beat and WREN's words about it: the beat is in the profile at once, so the
## words have to be owed there too, or they are never said (systems/homeward_director.gd _owed_words).

var _profile: Dictionary
var _persist: bool
var _flags: Dictionary


class QuietWorld extends Node3D:
	var launching := false
	var patch: Node3D
	var orbit: SliceOrbit
	var interactables: Node
	var wren: Wren


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	_flags = GameState.flags.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags.clear()
	GameState.flags["signal_tower"] = 2
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	GameState.flags = _flags


## A director as after a start of the game; the profile goes through a file's JSON first.
func _start() -> HomewardDirector:
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	var world: QuietWorld = add_child_autofree(QuietWorld.new())
	world.wren = Wren.new()
	world.wren.world = world
	world.add_child(world.wren)
	world.wren.set_process(false)
	var d := HomewardDirector.new()
	d.world = world
	d.set_process(false)
	world.add_child(d)
	d._restore_records()
	return d


func _said(d: HomewardDirector) -> Array:
	return ((d.world as QuietWorld).wren._queue).map(func(l: Dictionary) -> String: return str(l["text"]))


func _hear_all(d: HomewardDirector) -> void:
	for l: Dictionary in (d.world as QuietWorld).wren._queue:
		if (l.get("cue", Callable()) as Callable).is_valid():
			(l["cue"] as Callable).call()


func test_the_halfway_reply_survives_a_quit_before_it() -> void:
	var d := _start()
	d._busy = true  # a screen is up: the reply waits
	d.record_survey(0.55)
	assert_true("half" in d._queue)
	d = _start()
	assert_true("half" in d._queue, "still owed after Continue")
	d._pump()
	assert_true(Homeward.beat_done("ochre_half"))
	assert_gt(_said(d).size(), 0)
	d = _start()  # closed before she said it
	assert_true("half" in d._queue, "not heard yet")
	d._pump()
	_hear_all(d)
	d = _start()
	assert_false("half" in d._queue, "said once and for all")


func test_exit_lines_cut_short_are_said_after_continue_and_only_then() -> void:
	var d := _start()
	d._exit_beat(1)
	var lines: Array = _said(d)
	assert_gt(lines.size(), 1)
	d = _start()
	assert_true("words:1" in d._queue, "closed before she had finished")
	d._pump()
	assert_eq(_said(d), lines, "the same words")
	_hear_all(d)
	d = _start()
	assert_false("words:1" in d._queue)


func test_exit_lines_are_dropped_once_the_next_planet_was_seen() -> void:
	var d := _start()
	d._exit_beat(1)
	Homeward.make_planet_world(2)
	d = _start()
	assert_false("words:1" in d._queue)
	assert_false(Homeward.beat_done(d._exit_due(1)))


## Homecoming marks the game done before its credits roll. Closed while they rolled, they were gone.
func test_credits_cut_short_roll_again_after_continue_and_only_then() -> void:
	(Homeward.state()["beats"] as Array).append("homecoming_credits_due")  # as Homecoming.play leaves it
	var d := _start()
	assert_true("credits" in d._queue, "owed after Continue")
	d._pump()
	await wait_process_frames(2)
	var rolls: Array[Node] = d.world.find_children("*", "CreditsRoll", true, false)
	assert_eq(rolls.size(), 1, "they roll")
	assert_true(Homeward.beat_done("homecoming_credits_due"), "still owed while they roll")
	if rolls.size() == 1:
		rolls[0].call("skip")
		await rolls[0].tree_exited
	await wait_process_frames(2)
	assert_false(Homeward.beat_done("homecoming_credits_due"))
	d = _start()
	assert_false("credits" in d._queue)
