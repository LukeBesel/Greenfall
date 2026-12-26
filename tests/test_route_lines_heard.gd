extends GutTest
## Follow the real route cards with Juno repaired. WREN takes radio steps, Juno
## supplies the other instructions, and the current step is spoken only once.

const GuideVoice := preload("res://systems/glim/glim_guide.gd")
const PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]


class World extends Node3D:
	var wren: Wren
	var patch: Patch
	var fleet: Fleet
	var orbit: SliceOrbit
	var objectives: Objectives

	func any_modal_open() -> bool:
		return false


## Exercise each pending step independently of saved progress and local prices.
class Card extends Objectives:
	func value_of(_def: Dictionary) -> float:
		return 0.0

	func step_target(_def: Dictionary) -> Dictionary:
		return {"to": "place", "pos": Vector3(9, 3, 7)}

	func _step_price() -> Dictionary:
		return {}

	func situation_target() -> Array:
		return []


var _prev: Array


func before_each() -> void:
	_prev = [GameState.flags, PlanetCfg.current, Subtitles.current, Settings.subtitles_enabled, SaidLately.lines]
	SaidLately.lines = []
	Subtitles.current = null
	Settings.subtitles_enabled = true


func after_each() -> void:
	GameState.flags = _prev[0]
	PlanetCfg.current = _prev[1]
	Subtitles.current = _prev[2]
	Settings.subtitles_enabled = _prev[3]
	SaidLately.lines = _prev[4]


func _card(planet: String) -> Card:
	PlanetCfg.current = planet
	GameState.flags = {"glim_repaired": true, "signal_tower": 1, "wren_briefed": true, "bench_tier": BenchTiers.max_tier()}
	var w := World.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	var juno := GlimDirector.new()
	juno.name = "GlimDirector"
	juno.world = w
	w.add_child(juno)
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	var o: Card = autofree(Card.new())
	o.world = w
	o.revealed = true
	w.objectives = o
	o.chain = PlanetSteps.objectives(Economy.read_json(Objectives.PATH)["objectives"], planet)
	return o


func _juno_says(o: Card, d: Dictionary) -> String:
	return str(GuideVoice.new()._automatic_task(d, o.step_target(d), o).get("text", ""))


func test_wren_says_each_radio_line_once_and_juno_does_not_repeat_it() -> void:
	for planet: String in ["verdance"] + PLANETS:
		var o := _card(planet)
		var wren := (o.world as World).wren
		var heard: Array = []
		wren.line_out.connect(func(line: String, _stage: int) -> void: heard.append(line))
		var spoken := 0
		for i: int in o.chain.size():
			var d: Dictionary = o.chain[i]
			if not d.get("radio", false):
				continue
			o.step = i
			heard.clear()
			for _attempt: int in 2:
				o._narrate()
				wren._process(60.0)
			var line := tr(str(d["lines"][0]))
			assert_eq(heard, [line], "%s: %s" % [planet, d["id"]])
			assert_ne(_juno_says(o, d), line, "%s: %s belongs to WREN" % [planet, d["id"]])
			spoken += 1
		assert_gt(spoken, 0, planet)


func test_juno_covers_ordinary_steps_and_radio_follow_ups_after_the_tower() -> void:
	for planet: String in PLANETS:
		var o := _card(planet)
		var custom: Dictionary = PlanetFiles.read(planet, "story.json").get("juno", {})
		var tower := false
		for i: int in o.chain.size():
			var d: Dictionary = o.chain[i]
			var id := str(d["id"])
			if not tower:
				tower = id == "tower"
				continue
			var lines: Array = d.get("lines", [])
			if lines.is_empty():
				continue
			o.step = i
			if not d.get("radio", false):
				o._narrate()
				assert_eq((o.world as World).wren.queued(), 0, "%s: %s is Juno's" % [planet, id])
				var expected := str(custom.get(id, lines[0]))
				assert_eq(_juno_says(o, d), Objectives.glyphs(tr(expected)), "%s: %s" % [planet, id])
			for k: int in range(1, lines.size()):
				assert_eq(_juno_says(o, d), Objectives.glyphs(tr(str(lines[k]))), "%s: %s line %d" % [planet, id, k + 1])
		assert_true(tower, planet)


func test_the_mangrove_hint_waits_for_wren_and_neither_repeats_on_continue() -> void:
	var o := _card("tidewell")
	o.step = o.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("tw_grove_3")
	assert_gte(o.step, 0)
	var lines: Array = o.chain[o.step]["lines"]
	assert_eq(lines.size(), 2)
	var bar := Subtitles.new()
	o.world.add_child(bar)
	var wren := (o.world as World).wren
	wren.line_out.connect(func(line: String, _stage: int) -> void: bar.queue_line(line, "wren"))
	var guide := GuideVoice.new()
	o._narrate()
	assert_eq(_settle(guide, o), [], "WREN first")
	wren._process(1.0)
	assert_true(bar.is_busy("wren"))
	assert_eq(_settle(guide, o), [], "let WREN finish")
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	assert_eq(_settle(guide, o), [tr(str(lines[1]))], "then Juno")
	assert_true(bar.is_busy("glim"))
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	o._lines_queued.clear()
	o._narrate()
	assert_eq(wren.queued(), 0, "WREN once")
	assert_eq(_settle(GuideVoice.new(), o), [], "Juno once")


func _settle(guide: GuideVoice, o: Card) -> Array:
	var out: Array = []
	for i: int in 5:
		var line: String = guide.tick(0.36, o.world)
		if line != "":
			out.append(line)
	return out
