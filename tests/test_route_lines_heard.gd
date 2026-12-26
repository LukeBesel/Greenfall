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


## The other four planets have their own route.json. Walk the expanded chain,
## including the generated hub steps. Verdance has separate tutorial and launch
## scenes, so check its marked radio steps alongside the other planets' calls.
func test_wren_speaks_each_radio_step_once_and_no_unmarked_route_step() -> void:
	for planet: String in ["verdance"] + PLANETS:
		var o := _card(planet)
		var wren := (o.world as World).wren
		var heard: Array = []
		wren.line_out.connect(func(line: String, _stage: int) -> void: heard.append(line))
		var tower := planet == "verdance"
		var spoken := 0
		for i: int in o.chain.size():
			var d: Dictionary = o.chain[i]
			var radio := bool(d.get("radio", false))
			if planet == "verdance" and not radio:
				continue
			var label := "%s: %s" % [planet, d["id"]]
			o.step = i
			GameState.flags["signal_tower"] = int(tower)
			heard.clear()
			for _attempt: int in 2:
				o._narrate()
				wren._process(60.0)
			if radio:
				assert_true(tower, label)
				var lines: Array = d.get("lines", [])
				assert_false(lines.is_empty(), label)
				if not lines.is_empty():
					var line := tr(str(lines[0]))
					assert_eq(heard, [line], label)
					assert_ne(_juno_says(o, d).strip_edges(), Objectives.glyphs(line).strip_edges(), label + " belongs to WREN")
					spoken += 1
			else:
				assert_eq(heard, [], label)
			tower = tower or d["id"] == "tower"
		assert_true(tower, planet)
		assert_gt(spoken, 0, planet)


func test_verdance_keeps_the_crew_hint_but_waits_for_a_request_on_hex20() -> void:
	var o := _card("verdance")
	var ids := o.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_has(ids, "hex3")
	assert_has(ids, "hex20")
	if not ids.has("hex3") or not ids.has("hex20"):
		return
	o.step = ids.find("hex3")
	assert_ne(_juno_says(o, o.chain[o.step]), "", "Juno's separate crew instruction stays")
	o.step = ids.find("hex20")
	var guide := GuideVoice.new()
	assert_true(guide.next_cue(o).is_empty(), "do not take WREN's line while he waits")
	o._narrate()
	(o.world as World).wren._process(60.0)
	assert_has(GameState.flags.get("wren_steps", []), "hex20")
	o.world.add_child(Subtitles.new())
	assert_eq(_settle(guide, o), [], "stay quiet once he has spoken")
	assert_false(GameState.flags.get("glim_guide", {}).has("hex20"))
	var line := tr(str(o.chain[o.step]["lines"][0]))
	assert_eq(guide.task_again(o).get("text", ""), Objectives.glyphs(line), "still available on request")


func test_late_radio_goal_lines_are_not_automatic_juno_cues() -> void:
	var shared: Array = Economy.read_json("res://data/goals.json")["goals"]
	var checked := 0
	for planet: String in ["verdance"] + PLANETS:
		var o := _card(planet)
		var goals := PlanetSteps.goals(shared, planet)
		for i: int in goals.size():
			var goal: Dictionary = goals[i]
			if not goal.get("radio", false):
				continue
			var d := goal.duplicate()
			d["_goal"] = i
			var juno := _juno_says(o, d).strip_edges()
			for raw: Variant in d["lines"]:
				assert_ne(juno, Objectives.glyphs(tr(str(raw))).strip_edges(), "%s: %s" % [planet, d["id"]])
				checked += 1
	assert_gt(checked, 0)


func test_juno_covers_ordinary_route_steps_and_radio_follow_ups() -> void:
	for planet: String in PLANETS:
		var o := _card(planet)
		var story := PlanetFiles.read(planet, "story.json")
		var custom: Dictionary = story.get("juno", {})
		var ways: Dictionary = story.get("ways", {})
		var tower_step := o.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("tower")
		assert_gte(tower_step, 0, planet)
		for i: int in o.chain.size():
			o.step = i
			var d: Dictionary = o.chain[i]
			var id := str(d["id"])
			var lines: Array = d.get("lines", [])
			if lines.is_empty() and not custom.has(id):
				continue
			var juno := _juno_says(o, d)
			var label := "%s: %s" % [planet, id]
			if d.get("radio", false):
				if not lines.is_empty():
					assert_ne(juno, Objectives.glyphs(tr(str(lines[0]))), label + " belongs to WREN")
				if Objectives.offers_survey_flight(d):
					# The expanded Anvil survey asks for a specific flight. Here there is
					# no live rocket or next stop, so only WREN's route line is due.
					assert_eq(o.survey_stop(), -1, label)
					assert_eq(juno, "", label + " waits for a destination")
				elif custom.has(id):
					assert_eq(juno, Objectives.glyphs(tr(str(custom[id]))), label + " also has a Juno cue")
			else:
				assert_ne(juno.strip_edges(), "", label + " has no speaker")
				# Before the tower, Juno can give his own introduction. After it, a different
				# hint alone cannot stand in for a route line which has lost its radio flag.
				if i > tower_step and not lines.is_empty():
					assert_eq(juno, Objectives.glyphs(tr(str(lines[0]))), label)
				elif custom.has(id):
					assert_eq(juno, Objectives.glyphs(tr(str(custom[id]))), label)
			for k: int in range(1, lines.size()):
				var follow_up := Objectives.glyphs(tr(str(lines[k])))
				# Grove 5 has appeared in the directions pool and in the automatic
				# pool. The live story data must give the sentence exactly one home.
				if id == "tw_grove_5" and ways.has(id):
					assert_false(custom.has(id), label)
					assert_eq(ways[id], lines[k], label)
					assert_eq(juno, "", label + " waits for a request")
					assert_eq(GuideVoice.new().task_again(o).get("text", ""), follow_up, label)
				else:
					assert_false(ways.has(id), label)
					assert_eq(custom.get(id, ""), lines[k], label)
					assert_eq(juno, follow_up, "%s line %d" % [label, k + 1])


func test_tidewell_first_person_history_stays_with_wren() -> void:
	# The Japanese script distinguishes the two speakers even on a one-line step.
	var steps: Array = PlanetFiles.read("tidewell", "route.json")["objectives"]
	var prompts: Dictionary = PlanetFiles.read("tidewell", "story.json")["juno"]
	for id: String in ["tw_crew10", "tw_base4", "tw_dredger_4"]:
		var rows := steps.filter(func(d: Dictionary) -> bool: return d.get("id") == id)
		assert_eq(rows.size(), 1, id)
		if rows.size() == 1:
			assert_true(bool(rows[0].get("radio", false)), id)
		assert_false(prompts.has(id), id)


## Old saves already list silent steps in wren_steps. Juno uses his own record
## and should only pick up the current job, with no backlog from earlier ones.
func test_a_returning_player_hears_the_current_practical_step() -> void:
	var o := _card("tidewell")
	o.step = o.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("tw_base3")
	assert_gte(o.step, 0)
	GameState.flags["wren_steps"] = ["tw_dredger", "tw_haulbug", "tw_base3"]
	var bar := Subtitles.new()
	o.world.add_child(bar)
	o._narrate()
	assert_eq((o.world as World).wren.queued(), 0)
	assert_eq(_settle(GuideVoice.new(), o), [tr(str(o.chain[o.step]["lines"][0]))])
	assert_true(bar.is_busy("glim"))
	assert_eq(GameState.flags.get("glim_guide", {}), {"tw_base3": true})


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
