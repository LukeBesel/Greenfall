extends GutTest
## The reading of the lines (planet/planets/rime/tales/lake.gd, card step rime_lake_4): a round ends when its
## right line is cut all the way, in whatever order that was done, and a save where it did not end goes on by itself.
## The rest of the chapter is held by tests/test_rime_lake.gd.

const Lake := preload("res://planet/planets/rime/tales/lake.gd")
const Lines := preload("res://planet/planets/rime/tales/lake_lines.gd")
const STEP: String = "rime_lake_4"
const FINE_M: float = 0.06  # one tick at skating speed

var lake: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


## The chapter at the reading, `counted` of the card's pieces done; the state as a save gives it back.
func _open(state: Dictionary = {}, counted: int = 0) -> void:
	for s: String in Lake.STEPS:
		if s == STEP:
			break
		GameState.stats[s] = Lake.target_of(s)
	GameState.stats[STEP] = counted
	lake = Lake.new()
	lake.state = JSON.parse_string(JSON.stringify(state))
	lake.set_process(false)
	add_child_autofree(lake)
	lake.set_process(false)
	lake.trail = "lake"
	lake.keep()
	lake._wake()


func _key(r: int) -> String:
	return "read_%d:%d" % [r + 1, int(Lines.data()["rounds"][r]["right"])]


func _line(key: String) -> Lines.Line:
	return Lines.lines_of(key.get_slice(":", 0), Lake.ice_of_line(key))[int(key.get_slice(":", 1))]


func _whole(r: int) -> String:
	return "1".repeat(_line(_key(r)).done.size())


func _counted() -> int:
	return int(GameState.stats.get(STEP, 0))


## Tick by tick. The line said to be under him must be one that is still there (_physics_process looks it up).
func _skate(pts: PackedVector2Array, speed: float = 7.0) -> void:
	var lost: int = 0
	for i: int in range(1, pts.size()):
		if lake._now() != STEP:
			break
		lake.glide(str(Lake.ICE_OF[STEP]), pts[i - 1], pts[i], speed, pts[i - 1].distance_to(pts[i]) / speed)
		lost += int(lake._under != "" and not lake._lines.has(lake._under))
	assert_eq(lost, 0, "the line under him is never one that is gone")


## He joins the right line 3 m after its start, skates it to its end, goes back to the start, where the card's
## marker stands, and pushes off from there along the same line.
func _skate_with_a_gap(r: int) -> void:
	assert_eq(int(lake.state["round"]), r, "set-up: round %d is open" % (r + 1))
	var l: Lines.Line = lake._lines[_key(r)]
	_skate(Lines.even(l.points.slice(6), FINE_M))
	assert_false(l.is_done(), "set-up: the first metres are missing")
	assert_eq(int(lake.state["round"]), r, "and so the round is still open")
	_skate(Lines.even(l.points.slice(0, 8), FINE_M))
	assert_true(l.is_done(), "set-up: now the right line is whole")


# --- Skating --------------------------------------------------------------------------------------------

func test_the_first_round_ends_when_its_right_line_is_whole() -> void:
	_open()
	_skate_with_a_gap(0)
	assert_eq(int(lake.state["round"]), 1, "the next round is open, and only that one")
	assert_true(lake._lines.has(_key(1)), "its lines are on the ice")


func test_the_second_round_ends_when_its_right_line_is_whole() -> void:
	_open({"on": true, "round": 1}, Lake.ROUND_PIECES)
	_skate_with_a_gap(1)
	assert_eq(int(lake.state["round"]), 2, "the next round is open, and only that one")
	assert_true(lake._lines.has(_key(2)), "its lines are on the ice")


func test_the_last_round_ends_the_step() -> void:
	_open({"on": true, "round": 2}, Lake.ROUND_PIECES * 2)
	_skate_with_a_gap(2)
	assert_eq(int(lake.state["round"]), 3)
	assert_eq(_counted(), Lake.target_of(STEP), "the card has all of its pieces")


# --- Saves ----------------------------------------------------------------------------------------------

func test_a_save_whose_round_did_not_end_goes_on_by_itself() -> void:
	for r: int in 2:
		_open({"on": true, "round": r, "cut": {_key(r): _whole(r)}}, (r + 1) * Lake.ROUND_PIECES - 1)
		for _again: int in 3:  # the chapter looks three times a second
			assert_eq(int(lake.state["round"]), r + 1, "one round further, not two")
			assert_eq(_counted(), (r + 1) * Lake.ROUND_PIECES)
			lake._catch_up()
		assert_false((lake.state["cut"] as Dictionary).has(_key(r)), "a whole line needs no bits")
		assert_true(lake._lines.has(_key(r)), "the right line stays on the ice")
		assert_true(lake._lines.has(_key(r + 1)), "the next round's lines are there")


func test_a_save_whose_last_round_did_not_end_goes_on_to_the_next_step() -> void:
	_open({"on": true, "round": 2, "cut": {_key(2): _whole(2)}}, Lake.target_of(STEP) - 1)
	assert_eq(int(lake.state["round"]), 3)
	assert_eq(_counted(), Lake.target_of(STEP))
	var next: String = Lake.STEPS[Lake.STEPS.find(STEP) + 1]
	assert_eq(lake._now(), next)
	assert_true(lake._lines.has(next + ":0"), "the next step's line is there")


## All of the right line but one stretch, and all that can be cut of a wrong one.
func test_a_save_in_the_middle_of_a_round_stays_in_it() -> void:
	var right: String = _key(1)
	var wrong: String = "read_2:%d" % ((int(right.get_slice(":", 1)) + 1) % 3)
	var part: String = ""
	for dead: int in _line(wrong).dead:
		part += str(1 - dead)
	_open({"on": true, "round": 1, "cut": {right: _whole(1).left(-1) + "0", wrong: part}}, Lake.ROUND_PIECES * 2 - 1)
	lake._catch_up()
	assert_eq(int(lake.state["round"]), 1, "nothing ends by loading")
	assert_eq(_counted(), Lake.ROUND_PIECES * 2 - 1)
	assert_eq((lake._lines[right] as Lines.Line).done.count(0), 1, "what was cut is still cut")
	assert_eq((lake._lines[wrong] as Lines.Line).bits(), part)
	_skate((lake._lines[right] as Lines.Line).points)
	assert_eq(int(lake.state["round"]), 2, "the last stretch ends it")
	assert_eq(_counted(), Lake.ROUND_PIECES * 2)
	assert_false(lake._lines.has(wrong), "the wrong ones are gone")
