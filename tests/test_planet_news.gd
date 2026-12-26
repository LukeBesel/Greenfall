extends GutTest
## Synthetic reports, real WREN gate and subtitle bar, in tree order.

const FIRST := "news_verdance_1"
const SECOND := "news_verdance_2"
const BLOCKERS := ["planet", "chart", "flags", "story", "flight", "hop", "film", "race", "menu", "chat",
	"ending", "yard", "favour", "parcel", "receiver"]
const REPORTS := {"planets": {
	"verdance": [
		{"id": "news_verdance_3", "from": "rime", "text": "Hidden until charted."},
		{"id": "news_verdance_4", "from": "verdance", "text": "Wrong source."},
		{"id": "news_verdance_5", "from": "missing", "text": "Unknown."},
		{"id": FIRST, "from": "ochre", "text": "First report."},
		{"id": SECOND, "from": "ochre", "text": "Second report."}],
	"ochre": [{"id": "news_ochre_1", "from": "verdance", "text": "Wrong destination."}]}}


class Yard extends Node3D:
	var orbit: SliceOrbit
	var objectives: Objectives
	var goals: Goals
	var wren: Wren
	var patch: Patch
	var launching := false
	var building := false


class Card extends Objectives:
	var work: Dictionary = {}

	func _launch_work(_id: String) -> Dictionary:
		return work


class RimeFun extends Node:
	var pieces: Dictionary = {}


class Pennant extends Node:
	var _key := "lamps"


var _old: Array
var _yard: Yard
var _sites: OrbitSites
var _card: Card
var _bar: Subtitles
var _radio: PlanetNews
var _heard: Array[String] = []
var _was_away: bool


func before_each() -> void:
	_was_away = InputGuard.away
	InputGuard.away = false
	_old = [GameState.flags, GameState.stats, GameState.orbit, CradleMode.profile, CradleMode.persist,
		PlanetCfg.current, Subtitles.current, Subtitles.film_holds_toasts, Subtitles.race_holds, Subtitles.chat_up,
		Settings.subtitles_enabled, Settings.subtitle_hold, SaidLately.lines.duplicate(), Contracts.auto_accept,
		WorldParcels.offer, MuseumGuide.offer]
	GameState.flags = {"signal_tower": 1, "wren_briefed": true}
	GameState.stats = {}
	GameState.orbit = {}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = "verdance"
	Homeward.state()["seen"] = ["ochre"]
	Subtitles.film_hold(false)
	Subtitles.race_hold(false)
	Subtitles.chat_up = false
	Settings.subtitles_enabled = true
	Settings.subtitle_hold = 1.0
	Contracts.auto_accept = true
	WorldParcels.offer = false
	MuseumGuide.offer = false
	_mount()


func after_each() -> void:
	InputGuard.away = _was_away
	_yard.free()
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.orbit = _old[2]
	CradleMode.profile = _old[3]
	CradleMode.persist = _old[4]
	PlanetCfg.current = _old[5]
	Subtitles.current = _old[6]
	Subtitles.film_holds_toasts = _old[7]
	Subtitles.race_holds = _old[8]
	Subtitles.chat_up = _old[9]
	Settings.subtitles_enabled = _old[10]
	Settings.subtitle_hold = _old[11]
	SaidLately.lines = _old[12]
	Contracts.auto_accept = _old[13]
	WorldParcels.offer = _old[14]
	MuseumGuide.offer = _old[15]


func _mount() -> void:
	_heard.clear()
	_yard = Yard.new()
	add_child(_yard)
	_yard.orbit = autofree(SliceOrbit.new())
	_yard.orbit.w = _yard
	_sites = autofree(OrbitSites.new())
	_sites.hop = autofree(HubHop.new())
	_yard.orbit.sites = _sites
	_card = autofree(Card.new())
	_card.chain = [{"id": "last"}]
	_card.world = _yard
	_card.step = 1
	_yard.objectives = _card
	_yard.wren = Wren.new()
	_yard.wren.world = _yard
	_yard.add_child(_yard.wren)
	_yard.wren.set_process(false)
	_radio = _yard.wren.get_node("PlanetNews") as PlanetNews
	_radio._read(REPORTS)
	_radio.set_process(false)
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_bar.set_process(false)
	_yard.wren.line_out.connect(_bar.show_line)
	_yard.wren.line_out.connect(func(line: String, _stage: int) -> void: _heard.append(line))


func _reload() -> void:
	var saved := JSON.stringify(GameState.flags)
	_yard.free()
	GameState.flags = JSON.parse_string(saved)
	_mount()


func _ticks(seconds: int) -> void:
	for _second: int in seconds:
		_yard.wren._process(1.0)
		_radio._process(1.0)
		_bar._process(1.0)


func _queue() -> void:
	_radio._wait = 1.0
	_ticks(1)
	assert_eq(_yard.wren.queued(), 1)
	assert_true(_heard.is_empty())
	assert_false(GameState.flags.has("wren_steps"))


func test_missing_or_malformed_reports_disable_polling() -> void:
	for data: Dictionary in [{}, {"planets": []}, {"planets": {"verdance": [null, {}, {"id": 2}]}}]:
		_radio._read(data)
		assert_false(_radio.is_processing())
		_radio._process(3600.0)
	assert_eq(_yard.wren.queued(), 0)


