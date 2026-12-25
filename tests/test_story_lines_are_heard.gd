extends GutTest
## WREN speaks a step's line on a planet's route only if the step has "radio": true, because Juno is
## repaired by then and explains the ordinary steps (Objectives._narrate). Without the mark the line is
## written and translated and nobody hears it: 131 lines on three planets were silent that way.
## Lucas: WREN is silent on every new planet until its signal tower stands.

const PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]


class World extends Node:
	var wren: Wren
	var patch: Patch
	func any_modal_open() -> bool:
		return false


class Juno extends GlimDirector:
	func _ready() -> void:
		set_process(false)


var _flags: Dictionary
var _stats: Dictionary
var _planet: String


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_planet = PlanetCfg.current
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	PlanetCfg.current = _planet
	Subtitles.race_holds = false


## A Continue on `planet`, in the middle of its story, from a save that never heard any of these lines.
func _session(planet: String, tower: int) -> Array:
	PlanetCfg.current = planet
	GameState.flags = {"signal_tower": tower, "glim_repaired": true, "wren_briefed": true}
	var w := World.new()
	add_child_autofree(w)
	var juno := Juno.new()
	juno.name = "GlimDirector"
	w.add_child(juno)
	var wren := Wren.new()
	wren.world = w
	w.add_child(wren)
	wren.set_process(false)
	w.wren = wren
	var ob: Objectives = autofree(Objectives.new())
	ob.world = w
	ob.chain = PlanetSteps.objectives([], planet)
	return [ob, wren]


## The places in the chain of the steps with a story of their own.
func _stories(ob: Objectives) -> Array:
	return range(ob.chain.size()).filter(func(i: int) -> bool: return ob.chain[i].has("trail") and bool(ob.chain[i].get("radio", false)))


func _texts(wren: Wren) -> Array:
	return wren._queue.map(func(l: Dictionary) -> String: return str(l["text"]))


func test_no_story_line_is_silent_and_none_comes_before_the_tower() -> void:
	for planet: String in PLANETS:
		var juno: Dictionary = PlanetFiles.read(planet, "story.json").get("juno", {})
		var tower: bool = false
		var spoken: int = 0
		for step: Dictionary in PlanetFiles.read(planet, "route.json")["objectives"]:
			var id: String = str(step.get("id", ""))
			if not tower:
				assert_false(bool(step.get("radio", false)), "%s: %s comes before the tower stands" % [planet, id])
			elif step.has("trail") and not (step.get("lines", []) as Array).is_empty():
				assert_true(bool(step.get("radio", false)) or juno.has(id), "%s: %s" % [planet, id])
				spoken += int(bool(step.get("radio", false)))
			tower = tower or id == "tower"
		assert_gt(spoken, 5, "%s has its story steps" % planet)


func test_without_a_tower_he_says_nothing_whatever_the_step() -> void:
	for planet: String in PLANETS:
		var s: Array = _session(planet, 0)
		for i: int in s[0].chain.size():
			s[0].step = i
			s[0]._narrate()
		assert_eq(_texts(s[1]), [], planet)


func test_an_older_save_hears_the_step_it_stands_on_and_none_before_it() -> void:
	for planet: String in PLANETS:
		var s: Array = _session(planet, 1)
		var at: Array = _stories(s[0])
		s[0].step = at[at.size() / 2]
		for k: int in 5:
			s[0]._narrate()
		assert_eq(_texts(s[1]), [tr(str(s[0].chain[s[0].step]["lines"][0]))], planet)


func test_a_line_whose_step_is_over_is_dropped_and_a_race_holds_the_rest() -> void:
	for planet: String in PLANETS:
		var s: Array = _session(planet, 1)
		var wren: Wren = s[1]
		var heard: Array = []
		wren.line_out.connect(func(text: String, _stage: int) -> void: heard.append(text))
		Subtitles.race_holds = true
		var at: Array = _stories(s[0]).slice(0, 4)
		for i: int in at:  # four steps done while a race is on
			s[0].step = i
			s[0]._narrate()
			wren._process(60.0)
		assert_eq(heard, [], "%s: nothing in a race" % planet)
		Subtitles.race_holds = false
		for k: int in 6:
			wren._process(60.0)
		assert_eq(heard, [tr(str(s[0].chain[at[-1]]["lines"][0]))], "%s: only the step he is on" % planet)
