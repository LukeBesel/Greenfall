extends GutTest
## C282 (docs/claude2/C281.md): ownership of stacked bales after Lumi manually moves one.
## Harness: tools/claude2/c281/stack_race.gd (extends F041's tests/fixtures/f041/bale_race.gd).
## Three crew bales stacked on one spot (11, 13, 17) and one of Lumi's (7) on another. After every
## op each bale is held exactly once or paid exactly once, live and in a save; at the end all four
## are sold at a fair price. Production code throughout; forced state (the starting tower), not play.

const StackRace := preload("res://tools/claude2/c281/stack_race.gd")

var _saved: Array


func before_each() -> void:
	_saved = [GameState.stats, GameState.upgrades, GameState.currencies, GameState.flags, GameState._income_log,
		SphereCrew.active, JunkCube.planet_radius]
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	GameState.upgrades = {"baler": 1}


func after_each() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	GameState.currencies = _saved[2]
	GameState.flags = _saved[3]
	GameState._income_log = _saved[4]
	SphereCrew.active = _saved[5]
	JunkCube.planet_radius = _saved[6]


func _report(failures: Array[String], runs: int) -> void:
	failures.sort_custom(func(a: String, b: String) -> bool: return a.length() < b.length())
	assert_eq(failures.size(), 0, "%d of %d traces broke the ledger; shortest first:\n%s" % [
		failures.size(), runs, "\n".join(failures.slice(0, 8))])


## The fixture itself: four bales, each held once, a save holds four, and the tower is three high.
func test_start_state_is_a_three_high_tower_and_one_loose_bale() -> void:
	var w: RefCounted = StackRace.new(self)
	assert_eq(w.audit(), "")
	assert_eq((w._tower() as Array).size(), 3, "three crew cubes on one spot")
	assert_eq(w.crew.bales.size(), 3)
	assert_eq(w.saved_count(w.snapshot()), 4)
	w.close()


## Named stories, each one step of what a player does with a pile.
const STORIES := {
	"lift one off the pile, carry it to the scale": "LWTS",
	"lift one, put it back on the tower, haulers take the lot": "LQTSAS",
	"lift one, put it down at the other spot": "LKPTSA",
	"lift two, put both back on the tower": "LLQQTSA",
	"carry own bale onto the crew tower": "KLKQTSA",
	"crew driver takes the bottom while Lumi holds the top": "FLHGS",
	"driver sent, Lumi moves its bale onto the tower": "FLQTSA",
	"tower topples after Lumi lifts one": "LNSQTSA",
	"save with a bale mid-drop on the tower": "LQRTS",
	"save after topple and before the next sync": "LNRS",
	"walk away and back with Lumi's bale on the tower": "KLKQTXSXSA",
	"driver loads, Lumi restacks, driver unloads": "FHLQTSAU",
}


func test_named_stories(story: String = use_parameters(STORIES.keys())) -> void:
	var trace: String = STORIES[story]
	var bad: String = StackRace.run2(self, trace)
	assert_eq(bad, "", "%s (%s)" % [story, trace])


## Every order of: lift, put on the tower, the driver's pickup, a settle, a sync and a save.
func test_every_order_of_lift_restack_pickup_settle_sync_save() -> void:
	var traces := _perms("LQHGSR")
	var failures: Array[String] = []
	var t0 := Time.get_ticks_msec()
	for tr: String in traces:
		var bad: String = StackRace.run2(self, "F" + tr)
		if bad != "":
			failures.append("F%s: %s" % [tr, bad])
	gut.p("C282 exhaustive: %d orders (F + every permutation of LQHGSR) in %d ms" % [traces.size(), Time.get_ticks_msec() - t0])
	_report(failures, traces.size())


## Seeded long traces over every op, including walking between spots, toppling and Continue.
func test_seeded_traces_over_every_op() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("C282_SEED")) if OS.has_environment("C282_SEED") else 282
	var runs := int(OS.get_environment("C282_RUNS")) if OS.has_environment("C282_RUNS") else 600
	var failures: Array[String] = []
	var t0 := Time.get_ticks_msec()
	for n: int in runs:
		var trace := ""
		for k: int in rng.randi_range(4, 14):
			trace += StackRace.OPS2[rng.randi() % StackRace.OPS2.length()]
		var bad: String = StackRace.run2(self, trace)
		if bad != "":
			failures.append("%s: %s" % [trace, bad])
	gut.p("C282 seeded: %d traces (seed %d) in %d ms" % [runs, rng.seed, Time.get_ticks_msec() - t0])
	_report(failures, runs)


func _perms(ops: String) -> PackedStringArray:
	if ops.length() <= 1:
		return PackedStringArray([ops])
	var out: PackedStringArray = []
	for i: int in ops.length():
		for rest: String in _perms(ops.substr(0, i) + ops.substr(i + 1)):
			out.append(ops[i] + rest)
	return out
