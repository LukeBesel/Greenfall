extends GutTest
## [tale-ochre] Ochre's story reaches the player, each line once. WREN tells the steps with "radio" in
## data/planets/ochre/route.json (Sam's notes, the last order). With Juno along he leaves the others to him
## (Objectives._narrate): their lines stand in "juno" of data/planets/ochre/story.json. After the story OH-7's
## new log comes in three chapters on the goals to 100% (data/planets/ochre/chapters.json).

const STORY: String = "res://data/planets/ochre/story.json"
const GuideVoice := preload("res://systems/glim/glim_guide.gd")
const LINE_MAX: int = 100
## A step where Juno's own line tells something and the card gives the job.
const TOLD_BY_JUNO: String = "ochre_base5"
const LOADED: Array[String] = ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey", "research_grant_v9", "onboard_brief", "wren_briefed"]


class World extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var field: SphereField
	var fleet: Fleet
	var goals: Goals
	var objectives: Objectives
	var wren: Wren
	var hud: Node
	func any_modal_open() -> bool:
		return false


class Notes extends Node:
	var notes: Array = []
	func notify(text: String, _kind: String = "info") -> void:
		notes.append(text)


## The card with its marker on a place, as on a lamp road.
class RoadCard extends Objectives:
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
	_prev = [CradleMode.profile, CradleMode.persist, PlanetCfg.current, HubPlan.active_planet, Homeward.hud_override,
		Subtitles.current, Objectives.quiet_until_ms, Settings.subtitles_enabled]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Subtitles.current = null
	Settings.subtitles_enabled = true
	Objectives.quiet_until_ms = 0
	for f: String in LOADED:
		GameState.flags[f] = true
	GameState.flags["signal_tower"] = 1
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = Homeward.world_of(1)
	Homeward.state().drive = 5
	PlanetCfg.current = "ochre"
	HubPlan.active_planet = "ochre"


func after_each() -> void:
	CradleMode.profile = _prev[0]
	CradleMode.persist = _prev[1]
	PlanetCfg.current = _prev[2]
	HubPlan.active_planet = _prev[3]
	Homeward.hud_override = _prev[4]
	Subtitles.current = _prev[5]
	Objectives.quiet_until_ms = _prev[6]
	Settings.subtitles_enabled = _prev[7]
	GameState.from_dict(_save)


func _world() -> World:
	var w := World.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.hud = Notes.new()
	w.add_child(w.hud)
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	return w


## The card as a load makes it, on Ochre's own chain.
func _card(w: World) -> Objectives:
	var o := Objectives.new()
	add_child_autofree(o)
	o.set_process(false)
	o.world = w
	w.objectives = o
	o._catch_up()
	o.revealed = true
	return o


func _steps() -> Array:
	return PlanetSteps.objectives([], "ochre")


func _juno() -> Dictionary:
	return Economy.read_json(STORY).get("juno", {})


func _heard(w: World) -> Array:
	return w.wren._queue.map(func(l: Dictionary) -> String: return str(l["text"]))


func _settle(guide: GuideVoice, w: World) -> Array:
	var out: Array = []
	for i: int in 5:
		var line: String = guide.tick(0.36, w)
		if line != "":
			out.append(line)
	return out


# --- What Juno tells on the way -------------------------------------------------------------------

func test_every_step_that_tells_something_is_heard() -> void:
	var juno: Dictionary = _juno()
	var o: RoadCard = autofree(RoadCard.new())
	o.world = _world()
	var guide := GuideVoice.new()
	var ids: Array = []
	for d: Dictionary in _steps():
		var id: String = str(d["id"])
		ids.append(id)
		if PlanetSteps.is_hub_step(d) or id == "ochre_depot":
			continue  # he reads the live repair there, and has his own words for the landing
		if bool(d.get("radio", false)):
			assert_false(juno.has(id), "%s: WREN says it, nobody says it twice" % id)
			assert_false((d.get("lines", []) as Array).is_empty(), "%s: and he has something to say" % id)
		elif Objectives.offers_survey_flight(d):
			assert_false(juno.has(id), "%s: his flight tip comes instead, a line here is never heard" % id)
		else:
			assert_true(juno.has(id), "%s has a line that is heard" % id)
			assert_eq(str(guide.task_cue(d, o.step_target(d), o).get("text", "")), Objectives.glyphs(tr(str(juno.get(id, "")))), "%s: Juno says it" % id)
	for id: String in juno:
		assert_has(ids, id, "%s is a step on the card" % id)


