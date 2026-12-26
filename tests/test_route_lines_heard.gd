extends GutTest
## Every line written for a step of a planet's route is spoken by somebody, once. WREN says the first line
## of a step with "radio": true (Objectives._narrate). Juno says the others, if data/planets/<id>/story.json
## has words for him under "juno" (systems/glim/glim_guide.gd); without them the step is silent, and so is
## a second line of WREN's. test_story_lines_are_heard.gd looks at the steps with a "trail" only.

const GuideVoice := preload("res://systems/glim/glim_guide.gd")
const PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]
const ALL: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]


class World extends Node3D:
	var wren: Wren
	var patch: Patch
	var fleet: Fleet
	var orbit: SliceOrbit
	var objectives: Objectives
	func any_modal_open() -> bool:
		return false


class Juno extends GlimDirector:
	func _ready() -> void:
		set_process(false)


## The card with its marker on a place, every bill paid.
class Card extends Objectives:
	func metal_available() -> bool:
		return false
	func step_target(_def: Dictionary) -> Dictionary:
		return {"to": "place", "pos": Vector3(9, 3, 7)}
	func _step_price() -> Dictionary:
		return {}
	func situation_target() -> Array:
		return []


var _save: Dictionary
var _prev: Array


func before_each() -> void:
	_save = GameState.to_dict()
	_prev = [CradleMode.profile, CradleMode.persist, PlanetCfg.current, Subtitles.current, Objectives.quiet_until_ms, Settings.subtitles_enabled]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Subtitles.current = null
	Settings.subtitles_enabled = true
	Objectives.quiet_until_ms = 0


func after_each() -> void:
	CradleMode.profile = _prev[0]
	CradleMode.persist = _prev[1]
	PlanetCfg.current = _prev[2]
	Subtitles.current = _prev[3]
	Objectives.quiet_until_ms = _prev[4]
	Settings.subtitles_enabled = _prev[5]
	GameState.from_dict(_save)


## The tower stands and Juno is repaired, as on every planet after the first.
func _card(planet: String) -> Card:
	PlanetCfg.current = planet
	for f: String in ["glim_repaired", "wren_briefed"]:
		GameState.flags[f] = true
	GameState.flags["signal_tower"] = 1
	var w := World.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	var juno := Juno.new()
	juno.name = "GlimDirector"
	w.add_child(juno)
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	var o: Card = autofree(Card.new())
	o.world = w
	o.revealed = true
	w.objectives = o
	o.chain = PlanetSteps.objectives(Economy.read_json("res://data/objectives.json")["objectives"], planet)
	return o


## What WREN is about to say on step `at` of the card.
func _wren_says(o: Card, at: int) -> Array:
	var wren: Wren = (o.world as World).wren
	wren._queue.clear()
	o.step = at
	o._narrate()
	return wren._queue.map(func(l: Dictionary) -> String: return str(l["text"]))


## What Juno says there by himself: "" when he would only read the card's title.
func _juno_says(o: Card, d: Dictionary) -> String:
	var step_def: Dictionary = d.duplicate()
	step_def.erase("needs_bench")  # the workbench is far enough along
	return str(GuideVoice.new()._automatic_task(step_def, o.step_target(step_def), o).get("text", ""))


func _own(d: Dictionary) -> Array:
	return d.get("lines", [])


func test_wren_says_the_line_of_every_radio_step() -> void:
	for planet: String in ALL:
		var o := _card(planet)
		var spoken: int = 0
		for i: int in o.chain.size():
			var d: Dictionary = o.chain[i]
			if not bool(d.get("radio", false)):
				continue
			if o.value_of(d) >= o.target_of(d):  # no disc can be asked for before the first one is found
				assert_eq(str(d.get("key", "")), "cds_found", "%s: %s is over before it starts" % [planet, d["id"]])
				continue
			assert_false(_own(d).is_empty(), "%s: %s has a line" % [planet, d["id"]])
			if _own(d).is_empty():
				continue
			assert_eq(_wren_says(o, i), [tr(str(_own(d)[0]))], "%s: %s" % [planet, d["id"]])
			assert_eq(_wren_says(o, i), [], "%s: %s is said once" % [planet, d["id"]])
			spoken += 1
		assert_gt(spoken, 1, planet)


func test_what_wren_leaves_out_juno_says() -> void:
	for planet: String in PLANETS:
		var o := _card(planet)
		var words: Dictionary = PlanetFiles.read(planet, "story.json").get("juno", {})
		var tower: bool = false
		for i: int in o.chain.size():
			var d: Dictionary = o.chain[i]
			var id: String = str(d["id"])
			if tower and not _own(d).is_empty():
				var juno: String = _juno_says(o, d)
				if not bool(d.get("radio", false)):
					assert_eq(_wren_says(o, i), [], "%s: %s is Juno's" % [planet, id])
					assert_true(words.has(id), "%s: nobody says the line of %s" % [planet, id])
					assert_eq(juno, Objectives.glyphs(tr(str(words.get(id, "")))), "%s: Juno says it at %s" % [planet, id])
				for k: int in range(1, _own(d).size()):
					assert_eq(juno, tr(str(_own(d)[k])), "%s: nobody says line %d of %s" % [planet, k + 1, id])
			tower = tower or id == "tower"
		assert_true(tower, planet)


func test_juno_never_repeats_what_wren_says() -> void:
	for planet: String in ALL:
		var o := _card(planet)
		for d: Dictionary in o.chain:
			if bool(d.get("radio", false)) and not _own(d).is_empty():
				assert_ne(_juno_says(o, d), tr(str(_own(d)[0])), "%s: %s" % [planet, d["id"]])


## The third islet: first WREN about the way there, then Juno about the roots, and after a Continue neither.
func test_the_two_lines_of_an_islet_come_one_after_the_other_and_once() -> void:
	var o := _card("tidewell")
	Glim.set_found()
	var at: int = o.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("tw_grove_3")
	var lines: Array = _own(o.chain[at])
	assert_eq(lines.size(), 2)
	var bar := Subtitles.new()
	o.world.add_child(bar)
	bar.set_process(false)
	assert_eq(_wren_says(o, at), [tr(str(lines[0]))])
	assert_eq(_settle(GuideVoice.new(), o), [], "WREN first")
	(o.world as World).wren._queue.clear()
	o._mark_narrated("tw_grove_3")
	assert_eq(_settle(GuideVoice.new(), o), [tr(str(lines[1]))], "then Juno")
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	GameState.flags["glim_guide"] = JSON.parse_string(JSON.stringify(GameState.flags["glim_guide"]))
	o._lines_queued.clear()
	assert_eq(_wren_says(o, at), [], "WREN once")
	assert_eq(_settle(GuideVoice.new(), o), [], "Juno once")


func _settle(guide: GuideVoice, o: Card) -> Array:
	var out: Array = []
	for i: int in 5:
		var line: String = guide.tick(0.36, o.world)
		if line != "":
			out.append(line)
	return out


func test_the_ferry_docks_hint_promises_no_raft_with_bales() -> void:
	for h: Dictionary in HubPlan.entries("tidewell"):
		if str(h["id"]) == "ferry_dock":
			assert_false(str(h["hint"]).contains("raft"), str(h["hint"]))
			assert_string_contains(str(h["hint"]), "Ferry Crane")
			return
	fail_test("the ferry dock is one of the bases")
