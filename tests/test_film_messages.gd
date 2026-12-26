extends GutTest
## Count actual starts and final-page receipts on the live bar. The tree
## normally visits WREN before the bar (SliceOrbit._build_story).

const STEP := 0.125
const Light := preload("res://planet/planets/anvil/light_words.gd")
const Nine := preload("res://planet/planets/anvil/nine_words.gd")
const Sea := preload("res://planet/planets/tidewell/sea_lines.gd")


class FilmPaper extends Node:
	var opened: Array[String] = []

	func show_doc(doc: Dictionary) -> void:
		opened.append(str(doc["title"]))


class Yard extends Node3D:
	var doc_view: FilmPaper
	var wren: Wren
	var hud: HUD
	var patch: Patch
	var objectives: Objectives
	var orbit: SliceOrbit
	var first_seed: FirstSeed
	var launching := false


var _old: Array
var _yard: Yard
var _bar: Subtitles
var _home: HomewardDirector
var _done: Array[String] = []


func before_each() -> void:
	_old = [CradleMode.profile, CradleMode.persist, GameState.flags, GameState.stats, PlanetCfg.current,
		Subtitles.current, Subtitles.film_holds_toasts, Subtitles.race_holds, Settings.subtitles_enabled,
		Settings.subtitle_hold, SaidLately.lines.duplicate(), CradleMode.unsaved]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {"signal_tower": 1}
	GameState.stats = {}
	Subtitles.film_hold(false)
	Subtitles.race_hold(false)
	Settings.subtitles_enabled = true
	Settings.subtitle_hold = 1.0
	_done.clear()
	_yard = add_child_autofree(Yard.new())
	_yard.hud = autofree(HUD.new())
	# The gameplay HUD normally mounts this control in its bottom strip.
	# Give it a hidden parent here so its own children also leave with the yard.
	var mount := Control.new()
	_yard.add_child(mount)
	mount.hide()
	mount.add_child(_yard.hud.now_playing)
	EventBus.toast.connect(_yard.hud.show_toast)
	_yard.wren = Wren.new()
	_yard.wren.world = _yard
	_yard.add_child(_yard.wren)
	_yard.wren.set_process(false)
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_bar.set_process(false)
	_yard.wren.line_out.connect(_bar.show_line)
	_bar.line_done.connect(func(speaker: String) -> void: _done.append(speaker))
	_home = autofree(HomewardDirector.new())
	_home.world = _yard


func after_each() -> void:
	EventBus.toast.disconnect(_yard.hud.show_toast)
	CradleMode.profile = _old[0]
	CradleMode.persist = _old[1]
	GameState.flags = _old[2]
	GameState.stats = _old[3]
	PlanetCfg.current = _old[4]
	Subtitles.current = _old[5]
	Subtitles.film_holds_toasts = _old[6]
	Subtitles.race_holds = _old[7]
	Settings.subtitles_enabled = _old[8]
	Settings.subtitle_hold = _old[9]
	SaidLately.lines = _old[10]
	CradleMode.unsaved = _old[11]


func _land(k: int) -> void:
	for i: int in range(1, k + 1):
		Homeward.make_planet_world(i)
	CradleMode.profile["current"] = k
	PlanetCfg.current = str(Homeward.planet_def(k)["id"])


func _tick() -> void:
	_yard.wren._process(STEP)
	_bar._process(STEP)


func _read(order: Array, earlier: int = 0) -> Array[String]:
	_done.clear()
	var got: Array[String] = []
	var started: Array[String] = []
	var last := -100
	for frame: int in 2000:
		if _bar.starts_total != earlier + got.size():
			assert_eq(_bar.starts_total, earlier + got.size() + 1)
			assert_gte((frame - last) * STEP, 8.0, "starts at frames %d and %d" % [last, frame])
			last = frame
			started.append(str(_bar._cur["speaker"]))
			got.append(str(_bar._cur.get("line", _bar._cur.get("notice", _bar.current_text()))))
		if _done.size() >= order.size() and _yard.wren.queued() == 0 and _bar.story_toast_ready():
			break
		_tick()
	assert_eq(got.size(), order.size())
	var wanted: Array[String] = []
	wanted.assign(order)
	assert_eq(started, wanted, "first page of each message in priority order")
	assert_eq(_done, wanted, "last page of each message in priority order")
	return got


func _begin() -> Cine:
	var c := Cine.new()
	c.world = _yard
	_yard.add_child(c)
	c.begin()
	_tick()
	return c


func _end_film(c: Cine) -> void:
	c._restore()
	c._release_rewards()
	c.free()


