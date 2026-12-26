extends GutTest
## Continue on Rime with both sets complete and neither letter read. Setup
## schedules both before DocumentView exists on a spread load. Advance
## only their own waits and the two live radio clocks.

signal hosts_ready

const SET_KEY := "treasures_set_rime"
const CREW_KEY := "crew_finds_set_rime"


class Yard extends Node3D:
	signal built
	var building := true
	var wren: Wren
	var patch: Patch
	var field: SphereField
	var orbit: SliceOrbit
	var doc_view: DocumentView
	var launching := false

	func any_modal_open() -> bool:
		return orbit.any_modal_open()


var _old: Array
var _world: Yard
var _bar: Subtitles
var _done: Array[String] = []


func before_each() -> void:
	_old = [GameState.flags, PlanetCfg.current, Settings.subtitles_enabled, Subtitles.current,
			Subtitles.chat_up, SaidLately.lines.duplicate(), Input.mouse_mode, get_tree().paused,
			Subtitles.film_holds_toasts, Subtitles.race_holds, Settings.subtitle_hold]
	var found: Array[String] = []
	for row: Dictionary in Treasures.list("rime") + Treasures.crew("rime"):
		found.append(str(row["id"]))
	GameState.flags = JSON.parse_string(JSON.stringify({"signal_tower": 1, "treasures": found}))
	PlanetCfg.current = "rime"
	Settings.subtitles_enabled = true
	Subtitles.chat_up = false
	Subtitles.film_holds_toasts = false
	Subtitles.race_holds = false
	Settings.subtitle_hold = 1.0
	_done.clear()
	_world = Yard.new()
	add_child(_world)
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world
	_world.orbit.cam = autofree(SphereCam.new())
	_world.orbit.globe = autofree(OrbitPlanet.new())
	_world.orbit.globe.site_manager = autofree(SiteManager.new())
	_world.orbit.globe.site_manager.planet_id = "rime"
	var grid := SphereGrid.new()
	grid.generate(1)
	_world.field = SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	var home := HomewardDirector.new()
	home.name = "HomewardDirector"
	home.world = _world
	_world.add_child(home)
	home.set_process(false)
	_world.wren = Wren.new()
	_world.wren.world = _world
	_world.add_child(_world.wren)
	_world.wren.set_process(false)
	_bar = Subtitles.new()
	_world.add_child(_bar)
	_bar.set_process(false)
	_world.wren.line_out.connect(_bar.show_line)
	_bar.line_done.connect(func(who: String) -> void: _done.append(who))


func after_each() -> void:
	if _world.doc_view and _world.doc_view.is_open:
		_world.doc_view.close_doc()
	_world.free()
	GameState.flags = _old[0]
	PlanetCfg.current = _old[1]
	Settings.subtitles_enabled = _old[2]
	Subtitles.current = _old[3]
	Subtitles.chat_up = _old[4]
	SaidLately.lines = _old[5]
	Input.mouse_mode = _old[6]
	get_tree().paused = _old[7]
	Subtitles.film_holds_toasts = _old[8]
	Subtitles.race_holds = _old[9]
	Settings.subtitle_hold = _old[10]


func _resume(sets: Array[Treasures]) -> Array[Tween]:
	for finds: Treasures in sets:
		finds.world = _world
		finds.hub_index = 99  # a base without local props
		_world.add_child(finds)
		finds.set_process(false)
		finds.setup()
	call_deferred("emit_signal", &"hosts_ready")  # after the deferred openers
	await hosts_ready
	var waits := _mount_reader()
	assert_eq(waits.size(), sets.size(), "one wait per restored letter")
	return waits


func _mount_reader() -> Array[Tween]:
	_world.doc_view = DocumentView.new()
	_world.add_child(_world.doc_view)
	_world.building = false
	var before := get_tree().get_processed_tweens()
	_world.built.emit()
	var waits: Array[Tween] = []
	for tw: Tween in get_tree().get_processed_tweens():
		if not before.has(tw):
			waits.append(tw)
	return waits


func _retry(waiting: Tween, seconds: float) -> Tween:
	if not is_instance_valid(waiting):
		fail_test("no letter was scheduled")
		return null
	var before := get_tree().get_processed_tweens()
	waiting.custom_step(seconds)
	var after := get_tree().get_processed_tweens()
	return null if after.is_empty() or before.has(after.back()) else after.back()


func _tick() -> void:
	_world.wren._process(0.25)
	_bar._process(0.25)


