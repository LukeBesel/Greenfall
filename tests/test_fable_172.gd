extends GutTest
## [F172] Ferry finds, a USB clue, the player's pin and the clued CD in every order, with Continue
## at every point, on seven fresh and older flag sets (tools/fable/f172/reward_replay.gd).

const Replay := preload("res://tools/fable/f172/reward_replay.gd")
const SignalRig := preload("res://systems/fable/f172/signal_rig.gd")

var r: Replay


func before_each() -> void:
	r = Replay.new()
	r.open()


func after_each() -> void:
	r.close()


func test_the_game_has_a_clued_cd_to_use() -> void:
	assert_ne(r.song, "", "a Verdance treasure CD")
	assert_false(Tunes.is_found(r.song))
	assert_false(Codex.entry("relics:lenses").is_empty())


func test_every_order_with_continue_at_every_point() -> void:
	r.run_all()
	assert_eq(r.sequences, 7 * 720 * 8)
	var kinds: Dictionary = {}
	for f: String in r.faults:
		var what := f.get_slice(": ", 1)
		var start := f.get_slice(" | ", 0)
		var key := "%s / %s" % [start, what]
		kinds[key] = int(kinds.get(key, 0)) + 1
	for key: String in kinds:
		gut.p("F172 %5d  %s" % [kinds[key], key])
	gut.p("F172 sequences %d, checks %d, faults %d" % [r.sequences, r.steps, r.faults.size()])
	assert_eq(r.faults.size(), 0, "first: %s" % ("" if r.faults.is_empty() else r.faults[0]))


func test_the_fare_pays_once_from_a_save_made_before_and_after() -> void:
	assert_true(Replay.Ferry.reward("fare"))
	var after := JSON.stringify(GameState.flags)
	assert_false(Replay.Ferry.reward("fare"))
	GameState.flags = JSON.parse_string(after)
	assert_false(Replay.Ferry.reward("fare"), "Continue from the save made after the find")
	assert_almost_eq(GameState.get_currency("parts").to_float(), 30.0, 0.001)


## The checks are not blind: a save that loses its Codex list after the fare pays it again, and
## the replay's own rule reports that as a fault.
func test_the_checks_catch_a_second_payment() -> void:
	assert_true(Replay.Ferry.reward("fare"))
	GameState.flags.erase("codex")
	assert_true(Replay.Ferry.reward("fare"), "the grant key and the Parts live in the same save")
	r.check(["fare"], "bite")
	assert_eq(r.faults.size(), 1)
	assert_string_contains(r.faults[0], "60 Parts, expected 30")


## A rare part signal running through the finds, with the whole save reloaded at every point.
func test_a_running_signal_and_the_finds_in_every_order() -> void:
	var rig := SignalRig.new()
	rig.open(self)
	rig.run_all()
	var faults := rig.faults.duplicate()
	var n := rig.sequences
	var checks := rig.checks
	rig.close()
	gut.p("F172 signal sequences %d, checks %d, faults %d" % [n, checks, faults.size()])
	for i: int in mini(5, faults.size()):
		gut.p("F172 " + faults[i])
	assert_eq(n, 3 * 60 * 7)
	assert_eq(faults.size(), 0)
