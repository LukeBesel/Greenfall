extends GutTest
## O137 (Opus queue): the ending with an outstanding restoration letter from a world whose crews
## finished it while Lumi was away. Production calls only (HomewardDirector, Homeward, Wren,
## Objectives, Codex); the scenes are the minimal fixtures tests/test_homeward.gd uses. A world
## finished by its crews is only recorded when Lumi lands there (RemoteProgress.arrive ->
## HomewardDirector.check_soon -> record_survey), so the "letter" is that world's restored beat
## (toast + "Intercepted" document + Codex) and, for the fifth world, the five-worlds report
## (Homeward.SYSTEM_VOICE_DUE).

var _keep: Array
var _profile: Dictionary
var _log: Array[String] = []


## The same minimal landing world as tests/test_homeward.gd.
class LandingWorld extends Node3D:
	var launching := false
	var patch: Node3D
	var wren: Wren
	var orbit := SliceOrbit.new()
	var interactables := Interactables.new()


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world,
		GameState.districts, GameState.current_hub, SaveManager.slot, Economy.planet.get("name", "Verdance")]
	_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	DevHooks.args["open-planets"] = true
	_log = []
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	Homecoming.playing = false
	DevHooks.args.erase("open-planets")
	Homeward.hud_override = -1.0
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]
	SaveManager.slot = _keep[6]
	Economy.planet["name"] = _keep[7]


func _on_toast(text: String, kind: String) -> void:
	if kind == "story":
		_log.append("toast:" + text)


func _director(pid: String) -> HomewardDirector:
	var yard: LandingWorld = add_child_autofree(LandingWorld.new())
	yard.add_child(yard.orbit)
	yard.add_child(yard.interactables)
	var sites: OrbitSites = autofree(OrbitSites.new())
	yard.orbit.sites = sites
	sites.sm = autofree(SiteManager.new())
	sites.sm.planet_id = pid
	sites.purpose = HubPurpose.new()
	sites.purpose.planet = pid
	yard.add_child(sites.purpose)
	sites.purpose.set_process(false)
	sites.purpose._build_ui()
	yard.wren = Wren.new()
	yard.wren.world = yard
	yard.add_child(yard.wren)
	yard.wren.set_process(false)
	yard.wren.line_out.connect(func(text: String, _stage: int) -> void: _log.append("wren:" + text))
	var show := HomewardDirector.new()
	show.world = yard
	yard.add_child(show)
	show.set_process(false)
	GameState.flags["signal_tower"] = 2
	return show


## Four worlds restored by hand; Rime (k=3) at 98% stored, its crews finished the rest unwatched.
func _rime_finished_remotely() -> void:
	Homeward.state()["drive"] = 6
	for i: int in Homeward.planets().size():
		if i > 0:
			Homeward.make_planet_world(i)
		Homeward.state()["pct"][Homeward.planet_def(i).id] = 0.98 if i == 3 else 1.0
		Homeward.grant_techs(i)
		Homeward.mark_beat(StoryArc.exit_beat(i))
		if i > 0 and i != 3:
			Homeward.mark_beat("%s_restored" % Homeward.planet_def(i).id)
	Homeward.mark_beat(Homeward.GREEN_LOG)
	Homeward.mark_beat(Homeward.GREEN_SHOWN)


func _continue() -> void:
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))


func _rime_letter() -> String:
	var doc: Dictionary = Homeward.cfg()["docs"]["rime_restored"]
	return "toast:" + tr("Intercepted: %s") % tr(str(doc["title"]))


func _five_line() -> String:
	return "wren:" + tr("I left one light on for you, Lumi. You lit up five whole worlds.")


func _speak(show: HomewardDirector, s: float = 1.0) -> void:
	show._pump()
	show.world.wren._process(s)


