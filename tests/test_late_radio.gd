extends GutTest
## Drive the production WREN, his speech gate and the subtitle bar in their
## real tree order. Only the survey's fraction is supplied by the fixture.

const TICK := 0.25
const FIRST := "late_radio_ochre_51"


class Survey extends OrbitSites:
	var share := 0.509

	func planet_fraction() -> float:
		return share


class Yard extends Node3D:
	var wren: Wren
	var patch: Patch
	var orbit: SliceOrbit
	var objectives: Objectives
	var goals: Goals
	var launching := false


var _old: Array
var _yard: Yard
var _survey: Survey
var _bar: Subtitles
var _radio: LateRadio
var _heard: Array[String] = []
var _was_away: bool


func before_each() -> void:
	_was_away = InputGuard.away
	InputGuard.away = false
	_old = [GameState.flags, GameState.stats, PlanetCfg.current, Subtitles.current, Subtitles.film_holds_toasts,
		Subtitles.race_holds, Subtitles.chat_up, Settings.subtitles_enabled, Settings.subtitle_hold, SaidLately.lines.duplicate()]
	GameState.flags = {"signal_tower": 1, "wren_briefed": true}
	GameState.stats = {}
	PlanetCfg.current = "ochre"
	Subtitles.film_hold(false)
	Subtitles.race_hold(false)
	Subtitles.chat_up = false
	Settings.subtitles_enabled = true
	Settings.subtitle_hold = 1.0
	_mount(0.509)


func after_each() -> void:
	InputGuard.away = _was_away
	_yard.free()
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	PlanetCfg.current = _old[2]
	Subtitles.current = _old[3]
	Subtitles.film_holds_toasts = _old[4]
	Subtitles.race_holds = _old[5]
	Subtitles.chat_up = _old[6]
	Settings.subtitles_enabled = _old[7]
	Settings.subtitle_hold = _old[8]
	SaidLately.lines = _old[9]


func _mount(share: float) -> void:
	_heard.clear()
	_yard = Yard.new()
	add_child(_yard)
	_yard.orbit = autofree(SliceOrbit.new())
	_yard.orbit.w = _yard
	_survey = autofree(Survey.new())
	_survey.share = share
	_survey.hop = autofree(HubHop.new())
	_yard.orbit.sites = _survey
	_yard.objectives = autofree(Objectives.new())
	_yard.objectives.world = _yard
	_yard.objectives.chain = [{"id": "last"}]
	_yard.objectives.step = 1
	_yard.wren = Wren.new()
	_yard.wren.world = _yard
	_yard.add_child(_yard.wren)
	_yard.wren.set_process(false)
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_bar.set_process(false)
	_yard.wren.line_out.connect(_bar.show_line)
	_yard.wren.line_out.connect(func(line: String, _stage: int) -> void: _heard.append(line))
	_yard.goals = autofree(Goals.new())
	_yard.goals.chain = PlanetSteps.goals([], "ochre")
	_radio = LateRadio.new()
	_yard.add_child(_radio)
	_radio.set_process(false)


func _reload_at(share: float) -> void:
	var saved := JSON.stringify(GameState.flags)
	_yard.free()
	GameState.flags = JSON.parse_string(saved)
	_mount(share)


func _ticks(count: int) -> void:
	for i: int in count:
		_yard.wren._process(TICK)
		_bar._process(TICK)
		_radio._process(TICK)


func _cross() -> void:
	_ticks(1)
	_survey.share = 0.51
	_ticks(33)  # one crossing and eight quiet seconds
	assert_eq(_yard.wren.queued(), 1)
	assert_true(_heard.is_empty())
	assert_false(FIRST in GameState.flags.get("wren_steps", []))


func test_first_share_is_remembered_at_delivery_only() -> void:
	_cross()
	_ticks(1)
	assert_eq(_heard, [tr(str(_radio._cues[0].line))])
	assert_eq(_bar.starts_total, 1)
	assert_eq(_bar._cur.get("line"), tr(str(_radio._cues[0].line)))
	assert_true(FIRST in GameState.flags.get("wren_steps", []))
	_reload_at(0.509)
	_ticks(1)
	_survey.share = 0.51
	_ticks(60)
	assert_true(_heard.is_empty(), "A survey correction after Continue cannot repeat a spoken line")


func test_reload_before_delivery_has_no_debt_or_false_receipt() -> void:
	_cross()
	_reload_at(0.51)
	_ticks(60)
	assert_true(_heard.is_empty())
	assert_false(FIRST in GameState.flags.get("wren_steps", []))
	_reload_at(0.60)
	_ticks(60)
	assert_true(_heard.is_empty(), "No backlog on an old save")
	_reload_at(0.509)
	_cross()
	_ticks(1)
	assert_eq(_heard.size(), 1, "A real crossing can still play the missed line")


