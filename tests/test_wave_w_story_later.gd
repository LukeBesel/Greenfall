extends GutTest
## On the later planets a document opens by itself 3 s after its notice, and on Ochre a short notice
## follows the first radio lines (systems/homeward_director.gd). Both looked at the screen once: with the
## map or one of Juno's pages open at that moment they never came, though they were saved as given. They
## ask again now until the screen is free.
## The document's 3 s only run with a window (_doc_beat), so its test starts where they end.

const NOTICE := "a notice of this test"


class World extends Node:
	var doc_view: DocumentView
	var objectives: Objectives
	var launching := false
	var screen := false
	func any_modal_open() -> bool:
		return screen or doc_view.is_open


class Job extends Objectives:
	var job := "ochre_depot"
	func current() -> Dictionary:
		return {"id": job}


var _keep: Array
var _seen: Array[String] = []


func before_each() -> void:
	_keep = [GameState.flags, GameState.stats, CradleMode.profile.duplicate(true), CradleMode.persist, Subtitles.current]
	GameState.flags = {}
	GameState.stats = {}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	_seen = []
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	get_tree().paused = false
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	CradleMode.profile = _keep[2]
	CradleMode.persist = _keep[3]
	Subtitles.current = _keep[4]


func _on_toast(text: String, _kind: String) -> void:
	if text == NOTICE:
		_seen.append(text)


## Lumi on Ochre, at the first job there.
func _director() -> HomewardDirector:
	var w := World.new()
	add_child_autofree(w)
	w.doc_view = DocumentView.new()
	w.add_child(w.doc_view)
	w.objectives = autofree(Job.new())
	var d := HomewardDirector.new()
	d.name = "HomewardDirector"
	d.world = w
	w.add_child(d)
	d.set_process(false)
	return d


## Real time, also while a document holds the game.
func _until(cond: Callable, s: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(s * 1000.0)
	while not bool(cond.call()):
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


func _let_time_pass(s: float) -> void:
	await _until(func() -> bool: return false, s)


## The radio lines are over and the notice's turn has come.
func _turn_of_the_notice(d: HomewardDirector) -> void:
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	Subtitles.current = bar
	bar.line_done.connect(d._arrival_line_done)
	d._arrival_notice = NOTICE
	bar.line_done.emit("glim")


func test_the_document_opens_once_the_page_is_closed() -> void:
	var d := _director()
	var w: World = d.world
	assert_eq(d._pid(), "ochre")
	assert_true(d.has_method("_when_quiet"), "it asks more than once")
	if not d.has_method("_when_quiet"):
		return
	var doc: Dictionary = Homeward.cfg()["docs"]["ochre_restored"]
	w.screen = true
	d._opening_letter = true
	d.call("_when_quiet", Callable(d, "_open_letter").bind(doc))
	await _let_time_pass(1.2)
	assert_false(w.doc_view.is_open, "not over a page")
	assert_true(d._opening_letter, "still to come: the radio line after it waits")
	w.screen = false
	assert_true(await _until(func() -> bool: return w.doc_view.is_open, 10.0), "it opens once the page is closed")
	assert_false(d._opening_letter)
	w.doc_view.close_doc()
	await _let_time_pass(1.2)
	assert_false(w.doc_view.is_open, "and only once")


func test_the_notice_comes_once_the_page_is_closed() -> void:
	var d := _director()
	var w: World = d.world
	w.screen = true
	_turn_of_the_notice(d)
	await _let_time_pass(1.2)
	assert_eq(_seen.size(), 0, "not over a page")
	w.screen = false
	assert_true(await _until(func() -> bool: return not _seen.is_empty(), 10.0), "it comes once the page is closed")
	await _let_time_pass(1.2)
	assert_eq(_seen.size(), 1, "and only once")


func test_a_notice_whose_job_was_done_meanwhile_stays_away() -> void:
	var d := _director()
	var w: World = d.world
	w.screen = true
	_turn_of_the_notice(d)
	(w.objectives as Job).job = "hub_fly_2"
	w.screen = false
	await _let_time_pass(1.2)
	assert_eq(_seen.size(), 0)
	assert_eq(d._arrival_notice, "", "and it is not kept for later")