func test_five_minutes_after_story_then_eleven_between_actual_starts() -> void:
	_card.step = 0
	_ticks(310)
	assert_true(_heard.is_empty())
	_card.step = 1
	_ticks(299)
	assert_eq(_yard.wren.queued(), 0)
	_ticks(1)
	assert_eq(_yard.wren.queued(), 1)
	assert_false(GameState.flags.has("wren_steps"))
	_ticks(1)
	assert_eq(_heard, ["First report."])
	assert_eq(_bar.starts_total, 1)
	assert_eq(_bar._cur.get("line"), "First report.")
	assert_eq(GameState.flags.get("wren_steps"), [FIRST])
	_ticks(659)
	assert_eq(_heard.size(), 1)
	_ticks(1)
	assert_eq(_heard, ["First report.", "Second report."])
	assert_eq(GameState.flags.get("wren_steps"), [FIRST, SECOND])


func test_continue_discards_a_pending_call_and_keeps_only_spoken_ids() -> void:
	_queue()
	_reload()
	_ticks(299)
	assert_eq(_yard.wren.queued(), 0)
	_ticks(2)
	assert_eq(_heard, ["First report."])
	_reload()
	_ticks(301)
	assert_eq(_heard, ["Second report."])
	_reload()
	_ticks(301)
	assert_true(_heard.is_empty())
	Homeward.state()["seen"] = ["ochre", "tidewell", "rime"]
	_ticks(61)
	assert_eq(_heard, ["Hidden until charted."])


func test_directions_take_the_slot_and_mute_does_not_spend_the_report() -> void:
	_queue()
	_yard.wren.speak("Directions")
	_ticks(1)
	assert_eq(_heard, ["Directions"])
	Settings.subtitles_enabled = false
	_ticks(25)
	Settings.subtitles_enabled = true
	GameState.flags["signal_tower"] = 0
	_ticks(15)
	assert_false(GameState.flags.has("wren_steps"))
	GameState.flags["signal_tower"] = 1
	_ticks(9)
	assert_eq(_yard.wren.queued(), 0)
	_ticks(2)
	assert_eq(_heard, ["Directions", "First report."])


func test_a_call_rechecks_its_world_and_source_before_speaking(block: String = use_parameters(BLOCKERS)) -> void:
	_queue()
	match block:
		"planet":
			PlanetCfg.current = "ochre"
		"chart":
			Homeward.state()["seen"] = []
		"flags":
			GameState.flags = GameState.flags.duplicate(true)
		"story":
			_card.step = 0
		"flight":
			_yard.launching = true
		"hop":
			_sites.hop.flying = true
		"film":
			_yard.add_to_group(StoryScene.FILMS)
		"race":
			Subtitles.race_hold(true)
		"menu":
			_bar._under_screen = true
		"chat":
			Subtitles.chat_up = true
		"ending":
			_card._home_route = {"id": "home_launch", "type": "ending"}
		"yard":
			_sites.purpose = autofree(HubPurpose.new())
			_sites.purpose.site = 2
		"favour":
			_yard.add_to_group(&"town_favour_busy")
		"parcel":
			WorldParcels.offer = true
		"receiver":
			_yard.wren.line_out.disconnect(_bar.show_line)
	_ticks(1)
	assert_true(_heard.is_empty(), block)
	assert_eq(_yard.wren.queued(), 0, block)
	assert_false(GameState.flags.has("wren_steps"), block)


func test_trails_and_requests_wait_but_an_automatic_board_does_not_silence_the_radio() -> void:
	_yard.goals = autofree(Goals.new())
	_yard.goals.chain = [{"id": "pct_17", "type": "planet_pct", "trail": "puzzle"}]
	_radio._wait = 1.0
	_ticks(12)
	_yard.goals.chain[0].erase("trail")
	_card.work = {"cue": "request"}
	_ticks(12)
	_card.work = {"cue": "claim", "requests": true}
	_ticks(12)
	_card.work = {}
	GameState.flags["contracts"] = {"slots": [{"state": "active"}]}
	Contracts.auto_accept = false
	_ticks(12)
	assert_true(_heard.is_empty())
	assert_eq(_yard.wren.queued(), 0)
	Contracts.auto_accept = true
	_ticks(11)
	assert_eq(_heard, ["First report."])


func test_favours_stop_at_their_own_yard_or_when_done() -> void:
	_radio._here = "anvil"
	GameState.flags["anvil_fun"] = {"favours": {"3": {"begun": true}}}
	assert_true(_radio._favour(3))
	assert_false(_radio._favour(4))
	GameState.flags.anvil_fun.favours["3"]["done"] = true
	assert_false(_radio._favour(3))
	_radio._here = "tidewell"
	GameState.flags["tw_fun"] = {"favours": {"open": "crab"}}
	assert_true(_radio._favour(1))
	GameState.flags.tw_fun.favours["open"] = ""
	assert_false(_radio._favour(1))
	_radio._here = "rime"
	var host := RimeFun.new()
	_yard.add_child(host)
	host.add_to_group("planet_fun")
	var note := Pennant.new()
	host.add_child(note)
	host.pieces["favours"] = note
	GameState.flags["rime_fun_favours"] = {"lamps": {"row": [1, 0, 2]}}
	assert_true(_radio._favour(3))
	note._key = ""
	assert_false(_radio._favour(4))


func test_neither_the_first_wait_nor_a_queued_report_is_spent_away() -> void:
	InputGuard.away = true
	_ticks(310)
	assert_eq(_radio._wait, PlanetNews.FIRST_S)
	assert_true(_heard.is_empty())
	InputGuard.away = false
	_queue()
	InputGuard.away = true
	_ticks(15)
	assert_eq(_yard.wren.queued(), 0)
	assert_false(GameState.flags.has("wren_steps"))
	InputGuard.away = false
	_ticks(10)
	assert_true(_heard.is_empty())
	_ticks(1)
	assert_eq(_heard, ["First report."])
	assert_eq(GameState.flags.get("wren_steps"), [FIRST])