func test_jump_or_finish_while_in_wrens_queue(share: float = use_parameters([0.8, 1.0])) -> void:
	_cross()
	_survey.share = share
	_ticks(60)
	assert_true(_heard.is_empty())
	assert_eq(_yard.wren.queued(), 0)
	assert_false(GameState.flags.has("wren_steps"))


func test_last_cells_are_silent_even_without_a_jump() -> void:
	_reload_at(0.959)
	_ticks(1)
	for n: int in range(96, 101):
		_survey.share = n / 100.0
		_ticks(1)
	_ticks(60)
	assert_true(_heard.is_empty())
	assert_false(GameState.flags.has("wren_steps"))


func test_during_story_or_flight_only_a_new_crossing_can_speak() -> void:
	_yard.objectives.step = 0
	_ticks(1)
	_survey.share = 0.51
	_ticks(2)
	_yard.objectives.step = 1
	_ticks(60)
	assert_true(_heard.is_empty())
	_reload_at(0.509)
	_cross()
	_survey.hop.flying = true
	_ticks(1)
	_survey.share = 0.59
	_survey.hop.flying = false
	_ticks(60)
	assert_true(_heard.is_empty())
	assert_false(GameState.flags.has("wren_steps"))


func test_only_newest_crossing_survives_blocked_speech() -> void:
	Settings.subtitles_enabled = false
	_ticks(1)
	for n: int in range(51, 60):
		_survey.share = n / 100.0
		_ticks(6)
	Settings.subtitles_enabled = true
	GameState.flags["signal_tower"] = 0
	_ticks(60)
	assert_true(_heard.is_empty())
	assert_false(GameState.flags.has("wren_steps"))
	GameState.flags["signal_tower"] = 1
	_ticks(120)
	assert_eq(_heard, [tr(str(_radio._cues[1].line))])
	assert_eq(GameState.flags.get("wren_steps", []), ["late_radio_ochre_59"])


func test_film_race_chat_and_directions_have_priority() -> void:
	_cross()
	var film := Node.new()
	_yard.add_child(film)
	film.add_to_group(StoryScene.FILMS)
	_ticks(60)
	film.free()
	Subtitles.race_hold(true)
	_ticks(60)
	Subtitles.race_hold(false)
	Subtitles.chat_up = true
	_ticks(60)
	Subtitles.chat_up = false
	assert_true(_heard.is_empty())
	assert_false(GameState.flags.has("wren_steps"))
	_ticks(32)
	assert_eq(_yard.wren.queued(), 1)
	_yard.wren.speak("Directions")
	_ticks(1)
	assert_eq(_heard, ["Directions"])
	assert_false(GameState.flags.has("wren_steps"))
	_ticks(120)
	assert_eq(_heard, ["Directions", tr(str(_radio._cues[0].line))])
	assert_true(FIRST in GameState.flags.get("wren_steps", []))


func test_radio_windows_and_stable_keys() -> void:
	var keys := {}
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		var goals := PlanetSteps.goals([], planet)
		var cues := LateRadio.schedule(planet, goals)
		# Anvil’s data travels separately. Check its real rows
		# when installed, and the two-line shape below in isolation.
		if planet == "anvil" and not goals.any(func(g: Dictionary) -> bool: return g.has("radio_at")):
			continue
		assert_eq(cues.size(), 7 if planet == "anvil" else 6, planet)
		var previous := 0.5
		for cue: Dictionary in cues:
			assert_gt(float(cue.at), previous, planet)
			assert_lt(float(cue.at), 1.0, planet)
			assert_false(keys.has(cue.key), str(cue.key))
			keys[cue.key] = true
			previous = float(cue.at)
	var paired := LateRadio.schedule("anvil", [
		{"type": "planet_pct", "radio": true, "radio_at": [0.51, 0.58], "lines": ["one", "two"]},
		{"type": "planet_pct", "lines": ["ordinary"]},
		{"type": "planet_pct", "radio": true, "radio_at": [0.80], "lines": []},
		{"type": "stat", "radio": true, "radio_at": [0.90], "lines": ["skip"]}])
	assert_eq(paired.size(), 2)
	assert_eq(paired[1].key, "late_radio_anvil_58")


func test_switching_away_between_poll_and_speech_keeps_the_crossing() -> void:
	_cross()
	InputGuard.away = true
	_ticks(60)
	assert_true(_heard.is_empty())
	assert_eq(_yard.wren.queued(), 0)
	assert_false(FIRST in GameState.flags.get("wren_steps", []))
	InputGuard.away = false
	_ticks(32)
	assert_true(_heard.is_empty(), "eight quiet seconds back in front")
	_ticks(1)
	assert_eq(_heard, [tr(str(_radio._cues[0].line))])
	assert_true(FIRST in GameState.flags.get("wren_steps", []))
