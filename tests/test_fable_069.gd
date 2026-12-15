extends GutTest
## F069. Juno's lesson graph and out-of-order unlocks (tools/fable/f069/lesson_sim.gd; docs/fable/F069.md).

const Sim := preload("res://tools/fable/f069/lesson_sim.gd")
const ORDER: Array[String] = ["hello", "hex3/scoopie", "signal", "scan", "hex10/haul", "bench2/robot", "earn", "hex3"]

var _saved: Dictionary
var _planet: String
var _subtitles: bool
var _bar: Subtitles
var _found: bool
var s: RefCounted


func before_each() -> void:
	_saved = GameState.to_dict()
	_planet = PlanetCfg.current
	_subtitles = Settings.subtitles_enabled
	_bar = Subtitles.current
	_found = Glim.is_found()
	s = Sim.new()
	var holder := Node3D.new()
	add_child_autofree(holder)
	s.setup(holder)


func after_each() -> void:
	GameState.from_dict(_saved)
	Glim.set_found(_found)
	PlanetCfg.current = _planet
	Settings.subtitles_enabled = _subtitles
	Subtitles.current = _bar


func test_the_graph_derived_from_the_chooser_is_one_ordered_chain() -> void:
	var g: Dictionary = s.derive_graph()
	print("[f069] %d chooser calls, lessons: %s" % [g.states, str(g.lessons)])
	for a: String in g.lessons:
		print("[f069]   %s | needs heard %s | needs %s | goes before %s" % [a, str((g.needs[a] as Dictionary).keys()), str(g.needs_fact[a]), str((g.before.get(a, {}) as Dictionary).keys())])
	var want := ORDER.duplicate()
	want.sort()
	assert_eq(g.lessons, want, "the lessons the chooser can give")
	assert_eq((g.needs["scan"] as Dictionary).keys(), ["hello"], "the scanner controls wait for Juno's hello")
	for a: String in g.lessons:
		if a != "scan":
			assert_eq((g.needs[a] as Dictionary).size(), 0, a + " needs no earlier lesson")
		for b: String in (g.before.get(a, {}) as Dictionary):
			assert_lt(ORDER.find(a), ORDER.find(b), "%s is given before %s" % [a, b])
			assert_false((g.before.get(b, {}) as Dictionary).has(a), "never the other way round")


func test_everything_unlocked_at_once_drains_one_lesson_at_a_time() -> void:
	for f: String in Sim.FACTS:
		s.set_fact(f)
	s.set_fact("card", "scoopie")
	s.run(120.0)
	print("[f069] all at once: %s at %s" % [str(s.spoken), str(s.spoken_at)])
	assert_eq(s.spoken, ["hello", "hex3/scoopie", "signal", "scan", "hex3"] as Array[String], "the card's own line comes last")
	for i: int in range(1, s.spoken_at.size()):
		assert_gte(s.spoken_at[i] - s.spoken_at[i - 1], 11.0, "a full gap before '%s'" % s.spoken[i])
	assert_eq(s.queued_behind, 0, "no lesson waits behind another line")
	assert_eq(s.pick(), "", "nothing is left owing")


## Out-of-order unlocks with the radio, open screens and Continue in between.
func test_random_unlock_orders_and_interruptions_leave_no_backlog() -> void:
	var rng := RandomNumberGenerator.new()
	var runs := 300
	var worst_gap := 1.0e9
	var most := 0
	var total := 0
	for run: int in runs:
		rng.seed = 6900 + run
		before_each_again()
		var todo: Array = Sim.FACTS.duplicate() + ["card:scoopie", "card:driver", "card:bay", "card:short", "card:plain"]
		while not todo.is_empty():
			var pick: String = todo.pop_at(rng.randi_range(0, todo.size() - 1))
			if pick.begins_with("card:"):
				s.set_fact("card", pick.trim_prefix("card:"))
			else:
				s.set_fact(pick)
			match rng.randi_range(0, 5):
				0:
					s.radio()
				1:
					s.world.modal = true
					s.run(rng.randf_range(3.0, 20.0))
					s.world.modal = false
				2:
					s.do_continue()
			s.run(rng.randf_range(0.4, 30.0))
		s.set_fact("card", "plain")
		s.run(90.0)
		assert_eq(s.repeats, 0, "run %d: no lesson twice" % run)
		assert_eq(s.queued_behind, 0, "run %d: no lesson queued behind another line" % run)
		assert_eq(s.pick(), "", "run %d: nothing left owing after a quiet minute and a half" % run)
		assert_true(s.spoken.has("hello") and s.spoken.has("scan") and s.spoken.has("signal"), "run %d: the three standing lessons were given: %s" % [run, str(s.spoken)])
		assert_lt(s.spoken.find("hello"), s.spoken.find("scan"), "run %d: hello before the scanner controls" % run)
		most = maxi(most, s.max_waiting)
		total += s.spoken.size()
		worst_gap = minf(worst_gap, s.min_gap)
	assert_gte(worst_gap, 11.0, "a full gap between two lessons of one session")
	print("[f069] %d runs: %d lessons spoken, shortest gap between two in one session %.1f s, most lines waiting in the bar %d" % [runs, total, worst_gap, most])
	assert_lte(most, 1, "at most the radio's one line waits")


func before_each_again() -> void:
	after_each()
	before_each()


## An offer that goes away before Juno gets a turn is not spoken late.
func test_an_expired_offer_is_dropped_not_queued() -> void:
	s.set_fact("juno")
	s.set_fact("cleanup")
	s.run(3.0)  # hello
	s.set_fact("card", "scoopie")
	s.run(4.0)  # inside the gap after hello: the offer cannot be spoken yet
	s.set_fact("card", "plain")
	s.run(60.0)
	assert_false(s.spoken.has("hex3/scoopie"), "the hire offer ended before its turn: " + str(s.spoken))
	assert_true(s.spoken.has("scan"))


## FINDING: a lesson is saved as heard when it is queued. A Continue in the seconds it is on the bar
## loses it for good. The controls it taught are then on no card.
func test_a_lesson_cut_off_by_continue_is_never_offered_again() -> void:
	var lost: Array[String] = []
	for case: Array in [["hello", {}], ["scan", {"cleanup": true}], ["signal", {"cleanup": true, "lamp": true}]]:
		before_each_again()
		s.set_fact("juno")
		for f: String in (case[1] as Dictionary):
			s.set_fact(f)
		var guard := 0
		while not s.spoken.has(case[0]) and guard < 400:
			s.step()
			guard += 1
		assert_true(s.spoken.has(case[0]), "%s is given" % case[0])
		s.step()
		var on_screen: float = s.shown_s.get(case[0], 0.0)
		s.do_continue()
		s.run(120.0)
		if s.spoken.count(case[0]) == 1 and float(s.shown_s.get(case[0], 0.0)) <= on_screen:
			lost.append("%s (%.1f s on the bar)" % [case[0], on_screen])
	print("[f069] cut off by Continue and never repeated: %s" % str(lost))
	assert_eq(lost.size(), 3, "all three standing lessons can be lost this way")
