extends GutTest

var wren: Wren
var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags = {}
	wren = Wren.new()
	add_child_autofree(wren)


func after_each() -> void:
	GameState.flags = _flags


func test_silent_until_awake() -> void:
	wren.say("perfect", 1.0, true)
	assert_eq(wren._queue.size(), 0)


func test_wake_when_the_signal_tower_goes_up() -> void:  # [onboard] was: on the first clean hex
	wren._on_hex(0, Vector3.ZERO, BigNum.zero())
	assert_false(wren.awake(), "a clean hex no longer wakes her: the tower does")
	assert_eq(wren._queue.size(), 0)
	GameState.flags["signal_tower"] = 1
	wren.on_signal_raised(1)
	assert_true(wren.awake())
	assert_eq(wren._queue.size(), 1)
	assert_string_contains(str(wren._queue[0]["text"]), "Lumi")  # the first line after the tower greets Lumi


func test_first_natural_green_answers_wren_once_after_contact() -> void:
	var old_planet := PlanetCfg.current
	var old_grow := AutoGrow.force
	PlanetCfg.current = "verdance"
	AutoGrow.force = 1
	Story._on_hex_cleaned(4, Vector3.ZERO, BigNum.zero())
	Story._on_hex_level_changed(4, 2)
	assert_eq(wren.queued(), 0, "no radio before first contact")
	GameState.flags["signal_tower"] = 1
	Story._on_hex_level_changed(5, 1)
	assert_eq(wren.queued(), 0, "bare earth is too soon")
	Story._on_hex_level_changed(5, 2)
	Story._on_hex_level_changed(4, 3)
	Story._on_hex_level_changed(6, 2)
	assert_eq(wren.queued(), 1, "one reaction for the first green she can see")
	assert_true(GameState.flags.get("beat_first_hex", false), "reuse the saved first-hex beat")
	PlanetCfg.current = old_planet
	AutoGrow.force = old_grow


func test_first_green_is_for_natural_recovery_on_verdance() -> void:
	var old_planet := PlanetCfg.current
	var old_grow := AutoGrow.force
	GameState.flags["signal_tower"] = 1
	PlanetCfg.current = "ochre"
	AutoGrow.force = 1
	Story._on_hex_level_changed(4, 2)
	PlanetCfg.current = "verdance"
	AutoGrow.force = 0
	Story._on_hex_level_changed(4, 2)
	assert_eq(wren.queued(), 0, "other worlds and manual planting have their own story")
	PlanetCfg.current = old_planet
	AutoGrow.force = old_grow


class GrowthCard extends Objectives:
	var milestone := "pct_17"

	func current() -> Dictionary:
		return {"id": milestone}


class GrowthWorld extends Node:
	var globe: GlobeView
	var objectives: GrowthCard
	var building := false
	var launching := false
	var patch: Patch
	var hud: CanvasLayer
	var intro: Intro
	var blocked := false

	func any_screen_open() -> bool:
		return blocked or globe.is_open


