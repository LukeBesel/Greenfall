extends GutTest
## Exercise the actual countdown, both exits from the course and the
## result clock with the race HUD and a live gameplay subtitle bar.

class Yard extends Node3D:
	var orbit: SliceOrbit
	var launching := false


class Rider extends Patch:
	func place_on_sphere(_pos: Vector3, _fwd: Vector3, _keep_height: bool = false) -> void:
		pass


class Trial extends Races:
	# No terrain, pad arrows or gate geometry in this yard.
	func _ready() -> void:
		hud = Hud.new()
		add_child(hud)
		hud.set_process(false)
		_wait = 1000.0

	func start_xf(_id: String, _side: float = 0.0, _back: float = 0.0) -> Transform3D:
		return Transform3D.IDENTITY

	func _light_next() -> void:
		pass

	func _arrows(_delta: float) -> void:
		pass


var _old: Array
var _yard: Yard
var _bar: Subtitles
var _r: Trial


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, Subtitles.current, Subtitles.film_holds_toasts,
		Subtitles.race_holds, Subtitles.chat_up, Settings.subtitles_enabled, Settings.companion_chats,
		SaidLately.lines.duplicate(), InputGuard.away, get_tree().paused]
	GameState.flags = {"glim": {"found": true}, "signal_tower": 1}
	GameState.stats = {}
	Subtitles.film_holds_toasts = false
	Subtitles.race_holds = false
	Subtitles.chat_up = false
	Settings.subtitles_enabled = true
	Settings.companion_chats = true
	SaidLately.lines.clear()
	InputGuard.away = false
	get_tree().paused = false
	_yard = add_child_autofree(Yard.new())
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_bar.set_process(false)
	_yard.orbit = autofree(SliceOrbit.new())
	_yard.orbit.w = _yard
	_yard.orbit.cam = autofree(SphereCam.new())
	_yard.orbit.sites = autofree(OrbitSites.new())
	_yard.orbit.sites.sled = autofree(HoverSled.new())
	_r = Trial.new()
	_r.name = "Races"
	_r.world = _yard
	_r.so = _yard.orbit
	_r.lumi = autofree(Rider.new())
	_r.lumi.sphere_motor = SphereMotor.new()
	for def: Dictionary in Races.all():
		var local := def.duplicate()
		local["laid"] = {"gates": [], "pads": []}
		_r.defs.append(local)
	_yard.add_child(_r)
	_r.set_process(false)
	_r.set_physics_process(false)


func after_each() -> void:
	_r._close(false)
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	Subtitles.current = _old[2]
	Subtitles.film_holds_toasts = _old[3]
	Subtitles.race_holds = _old[4]
	Subtitles.chat_up = _old[5]
	Settings.subtitles_enabled = _old[6]
	Settings.companion_chats = _old[7]
	SaidLately.lines = _old[8]
	InputGuard.away = _old[9]
	get_tree().paused = _old[10]


func _begin_lap(id: String = "vd_flags") -> void:
	Races.saved(id)["won"] = true  # a retry after a previous win must still use today's result
	_r.start(id)
	assert_eq(_r.run["count"], Races.COUNT_S)
	assert_true(Subtitles.race_holds)
	_r._physics_process(Races.COUNT_S)
	assert_eq(_r.run["phase"], "race")


func _finish_lap(t: float = 88.0) -> void:
	_r._finish(t)
	_r._physics_process(3.1)
	assert_true(_r.run.is_empty())
	assert_false(Subtitles.race_holds)
	assert_true(_r.hud._panel.visible)


func _line() -> String:
	return str(_bar._cur.get("line", ""))


func test_each_course_has_one_speaker_and_all_three_lines() -> void:
	var book := Economy.read_json("res://data/race_lines.json")
	assert_eq(book.size(), Races.all().size())
	for def: Dictionary in Races.all():
		var id: String = def["id"]
		var row: Dictionary = book.get(id, {})
		assert_eq(row.get("speaker"), "wren" if id in ["oc_chase", "tw_flags", "rm_flags"] else "glim", id)
		for key: String in ["before", "won", "retry"]:
			assert_false(str(row.get(key, {}).get("text", "")).strip_edges().is_empty(), id + " " + key)


func test_tie_gets_one_win_line_only_after_the_card() -> void:
	_begin_lap()
	assert_eq(_line(), tr("Ten flags. I’ve already picked my favourite."))
	assert_eq(_bar._cur.get("speaker"), "glim")
	_finish_lap()
	_r._process(4.99)
	assert_true(_r.hud._panel.visible)
	assert_eq(_line(), "")
	_r._process(0.05)
	assert_false(_r.hud._panel.visible)
	assert_eq(_line(), tr("You even brought my favourite home."))
	_r._process(2.0)
	assert_eq(_bar.starts_total, 2)