## Baseline: landing on the remotely finished world in a quiet moment delivers its letter there,
## once, then the five-worlds report on the same world; neither repeats on the way home.
func test_quiet_landing_delivers_the_remote_letter_once_then_the_five_report_at_home() -> void:
	_rime_finished_remotely()
	CradleMode.profile["current"] = 3
	assert_false(Homeward.all_restored(), "crew work is only an estimate until Lumi lands")
	assert_ne(Homeward.drive_blocker(true), "", "the Mk VII waits for the landing")
	var rime := _director("rime")
	rime.record_survey(1.0)  # what check_soon after RemoteProgress.arrive records
	assert_true(Homeward.all_restored())
	assert_true(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))
	assert_true(Homeward.beat_done("rime_restored"))
	assert_true(Codex.is_unlocked("homeward:rime_restored"))
	rime.world.wren._process(1.0)
	rime.record_survey(1.0)
	_speak(rime)
	assert_eq(_log.count(_rime_letter()), 1, "the letter once: %s" % str(_log))
	assert_eq(_log.filter(func(l: String) -> bool: return l.contains(Homeward.planet_name(3)) and l.contains("%")).size(), 1, "one restored toast with relic and pick")
	# The five-worlds report is not tied to Verdance: it follows the letter on Rime itself.
	assert_eq(_log.slice(0, 3), [_log[0], _rime_letter(), _five_line()] as Array[String], "toast, letter, then the report")
	assert_true(_log[0].contains(Homeward.planet_name(3)))
	var picks := Homeward.picks()
	rime.world.free()
	_continue()
	CradleMode.profile["current"] = 0
	var home := _director("verdance")
	home._restore_records()
	OrbitSites.of(home.world).sm.nearest = 0
	_speak(home)
	_speak(home, 20.0)
	assert_eq(_log.count(_five_line()), 1, "not repeated at home")
	assert_true(Homeward.buy_drive(Homeward.at_home_site(home.world)))
	home._build_bed(home.world, Transform3D.IDENTITY)
	home._use_bed()
	_speak(home, 20.0)
	_speak(home, 20.0)
	assert_eq(_log.count(_rime_letter()), 1, "no second letter on the way home")
	assert_eq(_log.count(_five_line()), 1)
	assert_eq(Homeward.picks(), picks)
	gut.p("order: %s" % str(_log))


## F1: Lumi lands only to bank the crews' work and opens the map / boards at once. The survey is
## recorded (pct 1.0, relic, pick, five-worlds report) but the restored beat waits for a quiet
## moment that never comes in this scene. Nothing re-queues it on the next world.
func test_boarding_before_a_quiet_moment_drops_the_remote_letter_for_good() -> void:
	_rime_finished_remotely()
	CradleMode.profile["current"] = 3
	var picks := Homeward.picks()
	var rime := _director("rime")
	rime.world.launching = true  # OrbitSites._begin_launch: record_survey with launching set
	rime.record_survey(1.0)
	assert_true(Homeward.restored(3))
	assert_eq(Homeward.picks(), picks + 1, "the pick is granted")
	assert_true(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))
	assert_false(Homeward.beat_done("rime_restored"), "letter still owed when the scene leaves")
	rime.world.free()  # travel_to_planet changes scene; the director queue dies with it
	_continue()
	CradleMode.profile["current"] = 0
	var home := _director("verdance")
	home._restore_records()
	assert_true(Codex.is_unlocked("homeward:rime_restored"), "the Codex keeps the document")
	OrbitSites.of(home.world).sm.nearest = 0
	for i: int in 4:
		_speak(home, 20.0)
	assert_eq(_log.count(_five_line()), 1, "the five report still arrives")
	assert_true(Homeward.buy_drive(Homeward.at_home_site(home.world)))
	home._build_bed(home.world, Transform3D.IDENTITY)
	home._use_bed()
	for i: int in 3:
		_speak(home, 20.0)
	# Observed on base: no letter toast, no "Rime is restored ... Relic ... Heirloom pick +1" toast,
	# and the beat stays unmarked for the rest of the save.
	assert_eq(_log.count(_rime_letter()), 0, "base drops the notice (F1)")
	assert_false(Homeward.beat_done("rime_restored"), "base never marks the beat (F1)")
	var restored_toasts := _log.filter(func(l: String) -> bool: return l.contains(Homeward.planet_name(3)) and l.contains("%"))
	assert_eq(restored_toasts.size(), 0, "base never shows Rime's relic and pick toast (F1)")
	gut.p("order: %s" % str(_log))