func test_every_first_landing(k: int = use_parameters([0, 1, 2, 3, 4])) -> void:
	_land(k)
	var hop: HubHop = autofree(HubHop.new())
	hop._holding_radio = true
	Subtitles.film_hold(true)
	_tick()
	EventBus.toast.emit("Yard task complete", "goal")
	hop._release_radio()
	_bar.hush(3.0)  # the town title
	_home._arrival_beat(k)
	var expected := StoryArc.arrive_lines(k)
	var order: Array[String] = []
	for _line: String in expected:
		order.append("wren")
	if k > 0:
		order.append("toast:story")
		expected.append(_home._codex_notice(Homeward.cfg()["docs"][PlanetCfg.current + "_arrive"]))
	order.append("toast:goal")
	expected.append("Yard task complete")
	assert_eq(_read(order), expected, "welcome before the optional memo, each once")


func test_welcome_waiting_for_the_tower_still_gets_a_turn() -> void:
	_land(3)
	GameState.flags.erase("signal_tower")
	_home._arrival_beat(3)
	_read(["toast:story"])
	for i: int in 320:
		_tick()
	GameState.flags["signal_tower"] = 1
	_home.signal_up()
	assert_eq(_read(["wren", "wren", "wren"], 1), StoryArc.arrive_lines(3))  # two story lines and the scale rate


func test_every_finish_and_look_back(k: int = use_parameters([0, 1, 2, 3, 4])) -> void:
	_land(k)
	Homeward.state()["pct"][PlanetCfg.current] = 1.0
	var film := _begin()
	EventBus.toast.emit("The last task", "goal")
	_end_film(film)
	_home._moment_over(k)
	var order: Array[String] = []
	if k > 0:
		assert_true(Homeward.beat_done(PlanetCfg.current + "_restored"), "recorded before the radio dispatches")
		order.append("wren")
		if k == 2:
			Sea.say(_yard, k, "finish")
			for _line: String in StoryArc._lines(k, "finish"):
				order.append("wren")
	order.append("toast:story")  # restoration and relic
	if k > 0:
		order.append("toast:story")  # the letter
	order.append("toast:goal")
	var words := _read(order)
	if words.size() == order.size():
		assert_string_contains(words[order.find("toast:story")], Homeward.planet_name(k))
		if k > 0:
			var letter: Dictionary = Homeward.cfg()["docs"][PlanetCfg.current + "_restored"]
			assert_eq(words[-2], tr("Intercepted: %s") % tr(str(letter["title"])))
		assert_eq(words[-1], "The last task")


func test_paper_does_not_cover_a_spoken_return_or_get_lost_behind_a_map() -> void:
	_land(3)
	_end_film(_begin())
	var page := FilmPaper.new()
	_yard.add_child(page)
	_yard.doc_view = page
	_home.map = autofree(SystemMap.new())
	_yard.wren.speak("The crew at Drill Camp has left a lamp burning for you, Lumi.")
	_home._queue_letter({"title": "Rime"})
	_home._turn_letter(3.0)  # the old deadline, with a line still due
	assert_true(page.opened.is_empty())
	_tick()
	assert_true(_bar.is_busy("wren"))
	_home._turn_letter(STEP)
	assert_true(page.opened.is_empty())
	_home.map.is_open = true
	for frame: int in 160:
		_tick()
		_home._turn_letter(STEP)
	assert_true(page.opened.is_empty())
	assert_true(_home._opening_letter)
	_home.map.is_open = false
	_home._turn_letter(STEP)
	_home._turn_letter(4.0)
	assert_eq(page.opened, ["Rime"] as Array[String])
	assert_false(_home._opening_letter)
	assert_true(_home._letters.is_empty())


func test_finish_without_a_tower_does_not_wait_for_wren() -> void:
	_land(3)
	GameState.flags.erase("signal_tower")
	Homeward.state()["pct"][PlanetCfg.current] = 1.0
	_end_film(_begin())
	_home._moment_over(3)
	assert_eq(_bar.starts_total, 1)
	_read(["toast:story", "toast:story"])


func test_late_speech_leaves_an_open_notice_together(stay: float = use_parameters([1.0, 2.0])) -> void:
	Settings.subtitle_hold = stay
	_end_film(_begin())
	var notice := "The yard is open. The last crew has put all the glass back in the windows of the greenhouse."
	assert_gte(Subtitles.chunks(notice).size(), 2)
	EventBus.toast.emit(notice, "story")
	assert_eq(_bar.starts_total, 1)
	_yard.wren.speak("The road is clear.")
	assert_eq(_read(["toast:story", "wren"]), [notice, "The road is clear."] as Array[String])