func test_first_grass_callback_needs_fresh_thriving_land_and_the_live_green_map() -> void:
	var previous := [GameState.stats, CradleMode.profile, AutoGrow.force, PlanetCfg.current,
		Subtitles.current, Settings.subtitles_enabled, Settings.last_input_pad]
	GameState.stats = {"hex_lvl_5": 399}
	CradleMode.profile = CradleMode.default_profile()
	AutoGrow.force = 1
	PlanetCfg.current = "verdance"
	GameState.flags = {"beat_first_hex": true, "verdance_repair_route": true, "signal_tower": 2}
	Settings.subtitles_enabled = true
	Settings.last_input_pad = false
	var yard: GrowthWorld = add_child_autofree(GrowthWorld.new())
	wren.world = yard
	yard.objectives = autofree(GrowthCard.new())
	var bar := Subtitles.new()
	yard.add_child(bar)
	bar.set_process(false)
	var heard: Array[String] = []
	wren.line_out.connect(func(text: String, _stage: int) -> void: heard.append(text))
	var map: GlobeView = autofree(GlobeView.new())
	yard.globe = map
	map.planet = PlanetData.new(4471, 2)
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	map.cells = SphereCells.new(grid.cell_count())
	map.shell = SphereShell.new(grid, map.cells, SphereTerrain.new(grid, 7), 2)
	map.cells.set_state(5, PlanetData.State.CLEAN)
	wren._on_growth(5, 5)
	assert_eq(wren._growth_s, 0.0, "399 is early")
	GameState.stats.hex_lvl_5 = 400
	map.areas_fn = func() -> Array: return []
	wren._on_growth(5, 5)
	assert_eq(wren._growth_s, 0.0, "bare ground is still bare on the map")
	map.cells.set_green(5, 255)
	map.shell.update(1.0)
	assert_gt(SphereMapMesh.shares(SphereMapMesh.snapshot(map.shell), map.shell.owner_of(5)).b, 0.0)
	map.areas_fn = Callable()
	wren._on_growth(5, 5)
	assert_eq(wren._growth_s, 0.0, "a paid snapshot cannot show the live result")
	map.areas_fn = func() -> Array: return []
	wren._process(0.1)
	assert_true(heard.is_empty(), "loading with 400 thriving blocks never replays it")
	var growth: HexLevels = autofree(HexLevels.new())
	growth.celebrate = false
	for n: int in [400, 500, 600, 700, 800]:
		yard.blocked = false
		yard.objectives.milestone = "pct_17"
		GameState.stats.hex_lvl_5 = n - 1
		growth._level_up(5, 4, 5)
		if n == 800:
			break
		assert_gt(wren._growth_s, 0.0, "a new hundred reached by live regrowth")
		yard.blocked = n == 400
		yard.objectives.milestone = "pct_21" if n == 500 else "pct_17"
		wren._process(13.0 if n == 600 else 0.1)
		if n < 700:
			assert_true(heard.is_empty(), "drop it under a screen, past 10%, or after expiry")
	wren._process(0.1)
	assert_eq(heard.size(), 1)
	assert_string_contains(str(heard), "first blade of grass")
	assert_string_contains(str(heard), "[%s]" % Settings.glyph("open_globe"))
	assert_eq(wren._growth_s, 0.0, "one invitation per save")
	assert_false(map.is_open, "Lumi decides whether to look")
	GameState.stats = previous[0]
	CradleMode.profile = previous[1]
	AutoGrow.force = previous[2]
	PlanetCfg.current = previous[3]
	Subtitles.current = previous[4]
	Settings.subtitles_enabled = previous[5]
	Settings.last_input_pad = previous[6]


func test_gate_holds_story_lines_until_the_tower() -> void:  # [onboard]
	var got: Array = []
	wren.line_out.connect(func(t: String, _s: int) -> void: got.append(t))
	wren.line_started.emit("A story beat.", 1)
	assert_eq(got.size(), 0, "silent without a tower")
	assert_eq(GameState.flags.get("wren_backlog", []), ["A story beat."])
	wren.speak("Her last message.", 0, true)
	wren._process(0.0)
	assert_eq(got, ["Her last message."], "her last message gets through")
	GameState.flags["signal_tower"] = 1
	wren.on_signal_raised(1)
	# [clarity] Owner, 8 Dec ("no bursts"): the tower moment is her first line, the briefing and the
	# next step's line. What she couldn't send before is dropped, not replayed on top of it.
	assert_eq(GameState.flags["wren_backlog"], [], "the backlog is cleared")
	assert_false(wren._queue.any(func(q: Dictionary) -> bool: return q["text"] == "A story beat."), "and not replayed")
	assert_eq(wren._queue.size(), 1, "her first line after the tower stands alone")


func test_chatter_is_rare_and_spaced() -> void:  # [onboard]
	GameState.flags["signal_tower"] = 3
	var n: int = 0
	for i: int in 200:
		wren._queue.clear()
		wren._cooldown = 0.0
		wren._chatter_t = 0.0
		GameState.flags.erase("wren_used_night_2")  # GF-036: a spent pool is silent; measure the rate alone
		wren.say("night", 1.0)  # [v4calm] hex_clean is muted now
		n += wren._queue.size()
	assert_between(n, 40, 110, "about a third of the old rate")
	wren._chatter_t = 0.0
	wren._queue.clear()
	for i: int in 50:
		wren._cooldown = 0.0
		wren.say("night", 1.0)
	assert_lte(wren._queue.size(), 1, "never two chatter lines within the gap")


