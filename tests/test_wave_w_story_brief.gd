extends GutTest
## WREN's first message after the crash (data/objectives.json "brief") was saved as heard before it
## was said: the moment its lines were queued, and in the film at the first of the two. The lines
## wait behind any open screen, so a game closed there came back without them for good. The save
## learns it with the last line now (story/objectives.gd _brief_over, story/intro.gd _say).


class World extends Node:
	var wren: Wren
	var patch: Node3D
	var intro: Node
	var modal := false
	func any_modal_open() -> bool:
		return modal


## The real start of the objectives, without the pause before her first line.
class Card extends Objectives:
	func _brief_after(_delay: float, heard := 0) -> void:
		_play_brief(heard)


var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _bar: Subtitles
var _heard: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_world = GameState.world
	_bar = Subtitles.current
	GameState.flags = {"intro_done": true}
	GameState.stats = {}
	GameState.world = {}
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	Subtitles.current = bar


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	Subtitles.current = _bar


## A game as it stands after the film was skipped, or after Continue.
func _start(menu_open := false) -> Card:
	_heard = []
	Subtitles.current.clear()
	var w := World.new()
	w.modal = menu_open
	add_child_autofree(w)
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	w.wren.set_process(false)
	w.wren.line_out.connect(func(text: String, _st: int) -> void: _heard.append(text))
	var card := Card.new()
	card.world = w
	w.add_child(card)
	card.set_process(false)
	return card


## Time passes: she says what is waiting, one line after the other.
func _wait(card: Card) -> void:
	for i: int in 6:
		(card.world as World).wren._process(60.0)


## Save, quit, Continue: only what is in the save comes back.
func _continue() -> Card:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	return _start()


func _assert_told_once_more() -> void:
	var card := _continue()
	_wait(card)
	assert_eq(_heard.size(), card.brief_lines.size(), "after Continue she says her message")
	assert_true(not _heard.is_empty() and "[glitch]" in _heard.back(), "to its broken end: %s" % str(_heard))
	assert_true(card.revealed, "and the goals start")
	card = _continue()
	_wait(card)
	assert_eq(_heard, [] as Array[String], "once said, never again")
	assert_true(card.revealed, "the goals are there at once")


func test_a_game_closed_from_the_menu_before_she_spoke_still_gets_the_message() -> void:
	var card := _start(true)
	_wait(card)
	assert_eq(_heard, [] as Array[String], "the pause menu holds her back")
	_assert_told_once_more()


func test_a_game_closed_between_her_two_lines_still_gets_the_second() -> void:
	var card := _start()
	(card.world as World).wren._process(0.1)
	assert_eq(_heard.size(), 1, "only the first line was said")
	_assert_told_once_more()


func test_a_game_closed_in_the_film_after_her_first_line_still_gets_the_second() -> void:
	var film: Intro = autofree(Intro.new())
	film._say("brief_0")
	assert_eq(film.brief_spoken, 1)
	_assert_told_once_more()


func test_a_message_heard_in_the_film_is_not_said_again() -> void:
	var film: Intro = autofree(Intro.new())
	for i: int in Intro.brief_lines().size():
		film._say("brief_%d" % i)
	var card := _continue()
	_wait(card)
	assert_eq(_heard, [] as Array[String])
	assert_true(card.revealed)


## The goals come after 30 s even while a menu is open. Her message still waits, and counts once said.
func test_goals_that_came_first_do_not_use_up_the_message() -> void:
	var card := _start(true)
	card._reveal()
	assert_false(GameState.flags.get("onboard_brief", false), "not said yet")
	(card.world as World).modal = false
	_wait(card)
	assert_eq(_heard.size(), card.brief_lines.size())
	assert_true(GameState.flags.get("onboard_brief", false), "said now")
