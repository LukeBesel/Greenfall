extends GutTest
## The opening watched again while the first CD plays for the first time: The Fall of LM-1 plays on
## to the landing. The CD's song was a "moment" (it plays once to its end); the player took the
## film's song for that end and faded it out after a few seconds, for the rest of the film.

const Director := preload("res://audio/tunes_director.gd")

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	Audio._duck_until_us = 0  # no spoken line left over from an earlier test (a song waits for lines)
	Audio._duck = 0.0
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {"songs": {"found": ["sunbaked"], "first_cd": true}}
	Tunes.file_override = {}
	for s: Dictionary in Tunes.songs():
		Tunes.file_override[str(s["id"])] = true


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	Tunes.file_override = {}


func test_the_film_watched_again_over_the_first_cd_keeps_its_song() -> void:
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	assert_true(d.play_now("sunbaked"))
	d.tick(1.0)
	assert_eq(d.current(), "sunbaked", "the first CD plays")
	d.intro_start()
	for i: int in 6:
		d.tick(1.0)
		assert_true(Tunes.has_moment(d.current(), "intro"), "the film's song plays %d s in" % (i + 1))
	d.intro_land(1.0)
	d.tick(2.0)
	assert_eq(d.current(), "", "and fades at the landing")
	d.set_context("none")