## Fast E-E at the bed with the five report still pending: the invitation replaces it; nothing of
## the report speaks during the Homecoming (Homecoming.playing) or after it (done).
func test_pending_report_never_speaks_over_or_after_the_homecoming() -> void:
	_rime_finished_remotely()
	CradleMode.profile["current"] = 3
	var rime := _director("rime")
	rime.world.launching = true
	rime.record_survey(1.0)
	rime.world.free()
	_continue()
	CradleMode.profile["current"] = 0
	var home := _director("verdance")
	home._restore_records()
	OrbitSites.of(home.world).sm.nearest = 0
	GameState.flags["signal_tower"] = 0  # no working mast yet: the report waits
	home._pump()
	assert_eq(home.world.wren.queued(), 0)
	GameState.flags["signal_tower"] = 2
	assert_true(Homeward.buy_drive(Homeward.at_home_site(home.world)))
	home._build_bed(home.world, Transform3D.IDENTITY)
	home._use_bed()
	assert_true(HomewardDirector.home_ready(home.world))
	# The launch: the director's pump sees the film.
	Homecoming.playing = true
	for i: int in 3:
		_speak(home, 20.0)
	assert_false(_log.has(_five_line()), "nothing over the film")
	# Homecoming.play: launched, done, profile save; then the film ends.
	Homeward.state()["launched"] = true
	Homeward.state()["done"] = true
	GameState.flags["bloom_finale_seen"] = true
	GameState.flags["credits_seen"] = true
	Homecoming.playing = false
	for i: int in 3:
		_speak(home, 20.0)
	assert_false(_log.has(_five_line()), "no stale report in postgame")
	assert_false(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE), "the report is retired, not left pending")
	var invite := "wren:" + tr("The last seed is in. I kept the light on for you, Lumi. Come home.")
	assert_lte(_log.count(invite), 1)
	assert_eq(Objectives.home_route(true), {}, "no home route card after the ending")
	gut.p("order: %s" % str(_log))


## Interrupted ending: kill at takeoff (launched, not done) and kill in O009's window (profile
## done, world not saved). The pending report and the letter's Codex entry after Continue.
func test_interrupted_ending_with_the_report_pending_then_continue() -> void:
	for window: String in ["takeoff", "o009_done_window"]:
		CradleMode.profile = CradleMode.default_profile()
		GameState.flags = {}
		_log.clear()
		_rime_finished_remotely()
		CradleMode.profile["current"] = 3
		var rime := _director("rime")
		rime.world.launching = true
		rime.record_survey(1.0)
		rime.world.free()
		_continue()
		CradleMode.profile["current"] = 0
		Homeward.state()["drive"] = 7
		Homeward.state()["launched"] = true  # Homecoming.play's first Homeward.save
		GameState.flags["home_last_seed"] = true  # _begin_launch's world save
		if window == "o009_done_window":
			Homeward.state()["done"] = true
			CradleMode.profile["unlocked"] = true
		assert_true(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE), "%s: the report was still pending at launch" % window)
		_continue()
		var world_flags: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))
		GameState.flags = world_flags
		var home := _director("verdance")
		home._restore_records()
		OrbitSites.of(home.world).sm.nearest = 0
		for i: int in 3:
			_speak(home, 20.0)
		assert_false(_log.has(_five_line()), "%s: no report after Continue" % window)
		assert_false(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE), "%s: retired" % window)
		assert_true(Codex.is_unlocked("homeward:rime_restored"), "%s: the document survives" % window)
		assert_false(Homeward.beat_done("rime_restored"), "%s: the notice is still never shown (F1)" % window)
		if window == "takeoff":
			assert_true(HomewardDirector.home_ready(home.world), "takeoff: the ending replays")
		else:
			assert_false(HomewardDirector.home_ready(home.world), "O009 F1: done without finale, no replay")
			assert_false(GameState.flags.get("bloom_finale_seen", false))
		home.world.free()


## F2 (real game: tools/opus/o137/letter_probe.gd): E-E at the bed posts the planting toast, the
## takeoff's film hold keeps it, and it is the first thing on the bar after the credits, asking for
## a launch that no longer exists. Base keeps every held toast; this pins that behaviour.
func test_planting_toast_held_by_the_launch_comes_back_after_the_ending() -> void:
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	var text := Objectives.glyphs(tr("The last seed is in the ground. Everything is ready. Press {interact} again here to launch home."))
	bar.queue_toast(text, "story")
	Subtitles.film_hold(true)  # HubHop._board at takeoff
	assert_eq(bar.current_text(), "")
	Homeward.state()["done"] = true  # Homecoming.play
	Subtitles.film_hold(false)  # Cine.end / HubHop release, before the credits
	bar._flush_held_toasts()
	var shown := bar.current_text()
	for q: Dictionary in bar._queue:
		shown += " " + str(q.get("text", ""))
	assert_true(shown.contains(Objectives.glyphs(tr("Press {interact} again here to launch home."))) or shown.begins_with(text.substr(0, 20)),
		"base: the stale launch instruction returns after the ending (F2): '%s'" % shown)
	assert_false(HomewardDirector.home_ready(null))