func test_clarity_follows_the_tower() -> void:  # [onboard]
	for t: int in [1, 2, 3, 4]:
		GameState.flags["signal_tower"] = t
		assert_eq(wren.stage(), mini(t - 1, 2))


func test_no_repeats_until_pool_exhausted() -> void:
	GameState.flags["signal_tower"] = 1
	var pool: Array = wren.lines["world_ice_moon_arrival"][0]  # [v4calm] hex_clean is muted now
	var seen: Dictionary = {}
	for i: int in pool.size():
		wren.say("world_ice_moon_arrival", 1.0, true)
	for q: Dictionary in wren._queue:
		seen[q["text"]] = true
	assert_eq(seen.size(), pool.size())


## GF-036: a line that has played once never plays again, even after its pool is spent.
func test_a_spent_pool_stays_silent() -> void:
	GameState.flags["signal_tower"] = 3
	var pool: Array = wren.lines["night"][2]
	for i: int in pool.size() + 3:
		wren.say("night", 1.0, true)
	assert_eq(wren._queue.size(), pool.size(), "each line once, then nothing")


## GF-034: each tower raise after the first has its own line, clearer each time, none repeated.
func test_each_tower_raise_has_its_own_clearer_line() -> void:
	var heard: Array = []
	for t: int in [1, 2, 3, 4]:
		GameState.flags["signal_tower"] = t
		wren._queue.clear()
		wren.on_signal_raised(t)
		assert_eq(wren._queue.size(), 1, "one line at tier %d" % t)
		heard.append(str(wren._queue[0]["text"]))
	var ups: Array = wren.lines["signal_up"]
	assert_eq(heard[1], tr(str(ups[0][0])))
	assert_eq(heard[2], tr(str(ups[1][0])))
	assert_eq(heard[3], tr(str(ups[2][0])))
	var unique: Dictionary = {}
	for h: String in heard:
		unique[h] = true
	assert_eq(unique.size(), 4, "no raise repeats a line")


func test_vars_formatted() -> void:
	GameState.flags["signal_tower"] = 1
	GameState.flags["stage_override"] = 1
	wren.say("robot_built", 1.0, true, {"robot": "Rivet-07"})
	assert_false(str(wren._queue[0]["text"]).contains("{robot}"))


## [v2guide] Owner playtest 2 #34: once the tower carries her, WREN briefs Lumi (who she is, the plan
## home), then speaks one line as each new story step starts; never twice for a step, never during
## a modal, never before the tower.
func test_wren_briefs_then_narrates_each_step_once() -> void:
	var flags0: Dictionary = GameState.flags.duplicate(true)
	var stats0: Dictionary = GameState.stats.duplicate(true)
	var src := GDScript.new()
	src.source_code = "extends Node\nvar wren\nvar modal := false\nfunc any_modal_open() -> bool:\n\treturn modal\n"
	src.reload()
	var w: Node = src.new()
	add_child_autofree(w)
	var wren := Wren.new()
	wren.world = w
	w.add_child(wren)
	w.set("wren", wren)
	wren.set_process(false)
	var ob := Objectives.new()
	ob.world = w
	var cfg: Dictionary = Economy.read_json(Objectives.PATH)
	ob.chain = cfg["objectives"]
	ob.wren_brief = (cfg["wren_brief"] as Dictionary)["lines"]
	for i: int in ob.chain.size():
		if str(ob.chain[i]["id"]) == "hex":
			ob.step = i
	GameState.stats["hexes_cleaned"] = 0
	GameState.flags.erase("wren_briefed")
	GameState.flags.erase("wren_steps")
	GameState.flags["signal_tower"] = 0
	ob._narrate()
	assert_eq(wren._queue.size(), 0, "no tower, no WREN")
	GameState.flags["signal_tower"] = 1
	w.set("modal", true)
	ob._narrate()
	assert_eq(wren._queue.size(), 0, "nothing during a modal")
	w.set("modal", false)
	ob._narrate()
	assert_eq(wren._queue.size(), 2, "the briefing in two lines (v13goals: a burst at the tower was three): who she is, the green and the way home")
	var brief: String = " ".join(wren._queue.map(func(l: Dictionary) -> String: return str(l["text"])))
	assert_true(brief.contains("Cradle") and brief.contains("Verdance") and brief.contains("home"))
	ob._narrate()
	assert_eq(wren._queue.size(), 3, "then the current step's line")
	ob._narrate()
	assert_eq(wren._queue.size(), 3, "one line per step")
	for d: Dictionary in ob.chain:
		var ls: Array = Objectives.step_lines(d)  # [v6pace] hub steps: their story reason
		# [v10pace] a step with say_all (the shuttle: why fly on) may speak up to three short lines
		if bool(d.get("say_all", false)):
			assert_between(ls.size(), 1, 3, "%s: up to three short lines" % d["id"])
		else:
			assert_eq(ls.size(), 1, "%s: one short line" % d["id"])
		for l: Variant in ls:
			assert_lt(str(l).length(), 100, "%s: subtitle-sized" % d["id"])
	ob.free()
	GameState.flags = flags0
	GameState.stats = stats0


