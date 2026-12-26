extends GutTest
## The real guide and subtitle bar in a small yard. No flight or game clock.
const Guide := preload("res://systems/glim/glim_guide.gd")
const WindDown := preload("res://systems/glim/wind_down.gd")
const SITES := {"verdance": [5, 1, 3, 6], "rime": [9, 10], "anvil": [8]}


class Yard extends Node3D:
	var objectives: Objectives
	var goals: Goals
	var orbit: SliceOrbit
	var wren: Wren
	var tutorial: Tutorial
	var music: Node
	var launching := false
	var modal := false

	func any_screen_open() -> bool:
		return modal


var _yard: Yard
var _card: Objectives
var _bar: Subtitles
var _keep: Array


func before_each() -> void:
	_keep = [GameState.flags, GameState.stats, GameState.orbit, PlanetCfg.current, HubPlan.active_planet,
			CradleMode.profile, CradleMode.persist, Settings.subtitles_enabled, Subtitles.current]
	GameState.flags = {"rocket_tier": 3, "glim_repaired": true}
	GameState.stats = {}
	GameState.orbit = {}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Settings.subtitles_enabled = true
	_yard = add_child_autofree(Yard.new())
	_card = autofree(Objectives.new())
	_card.world = _yard
	_card.revealed = true
	_yard.objectives = _card
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_bar.set_process(false)


func after_each() -> void:
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	GameState.orbit = _keep[2]
	PlanetCfg.current = _keep[3]
	HubPlan.active_planet = _keep[4]
	CradleMode.profile = _keep[5]
	CradleMode.persist = _keep[6]
	Settings.subtitles_enabled = _keep[7]
	Subtitles.current = _keep[8]


func _finish(pid: String) -> void:
	PlanetCfg.current = pid
	HubPlan.active_planet = pid
	CradleMode.current_world()["planet"] = pid
	var home := Homeward.state()
	home["beats"] = [StoryArc.exit_beat(Homeward.current_planet())]
	var shared: Array = Economy.read_json(Objectives.PATH)["objectives"]
	_card.chain = PlanetSteps.objectives(shared, pid)
	_card.step = _card.chain.size()
	assert_gt(_card.step, 0)
	for hub: Dictionary in HubPlan.entries(pid):
		var i := int(hub["site"])
		if HubPlan.is_main(pid, i):
			HubPlan.state(i)["woken"] = true
	if pid == "verdance":
		GameState.flags[VerdanceEnding.STEP] = "done"
	if pid == "anvil":
		GameState.stats["anvil_light_lit"] = 1


func _offer() -> Dictionary:
	return WindDown.offer(_card, {}, GameState.flags.get("glim_guide", {}))


func test_one_line_per_planet_even_after_continue(pid: String = use_parameters(SITES.keys())) -> void:
	_finish(pid)
	var key := "extra_bases/" + pid
	var guide := Guide.new()
	_card.step -= 1
	assert_true(_offer().is_empty())
	_card.step += 1
	_card._chapter_due = 0
	assert_true(_offer().is_empty())
	_card._chapter_due = -1
	_card._visiting_yard = int(SITES[pid][0])
	assert_true(_offer().is_empty())
	_card._visiting_yard = -1
	var opening := {"id": "landing/bin", "text": "bin"}
	assert_eq(WindDown.offer(_card, opening, {}), opening)
	var pending := _offer()
	assert_eq(pending.get("id"), key)
	var want := str(pending.get("text", ""))
	assert_ne(want, "")
	Settings.subtitles_enabled = false
	for i: int in 50:
		assert_eq(guide.tick(0.36, _yard), "")
	Settings.subtitles_enabled = true
	_yard.modal = true
	assert_eq(guide.tick(0.36, _yard), "")
	_yard.modal = false
	assert_false(GameState.flags.has("glim_guide"))
	assert_eq(guide.tick(0.36, _yard), "", "the suggestion has to settle")
	var heard: Array[String] = []
	for i: int in 50:
		var line := guide.tick(0.36, _yard)
		if line != "":
			heard.append(line)
	assert_eq_deep(heard, [want])
	assert_true(_bar.is_busy("glim"))
	var memory := {}
	memory[key] = true
	assert_eq_deep(GameState.flags.get("glim_guide"), memory)
	_bar.clear()
	_bar._clock += Subtitles.PACE_WINDOW_S + 1.0
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.orbit = JSON.parse_string(JSON.stringify(GameState.orbit))
	assert_true(_offer().is_empty())
	var fresh := Guide.new()
	for i: int in 50:
		assert_eq(fresh.tick(0.36, _yard), "")


