extends GutTest
## Run both pollers, WREN and the strip in game seconds. The island and
## flight state are supplied here. No layout, voyage or wall-clock waits.

const Fun := preload("res://planet/planets/tidewell/fun.gd")
const Favours := preload("res://planet/planets/tidewell/fun_favours.gd")
const Words := preload("res://planet/planets/tidewell/fun_favours_words.gd")
const START_S := 13500.0


class Yard extends Node3D:
	var wren: Wren
	var patch: Patch
	var orbit: SliceOrbit
	var launching := false
	var building := false


var _old: Array
var _yard: Yard
var _sites: OrbitSites
var _bar: Subtitles
var _fun: Fun
var _late: LateWorks
var _tick := 0
var _heard: Array[String] = []
var _at: Array[float] = []


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, GameState.orbit, PlanetCfg.current,
		Subtitles.current, Subtitles.film_holds_toasts, Subtitles.race_holds, Subtitles.chat_up,
		Settings.subtitles_enabled, Settings.subtitle_hold, SaidLately.lines.duplicate(),
		Loader.active, InputGuard.away, DevHooks.args.duplicate(), Subtitles._forced_low]
	Loader.active = false
	InputGuard.away = false
	DevHooks.args.erase("museum-here")
	DevHooks.args.erase("tw-fun")
	DevHooks.args["ending-auto"] = true
	GameState.flags = {"signal_tower": 1, "wren_briefed": true, "tw_harbour_answered": true,
		"late_works_open": true, "tw_fun": {"favours": {"clock": 0.0}}}
	GameState.stats = {"time_played": START_S}
	GameState.orbit = {"schema": 1}
	PlanetCfg.current = "tidewell"
	HubPlan.state(6)["woken"] = true
	Subtitles._forced_low = 0
	Subtitles.film_hold(false)
	Subtitles.race_hold(false)
	Subtitles.chat_up = false
	Settings.subtitles_enabled = true
	Settings.subtitle_hold = 1.0
	_heard.clear()
	_at.clear()
	_tick = 0


func after_each() -> void:
	if is_instance_valid(_yard):
		_yard.free()
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.orbit = _old[2]
	PlanetCfg.current = _old[3]
	Subtitles.current = _old[4]
	Subtitles.film_holds_toasts = _old[5]
	Subtitles.race_holds = _old[6]
	Subtitles.chat_up = _old[7]
	Settings.subtitles_enabled = _old[8]
	Settings.subtitle_hold = _old[9]
	SaidLately.lines = _old[10]
	Loader.active = _old[11]
	InputGuard.away = _old[12]
	DevHooks.args = _old[13]
	Subtitles._forced_low = _old[14]


func _mount(site: int) -> void:
	_yard = Yard.new()
	add_child(_yard)
	_yard.orbit = autofree(SliceOrbit.new())
	_yard.orbit.w = _yard
	_sites = autofree(OrbitSites.new())
	_yard.orbit.sites = _sites
	_sites.sm = autofree(SiteManager.new())
	_sites.hop = autofree(HubHop.new())
	_sites.purpose = autofree(HubPurpose.new())
	_sites.purpose.sites = _sites
	_sites.purpose.sm = _sites.sm
	_land(site)
	_yard.patch = Patch.new()
	_yard.add_child(_yard.patch)
	_yard.wren = Wren.new()
	_yard.wren.world = _yard
	_yard.add_child(_yard.wren)
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_yard.wren.line_out.connect(_bar.show_line)
	_yard.wren.line_out.connect(func(line: String, _stage: int) -> void:
		_heard.append(line)
		_at.append(_tick / 10.0))
	var end := HomewardDirector.new()
	end.name = "HomewardDirector"
	end.world = _yard
	end.tbc = autofree(ToBeContinued.new())
	_yard.add_child(end)
	_fun = Fun.new()
	_yard.add_child(_fun)
	_fun.world = _yard
	_fun.lumi = _yard.patch
	_fun.purpose = _sites.purpose
	var fav := Favours.new()
	fav.fun = _fun
	fav.id = "favours"
	_fun.parts[fav.id] = fav
	_fun.add_child(fav)
	_fun.ready_ = true
	_late = LateWorks.new()
	_late.name = "LateWorks"
	_late.world = _yard
	_yard.add_child(_late)


func _land(site: int) -> void:
	_sites.hop.flying = false
	_sites.sm.nearest = site
	_sites.purpose.site = site


func _fly(to: int, arrival_s: float) -> void:
	_sites.hop.flying = true
	_sites.purpose.site = -1
	_sites.sm.nearest = to
	var count := _heard.size()
	_until_s(arrival_s)
	assert_eq(_heard.size(), count, "no call while flying")
	_land(to)