func test_the_remote_pod_test_waits_for_the_spoken_line_and_runs_once() -> void:
	GameState.flags["signal_tower"] = 1
	wren.set_process(false)
	var cues: Array = []
	wren.speak("Test ignition.", 1, false, Callable(), func() -> void: cues.append("lit"))
	wren._cooldown = 2.0
	wren._process(1.0)
	assert_true(cues.is_empty(), "an earlier message still owns the channel")
	wren._process(1.0)
	assert_eq(cues, ["lit"])
	wren._process(60.0)
	assert_eq(cues.size(), 1, "nothing loops after the flight test")


func test_the_failed_lift_test_leads_to_the_first_rocket() -> void:
	var cfg := Economy.read_json(Objectives.PATH)
	var brief := " ".join(cfg["wren_brief"]["lines"])
	assert_true(brief.contains("No lift") and brief.contains("Garden Row"))
	var lines := {}
	var steps := {}
	for step: Dictionary in cfg["objectives"]:
		lines[step["id"]] = " ".join(step.get("lines", []))
		steps[step["id"]] = step
	assert_string_contains(lines["hub_fly_2"], "Windpump")
	assert_string_contains(lines["hub_fly_2"], "lift coil")
	assert_string_contains(Objectives.step_why(steps["shuttle"]), "lift coil")
	assert_string_contains(lines["shuttle"], "coil")
	assert_string_contains(lines["shuttle"], "rocket")
	assert_string_contains(lines["shuttle"], "home")
	assert_string_contains(Objectives.step_why(steps["hub_fly_3"]), "Gantry Works")


func test_the_first_tower_carries_the_two_coastal_walk_beats() -> void:
	GameState.flags["signal_tower"] = 1
	assert_eq(wren.stage(), 0, "the first walk precedes the tower upgrade")
	wren.say("walk_half", 1.0, true)
	wren.say("walk_sea", 1.0, true)
	assert_eq(wren.queued(), 2)
	assert_string_contains(wren._queue[0].text, "crew")
	assert_string_contains(wren._queue[1].text, "sea")
	for line: Dictionary in wren._queue:
		assert_lt(line.text.length(), 70)
		assert_false(line.text.contains("..."))


func test_boarding_holds_ground_radio_until_flight_dialogue_is_done() -> void:
	var held := Subtitles.film_holds_toasts
	var heard := []
	wren.line_out.connect(func(line: String, _stage: int) -> void: heard.append(line))
	wren.speak("Ochre is next.", 2, true)
	Subtitles.film_holds_toasts = true
	wren._process(1.0)
	assert_eq(heard, [], "no delayed exit chatter over boarding")
	assert_eq(wren.queued(), 1)
	Subtitles.film_holds_toasts = false
	wren._process(0.1)
	assert_eq(heard, ["Ochre is next."])
	assert_eq(wren.queued(), 0)
	Subtitles.film_holds_toasts = held