func test_only_sleeping_hosts_in_each_combination(pid: String = use_parameters(SITES.keys())) -> void:
	_finish(pid)
	var sites: Array = SITES[pid]
	for mask: int in (1 << sites.size()):
		for j: int in sites.size():
			var site := int(sites[j])
			assert_false(HubPlan.is_main(pid, site))
			assert_true(HubPlan.listed(pid, site))
			HubPlan.state(site)["seen"] = true
			HubPlan.state(site)["woken"] = (mask & (1 << j)) == 0
		var before := GameState.orbit.duplicate(true)
		var text := str(_offer().get("text", ""))
		assert_eq(text.is_empty(), mask == 0)
		for site: int in sites:
			assert_eq(text.contains(HubPlan.hub_name(pid, site)), not HubPlan.woken(site))
		assert_eq_deep(GameState.orbit, before)
		assert_false(GameState.flags.has("glim_guide"))
	# Even a missing wake record must not advertise a finished job.
	GameState.flags["verdance_favours"] = {"vf_bus": {"done": true}, "vf_kite": {"done": true},
			"vf_tap": {"done": true}, "vf_nest": {"done": true}}
	GameState.flags["rime_fun_favours"] = {"crates": {"done": true}, "supper": {"done": true}}
	GameState.flags["anvil_fun"] = {"favours": {"8": {"done": true}}}
	var actual: Array[int] = []
	for row: Dictionary in FavourIndex.on_planet(pid, GameState.flags):
		actual.append(int(row["site"]))
	assert_eq_deep(actual, sites)
	assert_true(_offer().is_empty())


func test_main_path_and_the_planets_own_story_must_finish(pid: String = use_parameters(SITES.keys())) -> void:
	_finish(pid)
	var site := int(HubPlan.entries(pid)[HubPlan.main_total(pid) - 1]["site"])
	HubPlan.state(site)["woken"] = false
	assert_true(_offer().is_empty())
	HubPlan.state(site)["woken"] = true
	GameState.flags["rocket_tier"] = 2
	assert_true(_offer().is_empty())
	GameState.flags["rocket_tier"] = 3
	assert_false(_offer().is_empty())
	match pid:
		"verdance": GameState.flags[VerdanceEnding.STEP] = "credits"
		"rime": Homeward.state()["beats"] = []
		"anvil": GameState.stats["anvil_light_lit"] = 0
	assert_true(_offer().is_empty())


func test_the_old_verdance_ending_still_counts_but_a_different_world_cannot_speak() -> void:
	_finish("verdance")
	GameState.flags.erase(VerdanceEnding.STEP)
	assert_true(_offer().is_empty())
	GameState.flags[VerdanceEnding.FLAG] = true
	GameState.flags["glim_guide"] = {"wind_down/credits": true}
	assert_eq(_offer().get("id"), "extra_bases/verdance")
	PlanetCfg.current = "rime"
	assert_true(_offer().is_empty())


func test_replay_and_the_restoration_voice_go_first() -> void:
	_finish("rime")
	var home := Homeward.state()
	home["pct"]["rime"] = 1.0
	_yard.orbit = autofree(SliceOrbit.new())
	_yard.orbit.w = _yard
	_yard.orbit.sites = OrbitSites.new()
	_yard.orbit.add_child(_yard.orbit.sites)
	var director := HomewardDirector.new()
	director.name = "HomewardDirector"
	_yard.add_child(director)
	director.set_process(false)
	assert_true(_offer().is_empty())
	home["beats"].append("rime_restored")
	assert_eq(_offer().get("id"), "wind_down/rime")
	GameState.flags["glim_guide"] = {"wind_down/rime": true}
	director._busy = true
	assert_true(_offer().is_empty())
	director._busy = false
	assert_eq(_offer().get("id"), "extra_bases/rime")
	home["beats"].append(Homeward.SYSTEM_VOICE_DUE)
	assert_true(_offer().is_empty())


func test_other_planets_keep_their_existing_cues(pid: String = use_parameters(["ochre", "tidewell"])) -> void:
	_finish(pid)
	assert_true(_offer().is_empty())