func _reload(site: int) -> void:
	var saved := JSON.stringify([GameState.flags, GameState.stats, GameState.orbit])
	_yard.free()
	var state: Array = JSON.parse_string(saved)
	GameState.flags = state[0]
	GameState.stats = state[1]
	GameState.orbit = state[2]
	_mount(site)


func _until_s(seconds: float) -> void:
	while _tick < roundi(seconds * 10.0):
		_tick += 1
		GameState.stats["time_played"] = START_S + _tick / 10.0
		if _tick % 2 == 0:
			_fun._process(0.2)
		if _tick % 5 == 0:
			_late._process(0.5)
		_yard.wren._process(0.1)
		_bar._process(0.1)


func _works() -> Array[String]:
	var lines: Array[String] = []
	for line: String in LateWorks.planet_cfg()["lines"]:
		lines.append(tr(line))
	return lines


func _request() -> Array[String]:
	return [str(Words.of("bottles")["ask"]) % HubPlan.hub_name("tidewell", 6),
		tr("Look for the orange pennant. There’s a note by the landing pad.")]


func _check_pair(first: Array[String], second: Array[String]) -> void:
	assert_eq(_heard, first + second)
	if _at.size() == 4:
		assert_between(_at[2] - _at[0], 120.0, 122.0, "seconds between the two invitations")
	assert_true(bool(GameState.flags.get(LateWorks.TOLD, false)))
	assert_eq(Fun.state("favours").get("asked", []), ["bottles"])


func test_works_first_at_saltpan_even_across_another_continue() -> void:
	_mount(0)
	_reload(0)
	_until_s(30.0)
	assert_eq(_heard, _works())
	if _at.is_empty():
		return
	assert_almost_eq(_at[0], 6.0, 0.01)
	assert_eq(_bar.starts_total, 2)
	_reload(0)
	_until_s(125.9)
	assert_eq(Fun.state("favours").get("asked", []), [])
	assert_eq(_heard, _works())
	_until_s(170.0)
	_check_pair(_works(), _request())


func test_request_first_and_flight_home_do_not_spend_the_works_invitation() -> void:
	_mount(6)
	_until_s(35.0)
	assert_eq(_heard, _request())
	if _at.is_empty():
		return
	assert_between(_at[0], 8.9, 9.5)
	_fly(0, 44.0)
	_until_s(60.0)
	assert_false(GameState.flags.has(LateWorks.TOLD))
	_reload(0)
	_until_s(_at[0] + 119.9)
	assert_eq(_heard, _request())
	assert_false(GameState.flags.has(LateWorks.TOLD))
	_until_s(170.0)
	_check_pair(_request(), _works())


func test_delay_follows_delivery_when_wren_waits() -> void:
	_mount(0)
	_yard.wren._cooldown = 27.0
	_until_s(10.0)
	assert_true(_heard.is_empty())
	assert_true(_fun._invitation.is_valid())
	_yard.wren.line_started.emit(tr("SIGNAL LOST"), 1)
	assert_eq(_heard, [tr("SIGNAL LOST")])
	assert_true(_fun._invitation.is_valid(), "an unrelated line is not the invitation")
	_heard.clear()
	_at.clear()
	_until_s(26.0)
	assert_true(_heard.is_empty())
	_until_s(146.0)
	assert_false(_fun._invitation.is_valid())
	assert_eq(_heard, _works())
	_until_s(190.0)
	_check_pair(_works(), _request())


func test_flight_across_the_deadline_still_needs_a_settled_island() -> void:
	_mount(0)
	_until_s(118.0)
	assert_eq(_heard, _works())
	_fly(6, 132.0)
	_until_s(140.0)
	assert_eq(_heard, _works())
	_until_s(180.0)
	assert_eq(_heard, _works() + _request())
	if _at.size() == 4:
		assert_between(_at[2], 140.5, 142.0)


func test_a_single_thank_you_keeps_its_turn_and_a_longer_clock_survives() -> void:
	var m := Fun.state("favours")
	m["thanks"] = ["bottles"]
	m["clock"] = 480.0
	_mount(0)
	_until_s(48.0)
	var thanks: Array[String] = [str(Words.of("bottles")["thanks"])]
	assert_eq(_heard, thanks + _works())
	assert_false(m.has("asked_at_s"))
	assert_gt(float(m["clock"]), 420.0)
	assert_almost_eq(_fun._quiet_until, 75.2, 0.01, "only the normal local gap")


func test_no_extra_wait_on_other_planets_or_after_a_previous_works_call() -> void:
	GameState.flags[LateWorks.TOLD] = true
	_mount(0)
	_until_s(35.0)
	assert_eq(_heard, _request())
	assert_false(_fun.works_may_call())
	# Even a lingering island host must not hold another planet’s works.
	PlanetCfg.current = "ochre"
	GameState.flags.erase(LateWorks.TOLD)
	_until_s(65.0)
	assert_eq(_heard, _request() + _works())
	assert_true(bool(GameState.flags.get(LateWorks.TOLD, false)))
