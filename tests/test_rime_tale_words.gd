extends GutTest
## [tale-rime] What Rime says between its big chapters (data/planets/rime/story.json): Juno's small thread
## about the sound under the ice. Every line must really be spoken on its own step, once, also after a save
## and load, and must name the job as it is. The last tests hold the lines of WREN that a player proved wrong.

const DIR: String = "res://data/planets/rime/"
const LINE_MAX: int = 70  # Juno is brief (tests/test_anvil_story.gd holds the same)
const Film := preload("res://planet/planets/rime/rime_finish.gd")
const NUMBERS: Dictionary = {3: "three", 5: "five", 8: "eight", 12: "twelve"}


class GuideCard extends Objectives:
	var target := {"to": "place", "pos": Vector3(9, 3, 7)}
	var price := {}

	func step_target(_def: Dictionary) -> Dictionary:
		return target

	func _step_price() -> Dictionary:
		return price

	func situation_target() -> Array:
		return []

	func metal_available() -> bool:
		return false


class GuideWorld extends Node3D:
	var objectives: Objectives
	var depot: Depot
	var goals: Goals
	var field: HexField
	var wren: Wren
	var music: Node
	var fleet: SphereFleet
	var hub: Hub
	var outposts: Outposts
	var patch: Patch
	var tutorial: Tutorial
	var intro: Node
	var hud: CanvasLayer
	var orbit: SliceOrbit
	var launching := false

	func near_bench() -> bool:
		return false

	func any_modal_open() -> bool:
		return false


var world: GuideWorld
var director: GlimDirector
var bar: Subtitles
var card: GuideCard
var _saved: Dictionary
var _subtitles: bool
var _previous_bar: Subtitles
var _planet: String
var _hub_planet: String
var _spoken: Array[String] = []


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.new_game()
	_planet = PlanetCfg.current
	_hub_planet = HubPlan.active_planet
	PlanetCfg.current = "rime"
	HubPlan.active_planet = "rime"
	_subtitles = Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	_previous_bar = Subtitles.current
	_spoken.clear()
	GameState.flags["glim_repaired"] = true
	GameState.flags["bench_tier"] = BenchTiers.max_tier()
	Glim.set_found()
	world = GuideWorld.new()
	add_child_autofree(world)
	world.patch = autofree(Patch.new())
	card = autofree(GuideCard.new())
	card.world = world
	card.chain = PlanetSteps.objectives([], "rime")
	card.revealed = true
	world.objectives = card
	world.wren = autofree(Wren.new())
	world.wren.world = world
	director = GlimDirector.new()
	director.name = "GlimDirector"
	director.world = world
	world.add_child(director)
	director.set_process(false)
	director.bot = autofree(GlimBot.new())
	director.guide_spoke.connect(func(line: String) -> void: _spoken.append(line))
	bar = Subtitles.new()
	world.add_child(bar)
	bar.set_process(false)


func after_each() -> void:
	GameState.from_dict(_saved)
	PlanetCfg.current = _planet
	HubPlan.active_planet = _hub_planet
	HubPlan.reload()
	Settings.subtitles_enabled = _subtitles
	Subtitles.current = _previous_bar


func _story() -> Dictionary:
	return PlanetFiles.read("rime", "story.json")


func _juno() -> Dictionary:
	return _story().get("juno", {})


func _step_of(id: String) -> int:
	for i: int in card.chain.size():
		if str(card.chain[i]["id"]) == id:
			return i
	return -1


## A quiet bar and a guide that has just started, as after Continue.
func _quiet() -> void:
	bar.clear()
	bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	director.guide = GlimDirector.GuideVoice.new()


func _settle() -> void:
	for i: int in 5:
		director._guide_tick(0.36)


## Juno's own small story on Rime, the dripping under the ice, in the order of the card. All his other lines
## are plain directions for a step (26 Dec 2026).
const THREAD: Array[String] = ["rime_camp", "tower", "rime_research3", "rime_recycle", "rime_requests", "rime_base4",
	"rime_research8", "rime_telescope", "rime_plow5", "rime_exit"]


func _thread() -> Dictionary:
	var out := {}
	for id: String in THREAD:
		assert_true(_juno().has(id), "%s: Juno still tells his story here" % id)
		out[id] = _juno().get(id, "")
	return out


func test_every_other_line_is_a_calm_direction_for_a_real_step() -> void:
	var steps := {}
	for d: Dictionary in Economy.read_json("res://data/planets/rime/route.json").get("objectives", []):
		steps[str(d.get("id", ""))] = true
	for id: String in _juno():
		if THREAD.has(id):
			continue
		var line := str(_juno()[id])
		assert_true(steps.has(id) or _step_of(id) >= 0, "%s is a step on Rime" % id)
		assert_lt(line.length(), LINE_MAX, "%s: Juno is brief: %s" % [id, line])
		assert_false(line.contains("!") or line.contains("  "), "%s: calm and clean" % id)


