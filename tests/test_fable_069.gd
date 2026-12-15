extends GutTest
## F069. Juno's lesson graph and out-of-order unlocks (tools/fable/f069/lesson_sim.gd; docs/fable/F069.md).

const Sim := preload("res://tools/fable/f069/lesson_sim.gd")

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


func test_probe_graph() -> void:
	var g: Dictionary = s.derive_graph()
	print("[f069] %d chooser calls, lessons: %s" % [g.states, str(g.lessons)])
	for a: String in g.lessons:
		print("[f069]   %s  needs heard %s  needs facts %s  goes before %s" % [a, str((g.needs[a] as Dictionary).keys()), str(g.needs_fact[a]), str((g.before.get(a, {}) as Dictionary).keys())])
	pass_test("probe")


func test_probe_all_at_once() -> void:
	for f: String in Sim.FACTS:
		s.set_fact(f)
	s.run(600.0)
	print("[f069] all at once: spoken %s at %s, max waiting %d, repeats %d, still owed '%s'" % [str(s.spoken), str(s.spoken_at), s.max_waiting, s.repeats, s.pick()])
	print("[f069] pace: max %d starts per %.0f s" % [Subtitles.PACE_MAX, Subtitles.PACE_WINDOW_S])
	pass_test("probe")