func _finish_reading() -> void:
	for i: int in 600:
		if not _bar.needs_bar() and _world.wren.queued() == 0:
			return
		_tick()
	fail_test("the message never finished")


func test_continue_both_letters_wait_for_the_last_page() -> void:
	var due: Array[Tween] = await _resume([Treasures.new(), CrewFinds.new()])
	if due.size() != 2:
		return
	_world.wren.speak("A light is still on in the far window. ".repeat(6))
	_tick()
	assert_true(_bar.is_busy("wren"))
	var first := _retry(due[0], 2.6)
	var second := _retry(due[1], 4.1)
	assert_false(_world.doc_view.is_open)
	assert_false(GameState.flags.has(SET_KEY))
	assert_false(GameState.flags.has(CREW_KEY))
	assert_true(_bar.visible and _bar.is_busy("wren"))
	assert_true(_done.is_empty())
	for i: int in 100:
		if _bar.has_continuation():
			break
		_tick()
	assert_true(_bar.has_continuation(), "the first page has ended")
	first = _retry(first, 0.6)
	assert_false(_world.doc_view.is_open)
	_finish_reading()
	assert_eq(_done, ["wren"])
	_retry(first, 0.6)
	assert_true(_world.doc_view.is_open)
	assert_true(GameState.flags.has(SET_KEY))
	assert_eq(_world.doc_view._title.text, str(Treasures.set_doc("rime")["title"]))
	assert_false(GameState.flags.has(CREW_KEY))
	_world.doc_view.close_doc()
	_retry(second, 0.6)
	assert_true(_world.doc_view.is_open)
	assert_true(GameState.flags.has(CREW_KEY))
	assert_eq(_world.doc_view._title.text, str(CrewFinds.letter("rime")["title"]))


func test_a_line_owed_during_a_crew_letter_plays_once_after_closing() -> void:
	var due: Array[Tween] = await _resume([CrewFinds.new()])
	if due.is_empty():
		return
	_retry(due[0], 4.1)
	assert_true(_world.doc_view.is_open)
	assert_true(get_tree().paused)
	_world.wren.speak("The path is clear.")
	_tick()  # even an explicit tick must respect the modal
	assert_eq(_world.wren.queued(), 1)
	assert_eq(_bar.starts_total, 0)
	assert_true(_world.doc_view.is_open)
	assert_true(_done.is_empty())
	_world.doc_view.close_doc()
	_finish_reading()
	assert_eq(_done, ["wren"])
	assert_eq(_bar.starts_total, 1)
	assert_eq(_bar.shown_log.size(), 1)
	assert_eq(_world.wren.queued(), 0)


func test_warning_chat_and_unsent_radio_each_keep_the_letter_owed() -> void:
	var main := Treasures.new()
	var due: Array[Tween] = await _resume([main])
	if due.is_empty():
		return
	_bar.queue_toast("The crew needs help.", "warn")
	var next := _retry(due[0], 2.6)
	assert_false(_world.doc_view.is_open)
	_finish_reading()
	assert_eq(_done, ["toast:warn"])
	Subtitles.chat_up = true
	next = _retry(next, 0.6)
	assert_false(_world.doc_view.is_open)
	Subtitles.chat_up = false
	var chat := Banter.attach(_world)
	chat.playing = {"id": "aside"}
	assert_false(main._letter_turn(), "a bubble can be up without taking the radio")
	chat.playing = {}
	_world.wren.speak("On my way.")
	next = _retry(next, 0.6)
	assert_false(GameState.flags.has(SET_KEY))
	_finish_reading()
	_retry(next, 0.6)
	assert_eq(_done, ["toast:warn", "wren"])
	assert_true(_world.doc_view.is_open)
	assert_true(GameState.flags.has(SET_KEY))


func test_another_save_cannot_inherit_a_wait_for_its_reader() -> void:
	var main := Treasures.new()
	main.world = _world
	main.planet = "rime"
	_world.add_child(main)
	main._open_set_letter()
	assert_eq(_world.built.get_connections().size(), 1)
	GameState.flags = GameState.flags.duplicate(true)
	assert_true(_mount_reader().is_empty(), "the old host must not schedule a timer")
	assert_false(GameState.flags.has(SET_KEY))


func test_a_muted_queue_does_not_hold_up_a_letter() -> void:
	var due: Array[Tween] = await _resume([Treasures.new()])
	if due.is_empty():
		return
	Settings.subtitles_enabled = false
	_world.wren.speak("Still here.")
	_retry(due[0], 2.6)
	assert_true(_world.doc_view.is_open)
	assert_eq(_world.wren.queued(), 1)