## Juno is along, half the lamps are lit, and the card asks for a bigger depot.
func _half_the_line_is_lit() -> World:
	Glim.set_found()
	GameState.flags["glim_repaired"] = true
	var w := _world()
	var bar := Subtitles.new()
	w.add_child(bar)
	bar.set_process(false)
	var o: RoadCard = autofree(RoadCard.new())
	o.world = w
	o.revealed = true
	o.chain = _steps().filter(func(d: Dictionary) -> bool: return str(d["id"]) == TOLD_BY_JUNO)
	w.objectives = o
	return w


## The bar is free again, a good while later.
func _later() -> void:
	Subtitles.current.clear()
	Subtitles.current._clock += Subtitles.PACE_WINDOW_S + 1.0


func test_junos_line_is_said_once_and_not_again_after_continue() -> void:
	var w := _half_the_line_is_lit()
	var note: String = tr(str(_juno().get(TOLD_BY_JUNO, "")))
	assert_ne(note, "")
	assert_eq(_settle(GuideVoice.new(), w), [note])
	_later()
	GameState.flags["glim_guide"] = JSON.parse_string(JSON.stringify(GameState.flags["glim_guide"]))
	assert_eq(_settle(GuideVoice.new(), w), [], "once")


## "Show me the way" and the tip for a player who is lost: a line that tells something is no answer to either.
func test_who_asks_for_the_way_hears_the_job_and_the_note_still_comes() -> void:
	var w := _half_the_line_is_lit()
	var job: String = Objectives.texts(w.objectives.current())[1]
	var note: String = tr(str(_juno().get(TOLD_BY_JUNO, "")))
	assert_ne(job, "")
	assert_eq(GuideVoice.new().say_again(w), job, "asked before the note came")
	_later()
	assert_eq(_settle(GuideVoice.new(), w), [note], "the note is not lost")
	_later()
	assert_eq(GuideVoice.new().say_again(w), job, "asked after it")
	_later()
	assert_eq(GuideVoice.new().say_again(w, true), (job + " " + Objectives.ask_tip()).strip_edges(), "nobody asked")
	_later()
	assert_eq(_settle(GuideVoice.new(), w), [], "and the note is not told twice")


# --- OH-7's new log -------------------------------------------------------------------------------

## Lumi has flown on to Tidewell and is back: the story is done and Ochre's own goals are on the card
## again, at `goal`. The save knows the route's ids and the order of the bases, as every save of a later
## planet does. Without them the card starts at the first step (Objectives._follow_route).
func _back_on_ochre(goal: String) -> World:
	Homeward.make_planet_world(2)
	CradleMode.profile["current"] = Homeward.world_of(1)
	assert_true(Goals.can_revisit(1), "a return visit")
	var steps: Array = _steps().map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.flags["route_ids"] = steps
	GameState.flags["route_sites"] = ",".join(HubPlan.entries("ochre").map(func(e: Dictionary) -> String: return str(int(e["site"]))))
	GameState.flags["objective_step"] = steps.size()
	var goals: Array = Chapters.goal_ids("ochre")
	GameState.flags["goals_done"] = goals.slice(0, goals.find(goal))
	var w := _world()
	w.goals = autofree(Goals.new())
	w.goals.world = w
	w.goals.load_chain()
	return w