func test_a_close_loss_on_a_won_course_still_gets_retry() -> void:
	_begin_lap()
	_finish_lap(88.01)
	_r._process(5.1)
	assert_eq(_line(), tr("Next time, my favourite first. Which one was it?"))


func test_timeout_gets_wrens_retry() -> void:
	_begin_lap("rm_flags")
	assert_eq(_bar._cur.get("speaker"), "wren")
	_r._lose(116.0)
	_r._physics_process(3.1)
	_r._process(5.1)
	assert_eq(_line(), tr("Take a moment to warm up. I’m still here."))
	assert_eq(_bar.starts_total, 2)


func test_abandon_clears_our_line_and_never_replies() -> void:
	_begin_lap()
	_r._close(false)
	_r._process(6.0)
	assert_eq(_line(), "")
	assert_eq(_bar.starts_total, 1)


func test_restart_during_the_card_drops_the_old_result() -> void:
	_begin_lap()
	_finish_lap()
	_r._process(2.0)
	_begin_lap("rm_flags")
	_r._process(6.0)
	assert_eq(_line(), tr("Twelve flags in the snow. I can see every one."))
	_finish_lap(90.0)
	_r._process(5.1)
	assert_eq(_line(), tr("You brought a little colour back from the snow."))
	assert_eq(_bar.starts_total, 3)


func test_no_signal_does_not_leave_a_message_for_later() -> void:
	GameState.flags["signal_tower"] = 0
	_begin_lap("rm_flags")
	_finish_lap(90.0)
	_r._process(5.1)
	GameState.flags["signal_tower"] = 1
	_r._process(1.0)
	assert_true(SaidLately.lines.is_empty())


func test_speech_off_does_not_spend_a_turn_for_either_speaker() -> void:
	Settings.subtitles_enabled = false
	_begin_lap()
	_finish_lap()
	_r._process(5.1)
	_begin_lap("rm_flags")
	_finish_lap(90.0)
	_r._process(5.1)
	assert_true(SaidLately.lines.is_empty())
	assert_eq(_bar.starts_total, 0)


func test_juno_needs_discovery_and_chats_enabled() -> void:
	Glim.st()["found"] = false
	_begin_lap()
	_finish_lap()
	_r._process(5.1)
	Glim.st()["found"] = true
	Settings.companion_chats = false
	_begin_lap()
	_finish_lap()
	_r._process(5.1)
	assert_true(SaidLately.lines.is_empty())


func test_another_guide_keeps_the_bar_and_opening_never_queues() -> void:
	_bar.queue_line("Go!", "glim", "guide")
	_begin_lap()
	assert_eq(_bar._cur.get("guide"), "guide")
	_r._close(false)
	assert_eq(_bar._cur.get("guide"), "guide")
	_bar.dismiss_guide("guide")
	assert_eq(_line(), "")
	assert_eq(SaidLately.lines.size(), 1)


func test_paused_then_busy_waits_for_a_free_turn() -> void:
	_begin_lap()
	_finish_lap()
	get_tree().paused = true
	_r._lines.tick(_yard, 15.0, 0.0)
	get_tree().paused = false
	assert_eq(_line(), "")
	_bar.queue_line("Go!", "wren", "guide")
	_r._process(5.1)
	assert_eq(_bar._cur.get("guide"), "guide")
	_bar.dismiss_guide("guide")
	_r._process(0.1)
	assert_eq(_line(), tr("You even brought my favourite home."))


func test_leaving_the_world_cancels_a_pending_reply() -> void:
	_begin_lap()
	_finish_lap()
	_yard.remove_child(_r)
	_r._process(5.1)
	assert_eq(_line(), "")
	_yard.add_child(_r)


func test_restart_replaces_an_active_reply_but_keeps_the_radio_limit() -> void:
	_begin_lap()
	_finish_lap()
	_r._process(5.1)
	assert_eq(_line(), tr("You even brought my favourite home."))
	_begin_lap("rm_flags")
	assert_eq(_line(), tr("Twelve flags in the snow. I can see every one."))
	_r._close(false)
	_begin_lap()
	assert_eq(_line(), "")
	assert_eq(_bar.starts_total, Subtitles.PACE_MAX)
	assert_true(_bar._queue.is_empty())


func test_busy_bar_does_not_keep_an_old_result_indefinitely() -> void:
	_begin_lap()
	_finish_lap()
	_bar.queue_line("Go!", "glim", "guide")
	_r._process(5.0)
	_r._process(9.0)
	_bar.dismiss_guide("guide")
	_r._process(0.1)
	assert_eq(_line(), "")
	assert_eq(_bar.starts_total, 2)