func test_home_light_keeps_its_four_cues_then_spaces_the_waiting_radio() -> void:
	_land(4)
	var film := _begin()
	for key: String in ["rings", "white", "far", "end"]:
		film.wren(tr(str(Light.FILM[key])))
		for tick: int in 160:
			_tick()
			if not _bar.is_busy():
				break
		assert_false(_bar.hushed(), "the film still owns the timing")
	assert_eq(_bar.starts_total, 4)
	EventBus.toast.emit("Job complete", "goal")
	EventBus.toast.emit("Letter received", "story")
	_yard.wren.speak("The next job.")
	_yard.wren.speak("The next place.")
	_end_film(film)
	EventBus.toast.emit(tr(Light.LIT), "reward")  # a cut reward, never a fifth cue
	assert_eq(_read(["wren", "wren", "toast:story", "toast:goal"], 4),
		["The next job.", "The next place.", "Letter received", "Job complete"] as Array[String])


func _two_short_messages() -> void:
	var previous := _bar.starts_total
	_yard.wren.speak("Back at the bench.")
	_yard.wren.speak("All clear.")
	assert_eq(_read(["wren", "wren"], previous), ["Back at the bench.", "All clear."] as Array[String])


func test_more_cine_returns(scene: String = use_parameters(["load_42", "answer", "hall", "lake_voice",
		"engine_nine", "homecoming", "cradle", "core_25", "core_75", "photos"])) -> void:
	var film := _begin()
	match scene:
		"load_42": film.wren(StoryArc._lines(1, scene)[-1])
		"answer": film.wren(StoryArc._lines(2, scene)[-1])
		"hall", "lake_voice": film.wren(StoryArc._lines(3, scene)[-1])
		"engine_nine": film.wren(Nine.closing()[-1])
		"homecoming": film.wren(str(Homecoming.WINDOW_LINES[-1][0]))
		"cradle":
			var was_playing := CradleAnswers.playing
			CradleAnswers.playing = true
			film.wren(str(CradleAnswers.LINES[-1][0]))
			CradleAnswers.playing = was_playing
		"core_25", "core_75": film.wren("Bloom Core", 1 if scene == "core_25" else 2)
		"photos": film.caption("Album")
	# A skip clears the film's caption, never the waiting gameplay.
	_bar.clear()
	_end_film(film)
	_two_short_messages()


func test_the_old_tv_gives_the_radio_back(broadcast: bool = use_parameters([true, false])) -> void:
	if broadcast:
		var tv: TvBroadcast = autofree(TvBroadcast.new())
		tv._bar = _bar
		tv._lent = true
		tv._waiting = _bar.lend()
		Subtitles.force_low(true)
		_tick()
		tv._release_bar()
	else:
		var vision: VisionPlayer = autofree(VisionPlayer.new())
		vision._covered = true
		vision._holds_toasts = true
		Subtitles.film_hold(true)
		_tick()
		vision._cover_game(false)
	_two_short_messages()


func test_verdance_ending_returns_before_the_notice() -> void:
	var film: VerdanceEnding = autofree(VerdanceEnding.new())
	film.world = _yard
	film._title = autofree(Control.new())
	film._hint = autofree(Label.new())
	var old := [VerdanceEnding.playing, BloomFinale.playing]
	Subtitles.film_hold(true)
	_tick()
	film._restore()
	VerdanceEnding.playing = old[0]
	BloomFinale.playing = old[1]
	EventBus.toast.emit(tr(VerdanceEnding.AFTER_TOAST), "story")
	_bar.queue_line("The next job.", "glim")
	_read(["toast:story", "glim"])


func test_lowered_hud_returns(seed: bool = use_parameters([true, false])) -> void:
	_yard.hud.visible = false
	_yard.first_seed = autofree(FirstSeed.new())
	_yard.first_seed._active = seed
	var old := BloomFinale.playing
	BloomFinale.playing = not seed
	_tick()
	BloomFinale.playing = old
	_yard.first_seed._active = false
	_yard.hud.visible = true
	_two_short_messages()


func test_the_pause_does_not_follow_the_player_into_the_next_film() -> void:
	_end_film(_begin())
	_bar.queue_line("The job.", "glim")
	for tick: int in 64:
		_tick()
		if _bar.hushed():
			break
	assert_true(_bar.hushed())
	var next := _begin()
	assert_false(_bar.hushed())
	_end_film(next)


func test_normal_pace_resumes_after_a_quiet_window() -> void:
	_end_film(_begin())
	for tick: int in 280:
		_tick()
	_bar.queue_line("Ready.", "glim")
	_bar.queue_line("Here.", "wren")
	for tick: int in 63:
		_tick()
	assert_eq(_bar.starts_total, 2, "the extra interval is local to the return")