func test_the_new_log_is_told_on_the_way_to_a_clean_ochre(turn: Array = use_parameters([["ochre_pct_55", "new_log"], ["ochre_pct_75", "deep_ground"], ["ochre_pct_85", "last_dust"]])) -> void:
	var now: int = Chapters.index_of(str(turn[1]), "ochre")
	assert_gt(now, 0, "%s is a chapter" % turn[1])
	if now < 1:
		return
	var w := _back_on_ochre(str(turn[0]))
	var o := _card(w)
	assert_eq(str(o.current().get("id", "")), str(turn[0]))
	assert_eq(o.chapter(), now - 1)
	o._narrate()
	assert_eq(_heard(w), [], "a load tells nothing")
	o.complete()
	assert_eq(str(o.current().get("id", "")), str(Chapters.entry(now, "ochre").get("starts_at", "")))
	assert_eq(o.chapter_label(), Chapters.label(now, "ochre"))
	var notes: Array = (w.hud as Notes).notes
	assert_eq(notes.size(), 1, "one notice")
	assert_true("".join(notes).ends_with(Chapters.done_text(now - 1, "ochre")), "the page before: %s" % "".join(notes))
	o._hold = 0.0
	o._narrate()
	o._narrate()
	assert_eq(_heard(w), [tr(Chapters.line(now, "ochre"))], "WREN reads it once")
	# Quit and Continue in the middle of the chapter.
	w.wren._queue.clear()
	GameState.flags["chapters_seen"] = JSON.parse_string(JSON.stringify(GameState.flags["chapters_seen"]))
	var later := _card(w)
	assert_eq(later.chapter(), now)
	later._narrate()
	assert_eq(_heard(w), [], "not again after Continue")
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


## A save from before the new log: the route without the steps that joined it later, and only the old
## chapters seen. The load tells nothing. What the save is past already stays untold, as with every chapter,
## and the next page comes in its turn.
func test_a_save_from_before_the_new_log_keeps_its_place_quietly(at: Array = use_parameters([["ochre_pct_55", "whole_pit"], ["ochre_pct_75", "new_log"], ["ochre_pct_85", "deep_ground"]])) -> void:
	GameState.flags["chapters_seen"] = ["two_suns", "fallen_wheel", "own_depot", "water_under_glass", "wind_and_mirrors",
		"load_42", "slag_and_glass", "lamp_line", "last_road", "last_order", "whole_pit"]
	var w := _back_on_ochre(str(at[0]))
	var old: Array = _steps().filter(func(d: Dictionary) -> bool: return not d.get("joined", false)).map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.flags["route_ids"] = old
	GameState.flags["objective_step"] = old.size()
	var o := _card(w)
	var here: int = Chapters.index_of(str(at[1]), "ochre")
	assert_eq(str(o.current().get("id", "")), str(at[0]))
	assert_eq(o.chapter(), here)
	o._narrate()
	assert_eq(_heard(w), [])
	assert_eq((w.hud as Notes).notes, [])
	o.complete()
	o._hold = 0.0
	o._narrate()
	assert_eq(_heard(w), [tr(Chapters.line(here + 1, "ochre"))], "the next page alone")
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


# --- The words ------------------------------------------------------------------------------------

func test_the_lines_are_short_plain_and_said_once() -> void:
	var story: Dictionary = Economy.read_json(STORY)
	var lines: Array = (story.get("juno", {}) as Dictionary).values()
	for k: String in ["arrive", "half", "leave", "lamps", "load_42"]:
		lines.append_array(story[k])
	for d: Dictionary in _steps():
		if bool(d.get("radio", false)):
			lines.append_array(d["lines"])
	for ch: Dictionary in Chapters.list("ochre"):
		lines.append_array([ch["line"], ch["done"]])
	var seen: Dictionary = {}
	for l: String in lines:
		assert_lte(l.length(), LINE_MAX, l)
		assert_false(l.contains("—") or l.contains("–") or l.contains(" - ") or l.contains("  "), "no dashes, no double spaces: %s" % l)
		assert_false(l.contains("[E]") or l.contains("press E") or l.to_lower().contains("dig "), "no key by its letter, nobody digs: %s" % l)
		assert_false(seen.has(l), "said twice: %s" % l)
		seen[l] = true
