extends GutTest
## F134: first-CD discovery under overlapping lines, menus and songs. Report: docs/fable/F134.md.

const Replay := preload("res://systems/fable/f134/first_cd_replay.gd")
const Director := preload("res://audio/tunes_director.gd")

var _flags: Dictionary
var _stats: Dictionary
var _real: Node
var deck: Node


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}
	Audio._duck = 0.0
	Audio._duck_until_us = 0
	# Tunes.director() looks the deck up under Audio by name: stand ours in for the test.
	_real = Audio.get_node_or_null("TunesDirector")
	if _real:
		Audio.remove_child(_real)
	deck = Director.new()
	deck.manual = true
	deck.name = "TunesDirector"
	Audio.add_child(deck)


func after_each() -> void:
	get_tree().paused = false
	Audio.hold_world(Replay.OWNER, false)
	Audio.unhush_music(Replay.OWNER)
	Audio._duck = 0.0
	Audio._sync_world_pause()
	Audio.remove_child(deck)
	deck.free()
	if _real:
		Audio.add_child(_real)
	GameState.flags = _flags
	GameState.stats = _stats


func _fresh() -> RefCounted:
	GameState.flags = {}
	GameState.stats = {}
	deck.set_context("none")
	deck.radio = ""
	deck.recent.clear()
	for i: int in deck._slot.size():
		deck._clear_slot(i)
	return Replay.new(deck)


func test_the_first_cd_exists_in_this_build() -> void:
	assert_ne(Tunes.first_cd_id(), "", "the first CD's song has a file")


func test_plain_discovery_plays_and_says_so() -> void:
	var r: RefCounted = _fresh()
	assert_string_starts_with(r.run(1, 0), "P2 ", "the harness can fail: no discovery, no play")
	r = _fresh()
	deck.set_context("play")
	assert_true(Tunes.find_first_cd())
	deck.tick(0.25)
	assert_true(r.audible())
	assert_true(r.says_playing())


func _sweep(ignore: Array[String], proposed: bool = false) -> Dictionary:
	var faults := {}
	var cover := {}
	var runs := 600
	for sd: int in runs:
		var r: RefCounted = _fresh()
		r.ignore = ignore
		r.proposed = proposed
		var fault: String = r.run(13400 + sd)
		r.clear()
		for k: String in r.seen:
			cover[k] = int(cover.get(k, 0)) + int(r.seen[k])
		if fault != "":
			var kind := fault.substr(0, 3).strip_edges()
			if not faults.has(kind):
				faults[kind] = "seed %d: %s" % [13400 + sd, fault]
			faults[kind + "#"] = int(faults.get(kind + "#", 0)) + 1
	gut.p("%d timelines, switches used: %s" % [runs, str(cover)])
	for k: String in faults:
		gut.p("  %s %s" % [k, str(faults[k])])
	return faults


func test_overlap_timelines_today() -> void:
	var faults := _sweep([])
	gut.p("kinds found: %s" % str(faults.keys()))
	assert_true(faults.has("T1h"), "today: the card still says playing now under a story pause")
	assert_true(faults.has("T1m"), "today: and under the pause menu")
	assert_eq(faults.size(), 4, "and nothing else")


func test_nothing_else_breaks_once_the_held_card_is_set_aside() -> void:
	var faults := _sweep(["T1h", "T1m"])
	assert_eq(faults.size(), 0, "no timeline breaks O1, T1x, T2, P1 or P2")


## The proposed headline rule (one extra condition) is truthful in every timeline.
func test_proposed_headline_rule_is_truthful_everywhere() -> void:
	var faults := _sweep([], true)
	assert_eq(faults.size(), 0, "no timeline breaks any check with the proposed rule")
