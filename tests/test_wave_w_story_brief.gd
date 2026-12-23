extends GutTest
## WREN's first message (data/objectives.json "brief") has two lines. The film marked it as heard with
## the first of them (story/intro.gd _say), so a game closed between the two came back without the
## second for good. The last one marks it now. The same for the message said after a skipped film:
## tests/test_guide_clarity.gd.


class World extends Node:
	var wren: Wren


## The start of the goals without the film and without the pause before her first line.
class Card extends Objectives:
	func _ready() -> void:
		set_process(false)

	func _brief_after(_delay: float, heard := 0) -> void:
		_play_brief(heard)


var _flags: Dictionary
var _stats: Dictionary
var _bar: Subtitles
var _heard: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_bar = Subtitles.current
	GameState.flags = {"intro_done": true}
	GameState.stats = {}
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	Subtitles.current = bar


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	Subtitles.current = _bar


## Save, quit, Continue: only what is in the save comes back. Then time passes, and she says what waits.
func _continue() -> Card:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	_heard = []
	Subtitles.current.clear()
	var w := World.new()
	add_child_autofree(w)
	w.wren = Wren.new()
	w.add_child(w.wren)
	w.wren.set_process(false)
	w.wren.line_out.connect(func(text: String, _st: int) -> void: _heard.append(text))
	var card := Card.new()
	card.world = w
	card.brief_lines = Intro.brief_lines()
	w.add_child(card)
	if GameState.flags.get("onboard_brief", false):  # as in Objectives._ready
		card._reveal()
	else:
		card._brief_after(2.0)
	for i: int in 6:
		w.wren._process(60.0)
	return card


func test_a_game_closed_in_the_film_after_her_first_line_still_gets_the_second() -> void:
	var film: Intro = autofree(Intro.new())
	film._say("brief_0")
	assert_eq(film.brief_spoken, 1)
	assert_false(GameState.flags.get("onboard_brief", false), "one line is not all of it")
	var card := _continue()
	assert_eq(_heard.size(), card.brief_lines.size(), "after Continue she says her message")
	assert_true(not _heard.is_empty() and "[glitch]" in _heard.back(), "to its broken end: %s" % str(_heard))
	assert_true(card.revealed, "and the goals start")
	card = _continue()
	assert_eq(_heard, [] as Array[String], "once said, never again")
	assert_true(card.revealed, "the goals are there at once")


func test_a_message_heard_in_the_film_is_not_said_again() -> void:
	var film: Intro = autofree(Intro.new())
	for i: int in Intro.brief_lines().size():
		film._say("brief_%d" % i)
	var card := _continue()
	assert_eq(_heard, [] as Array[String])
	assert_true(card.revealed)