func test_the_thread_is_short_and_runs_over_the_whole_card() -> void:
	var juno := _thread()
	assert_between(juno.size(), 6, 10, "a small thread")
	var last := -1
	for id: String in juno:
		var line := str(juno[id])
		var at := _step_of(id)
		assert_gt(at, last, "%s is a step of the card, after the line before it" % id)
		last = at
		assert_lt(line.length(), LINE_MAX, "%s: Juno is brief: %s" % [id, line])
		assert_false(line.contains("!") or line.contains("  "), "%s: calm and clean" % id)
	assert_eq(last, card.chain.size() - 1, "the last line belongs to the last step")


## The player may ask Juno for the task again: his line then stands for the card, so it says the job.
func test_every_line_names_the_job_as_the_card_counts_it() -> void:
	var juno := _thread()
	for id: String in juno:
		var at := _step_of(id)
		if at < 0:
			continue
		var d: Dictionary = card.chain[at]
		var line := str(juno[id]).to_lower()
		match str(d["type"]):
			"planet_pct":
				assert_eq(float(d["target"]), 0.1)
				assert_string_contains(line, "ten percent")
			"hub_level":
				assert_string_contains(line, "level %d" % int(d["target"]))
			"tower", "build":
				assert_string_contains(line, str(d["text"]).trim_prefix("Build the ").to_lower())
			_:
				assert_string_contains(line, str(NUMBERS.get(int(d["target"]), "no such number")), "%s asks for %d" % [id, int(d["target"])])


func test_juno_says_each_line_on_its_own_step_once_also_after_a_load() -> void:
	var juno := _thread()
	for id: String in juno:
		var line := str(juno[id])
		card.step = _step_of(id)
		if card.step < 0:
			continue
		assert_eq(str(card.current().get("id")), id)
		assert_false(Objectives.offers_survey_flight(card.current()), "%s: the flight offer would take the place of his line" % id)
		_quiet()
		_spoken.clear()
		_settle()
		assert_eq(_spoken, [line] as Array[String], "%s is spoken" % id)
		assert_true((GameState.flags.get("glim_guide", {}) as Dictionary).has(id), "%s is kept in the save" % id)
		GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
		_quiet()
		_settle()
		assert_eq(_spoken.size(), 1, "%s is not said again after a load" % id)
		var how := Objectives.texts(card.current())[1]
		assert_ne(how, "", "%s: the card says how" % id)
		assert_eq(str(director.guide.task_again(card).get("text", "")), how, "%s: who asks for the way hears the job, not the tale" % id)


## A direction names the key the player really has, never the word in braces.
func test_a_direction_names_the_real_key() -> void:
	card.step = _step_of("rime_ice")
	_quiet()
	_spoken.clear()
	_settle()
	assert_eq(_spoken, [Objectives.glyphs(str(_juno()["rime_ice"]))] as Array[String])
	assert_false("".join(_spoken).contains("{"), "no braces")


func test_a_job_that_costs_too_much_first_says_how_to_earn_it() -> void:
	var line := str(_juno().get("rime_base4", ""))
	assert_ne(line, "")
	card.step = _step_of("rime_base4")
	card.price = {"cubes": 5000.0}
	GameState.currencies["cubes"] = BigNum.zero()
	assert_eq(str(director.guide.next_cue(card).get("id")), "earn")
	GameState.currencies["cubes"] = BigNum.from_float(6000.0)
	assert_eq(str(director.guide.next_cue(card).get("text")), line)


## WREN says goodbye on the last step, and the lake was opened long before it.
func test_the_goodbye_knows_that_the_lake_is_open() -> void:
	assert_gt(_step_of("rime_exit"), _step_of("rime_lake_voice"))
	assert_gt(_step_of("rime_lake_voice"), 0)
	for l: String in _story()["leave"]:
		assert_false(l.to_lower().contains("not a lake"), l)


## The film of the finished planet ends on "That is what a lake sounds like." The bench by the lake comes
## hours earlier and must not say it first.
func test_the_bench_by_the_lake_leaves_the_film_its_line() -> void:
	var film := " ".join(PackedStringArray(Film.LINES))
	for l: String in _story()["lake_voice"]:
		for part: String in l.split(". "):
			var words := part.trim_suffix(".")
			if words.length() > 10:
				assert_false(film.contains(words), "said in the film too: " + words)


## The memos came from the head office on Anvil to the crews, never the other way (relay_ridge, planet.json).
func test_the_mast_brought_the_orders_in() -> void:
	var why := str(_story()["steps"]["hub_wake_11"]["why"])
	assert_false(why.contains("the mine sent"), why)
	assert_string_contains(why, "came in")
