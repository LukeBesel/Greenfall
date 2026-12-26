extends GutTest
## [v7arc] The whole-game story spine (data/story_arc.json, systems/story_arc.gd,
## docs/STORY_ARC.md): every planet has a complete story block, the fuel and power the planets
## give add up to exactly what home needs, and Verdance's exit beat reports the right numbers and
## says the reason to fly on once. The profile is kept in memory (not written).

const Ways := preload("res://tests/support/ways.gd")

var _keep: Array
var _profile: Dictionary


class ReturnYard extends Node3D:
	var objectives: Objectives
	var goals: Goals
	var orbit: SliceOrbit
	var fleet: SphereFleet
	var patch: Patch


class ReturnCrew extends SphereFleet:
	func crew_size(role_id: String) -> int:
		return 1 if role_id == "clean" else 0


class ReturnSurvey extends SiteManager:
	var fraction := 0.15

	func planet_fraction() -> float:
		return fraction


class ReturnPicker extends OrbitSites:
	var rows: Array = []

	func rocket_unlocked() -> bool:
		return true

	func destinations() -> Array:
		return rows.duplicate(true)


class ReturnTown extends HubPurpose:
	func current_step(_i: int) -> Dictionary:
		return {"do": "clean", "need": 1, "have": 0}


func before_each() -> void:
	_keep = [GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world, GameState.districts, GameState.current_hub,
		CradleMode.persist, Homeward.hud_override, Subtitles.current, GameState.currencies, GameState._income_log, PlanetCfg.current]
	_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState._income_log = []
	PlanetCfg.current = "verdance"
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	Homeward.hud_override = -1.0
	Subtitles.current = null


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	GameState.world = _keep[2]
	GameState.districts = _keep[3]
	GameState.current_hub = _keep[4]
	CradleMode.persist = _keep[5]
	Homeward.hud_override = _keep[6]
	Subtitles.current = _keep[7]
	GameState.currencies = _keep[8]
	GameState._income_log = _keep[9]
	PlanetCfg.current = _keep[10]


func test_verdance_departure_remembers_the_garden_and_points_to_ochre() -> void:
	var farewell := str(StoryArc.block(0)["leave"][0])
	assert_string_contains(farewell, "children")
	assert_string_contains(farewell, "garden")
	assert_string_contains(farewell, "Ochre")


func test_every_planet_has_a_complete_story_block() -> void:
	assert_eq(Homeward.planets().size(), 5)
	for k: int in Homeward.planets().size():
		var id: String = str(Homeward.planet_def(k)["id"])
		var b: Dictionary = StoryArc.block(k)
		assert_false(b.is_empty(), "%s has a story block" % id)
		var g: Vector2i = StoryArc.gives(k)
		assert_true(g.x > 0 or g.y > 0, "%s gives fuel or power" % id)
		for key: String in ["reason", "question", "from", "answers"]:
			assert_gt(str(b.get(key, "")).length(), 12, "%s has its %s" % [id, key])
		assert_true(str(b.get("reason", "")).length() <= 80, "%s: the reason is one short line" % id)
		assert_true(str(b.get("question", "")).ends_with("?"), "%s: the question is a question" % id)
		for key2: String in ["arrive", "leave"]:
			var ls: Array = b.get(key2, [])
			assert_between(ls.size(), 1, 2, "%s: one or two %s lines" % [id, key2])
			for l: Variant in ls:
				assert_true(str(l).length() > 12 and str(l).length() <= 100, "%s %s: short line: %s" % [id, key2, str(l)])
	var c: Dictionary = StoryArc.cfg().get("cradle", {})
	assert_gt(str(c.get("reason", "")).length(), 12, "the Cradle, the last stop, has its line")
	# No story block for a planet that is not in the game's order.
	for id2: Variant in (StoryArc.cfg()["planets"] as Dictionary):
		assert_gt(Homeward.planet_index(str(id2)), -1, "%s is a planet in data/homeward.json" % str(id2))


func test_campaign_planets_need_a_block_dev_planets_do_not() -> void:
	# planets-as-data (core/planet_cfg.gd): every campaign planet has a block; dev planets
	# (testworld) are never in data/homeward.json and need none.
	for id: String in PlanetCfg.ids(true):
		var k: int = Homeward.planet_index(id)
		if PlanetCfg.is_dev(id):
			assert_eq(k, -1, "%s is a dev planet" % id)
			continue
		assert_gt(k, -1, "%s is a campaign planet" % id)
		assert_false(StoryArc.block(k).is_empty(), "%s has a story block" % id)
		for pr: String in PlanetCfg.problems(id):
			assert_false(pr.contains("story"), pr)


## [planets] The owner (8 Dec 2026): the ending waits until every planet is fully clean, so the
## Homeward rocket takes the home meters AND the whole system restored; relics stay optional.
func test_mk7_needs_fuel_power_and_every_planet_clean() -> void:
	var d7: Dictionary = Homeward.drive_def(7)
	assert_true(bool(d7.get("requires_home", false)), "Mk VII takes the home meters")
	assert_false(d7.has("requires_relics"), "relics are the optional extra")
	assert_almost_eq(float(d7.get("requires_system", 0.0)), 1.0, 0.0001, "every planet fully clean")
	# An older save with every planet fully restored (no exit beats yet) is full.
	for k: int in Homeward.planets().size():
		(Homeward.state()["pct"] as Dictionary)[str(Homeward.planet_def(k)["id"])] = 1.0
	assert_true(StoryArc.full(), "a fully restored system has all its fuel and power")


func test_the_meters_add_up_to_exactly_home() -> void:
	var n: Vector2i = StoryArc.need()
	assert_gt(n.x, 0)
	assert_gt(n.y, 0)
	var sum := Vector2i.ZERO
	var ids: Array = []
	for k: int in Homeward.planets().size():
		sum += StoryArc.gives(k)
		ids.append(str(Homeward.planet_def(k)["id"]))
	assert_eq(sum, n, "all planets together give exactly what home needs")
	assert_eq(StoryArc.meter_of(ids), n)
	# One planet short is never enough.
	for k2: int in ids.size():
		var rest: Array = ids.duplicate()
		rest.remove_at(k2)
		var m: Vector2i = StoryArc.meter_of(rest)
		assert_true(m.x < n.x or m.y < n.y, "without %s home is not reached" % ids[k2])
	assert_eq(StoryArc.meter_of([]), Vector2i.ZERO)


func test_meter_follows_the_exit_beats() -> void:
	assert_eq(StoryArc.meter(), Vector2i.ZERO)
	assert_false(StoryArc.given(0))
	Homeward.mark_beat("verdance_exit")  # the beat older saves already have
	assert_true(StoryArc.given(0))
	assert_eq(StoryArc.meter(), StoryArc.gives(0))
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
	assert_true(StoryArc.full())
	assert_eq(StoryArc.home_line(StoryArc.meter()), tr(str(StoryArc.home()["full"])))


func test_leave_open_is_generic() -> void:
	assert_false(StoryArc.leave_open(1), "Ochre at 0% is not done")
	(Homeward.state()["pct"] as Dictionary)["ochre"] = float(Homeward.cfg().get("chart_at", 0.5))
	assert_false(StoryArc.leave_open(1), "clean enough, but its story has not come that far")
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	assert_true(StoryArc.leave_open(1))
	assert_false(StoryArc.leave_open(-1))


func test_verdance_exit_shows_the_right_numbers() -> void:
	var holder := Node.new()
	add_child_autofree(holder)
	var wr := Wren.new()
	holder.add_child(wr)
	var bag := StoryBag.new()
	bag.wren = wr
	add_child_autofree(bag)
	var d := HomewardDirector.new()
	d.world = bag
	add_child_autofree(d)
	d.set_process(false)
	var toasts: Array = []
	var cb := func(t: String, _kind: String) -> void: toasts.append(t)
	EventBus.toast.connect(cb)
	d._exit_beat(0)
	EventBus.toast.disconnect(cb)
	var g: Vector2i = StoryArc.gives(0)
	var n: Vector2i = StoryArc.need()
	assert_true(StoryArc.given(0), "Verdance's gift is in")
	assert_eq(StoryArc.meter(), g)
	var meter: String = "Home: fuel %d/%d, power %d/%d" % [g.x, n.x, g.y, n.y]
	assert_eq(StoryArc.meter_text(), meter)
	assert_false(meter in toasts, "WREN gives the numbers below; the notice does not say them first: %s" % str(toasts))
	var said: Array = []
	for l: Dictionary in wr._queue:
		said.append(str(l["text"]))
	var all: String = " | ".join(said)
	assert_true(all.contains("We have %d fuel and %d power" % [g.x, g.y]), "WREN says how far home is: %s" % all)
	assert_true(all.contains("we need %d fuel and %d power" % [n.x, n.y]), all)
	var nxt: String = StoryArc.next_line(0)
	assert_true(nxt.begins_with("Ochre is next."), nxt)
	assert_eq(said.count(nxt), 1, "the reason to fly on is said once")
	assert_lt(said.size(), 6, "the exit beat stays short")
	assert_eq(StoryArc.gives_text(0), "Gave fuel %d and power %d" % [g.x, g.y])
	assert_eq(StoryArc.gives_text(1), "Gives fuel %d and power %d" % [StoryArc.gives(1).x, StoryArc.gives(1).y])


func test_the_meter_notice_stands_in_when_speech_is_off() -> void:
	var bag := StoryBag.new()
	bag.wren = Wren.new()
	bag.add_child(bag.wren)
	add_child_autofree(bag)
	var d := HomewardDirector.new()
	d.world = bag
	add_child_autofree(d)
	d.set_process(false)
	var toasts: Array = []
	var cb := func(t: String, _kind: String) -> void: toasts.append(t)
	var shown := Settings.subtitles_enabled
	Settings.subtitles_enabled = false
	EventBus.toast.connect(cb)
	d._exit_beat(0)
	EventBus.toast.disconnect(cb)
	Settings.subtitles_enabled = shown
	assert_true(StoryArc.meter_text() in toasts, str(toasts))


func test_campaign_planets_tell_only_their_own_story() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	var holder := Node.new()
	add_child_autofree(holder)
	assert_null(WorldStory.attach(holder), "no silo, no \"halfway\" at base level 3")
	for k: int in range(1, Homeward.planets().size()):
		assert_false(StoryArc.arrive_lines(k).is_empty(), "%s has its own introduction" % Homeward.planet_def(k)["id"])


func test_last_planet_points_home() -> void:
	var last: int = Homeward.planets().size() - 1
	assert_eq(StoryArc.next_line(last), tr(str(StoryArc.cfg()["cradle"]["reason"])))


class StoryBag extends Node:
	var wren: Wren
	var doc_view: Node
	var goals: Goals
	var field: Dictionary
	var objectives: Objectives
	var orbit: SliceOrbit
	var launching := false


class DepotJob extends Objectives:
	var job := "ochre_depot"

	func current() -> Dictionary:
		return {"id": job}


func test_four_more_worlds_is_heard_at_thirteen_percent_then_the_gate_names_ochre_once() -> void:
	GameState.flags = {"signal_tower": 2, "verdance_repair_route": true}
	var bag: StoryBag = autofree(StoryBag.new())
	bag.wren = autofree(Wren.new())
	bag.goals = autofree(Goals.new())
	bag.goals.quiet = true
	bag.goals.chain = [{"id": "pct_21", "type": "planet_pct", "target": 0.13},
		{"id": "pct_25", "type": "planet_pct", "target": 0.15},
		{"id": "home_drive_5", "type": "stat", "key": "drive_tier", "target": 5}]
	var story: Objectives = autofree(Objectives.new())
	story.world = bag
	var director := HomewardDirector.new()
	director.name = "HomewardDirector"
	director.world = bag
	bag.add_child(director)
	var question := str(StoryArc.block(0)["leave"][0])
	Homeward.state()["pct"]["verdance"] = 0.13
	story._complete_goal()
	assert_eq(bag.wren.queued(), 1)
	assert_eq(bag.wren._queue.front().text, question)
	assert_false(Homeward.beat_done("verdance_exit_preview"), "WREN is waiting to be heard")
	bag.wren._process(0.1)
	assert_true(Homeward.beat_done("verdance_exit_preview"))
	assert_false(StoryArc.given(0), "no early fuel or power")
	Homeward.state()["pct"]["verdance"] = 0.15
	story._complete_goal()
	director._exit_beat(0)
	story._say_chapter(bag.wren)
	var lines: Array = bag.wren._queue.map(func(line: Dictionary) -> String: return line["text"])
	assert_eq(lines.size(), 3, "crew, home meter and the reason to go")
	assert_eq(lines.count(question), 0)
	assert_eq(lines.count(StoryArc.next_line(0)), 1)
	assert_eq(StoryArc.meter(), StoryArc.gives(0))


func test_unheard_question_moves_to_the_gate_instead_of_playing_twice() -> void:
	GameState.flags["signal_tower"] = 2
	var wr: Wren = autofree(Wren.new())
	Homeward.state()["pct"]["verdance"] = 0.13
	StoryArc.preview_leave(0, wr)
	assert_eq(wr.queued(), 1)
	Homeward.state()["pct"]["verdance"] = 0.15
	wr._process(0.1)
	assert_eq(wr.queued(), 0)
	assert_false(Homeward.beat_done("verdance_exit_preview"))
	var question := str(StoryArc.block(0)["leave"][0])
	assert_eq(StoryArc.exit_lines(0, StoryArc.gives(0)).count(question), 1)
	Homeward.mark_beat(StoryArc.exit_beat(0))
	StoryArc.preview_leave(0, wr)
	assert_eq(wr.queued(), 0, "no prompt on a return visit")


func test_first_ochre_landing_explains_the_return_only_once() -> void:
	var bag: StoryBag = autofree(StoryBag.new())
	bag.wren = autofree(Wren.new())
	var director: HomewardDirector = autofree(HomewardDirector.new())
	director.world = bag
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	Homeward.state()["drive"] = 5
	var toasts: Array[String] = []
	var listen := func(t: String, _kind: String) -> void: toasts.append(t)
	EventBus.toast.connect(listen)
	var bloom: Bloom = autofree(Bloom.new())
	bloom.world = bag
	bag.field = {"biome": "dust_dunes"}
	bloom._visit_biome()
	bloom._visit_biome()
	assert_eq(GameState.flags.get("biomes_visited"), ["dust_dunes"], "still counts for exploration")
	assert_true(toasts.is_empty(), "the depot has buildings and its own welcome")
	GameState.flags["signal_tower"] = 1
	director._arrival_beat(1)
	assert_eq(SystemMap.launch_blocker(null, 0), "", "Lumi can fly back from the landing pad immediately")
	assert_eq(bag.wren._queue.size(), 1)
	assert_string_contains(str(bag.wren._queue), "back to Verdance")
	assert_true(Homeward.beat_done("ochre_arrive"))
	var memo := Codex.entry("homeward:ochre_arrive")
	assert_true(Codex.is_unlocked("homeward:ochre_arrive"))
	assert_string_contains(str(memo.desc), "Ore grade below threshold")
	assert_eq(toasts.size(), 1, "one voluntary reading cue, with no second planet description")
	assert_string_contains(str(toasts), "Codex")
	assert_string_contains(str(toasts), memo.name)
	toasts.clear()
	director._arrival_beat(1)
	assert_eq(bag.wren._queue.size(), 1)
	assert_true(toasts.is_empty(), "no repeat arrival notice on a return flight")
	CradleMode.profile["current"] = 0
	GameState.flags.erase("codex")
	director._restore_records()
	director._restore_records()
	assert_eq(Codex.unlocked_list().count("homeward:ochre_arrive"), 1, "the pilot can read it after going straight back")
	assert_false(Codex.is_unlocked("homeward:ochre_half"))
	assert_true(toasts.is_empty())
	EventBus.toast.disconnect(listen)
	director._arrival_beat(0)
	director._arrival_beat(0)
	assert_eq(bag.wren._queue.size(), 2, "WREN welcomes Lumi home only once")
	assert_eq(SystemMap.launch_blocker(null, 1), "", "Ochre stays open")


func test_wren_is_silent_on_a_new_planet_until_its_signal_tower_stands() -> void:
	for k: int in [1, 2, 3, 4]:
		var pid := str(Homeward.planet_def(k)["id"])
		var bag: StoryBag = autofree(StoryBag.new())
		bag.wren = autofree(Wren.new())
		bag.wren.world = bag
		var director := HomewardDirector.new()
		director.name = "HomewardDirector"
		director.set_process(false)
		director.world = bag
		bag.add_child(director)
		Homeward.make_planet_world(k)
		CradleMode.profile["current"] = k
		GameState.flags.erase("signal_tower")
		director._arrival_beat(k)
		assert_eq(bag.wren._queue.size(), 0, pid + ": no tower, no WREN")
		assert_true(Homeward.beat_done(pid + "_arrive"), "the rest of the landing goes on")
		assert_false(Homeward.beat_done(pid + "_arc_arrive"), "she still owes her welcome")
		CradleMode.profile["wren_relay"] = k - 1  # what Lumi brought along must not hide the first mast here
		var tower := SignalTower.new()
		tower.world = bag
		tower.set_process(false)
		add_child_autofree(tower)
		tower.raise()
		assert_eq(int(GameState.flags["signal_tower"]), 1)
		var texts: Array = bag.wren._queue.map(func(l: Dictionary) -> String: return l["text"])
		for line: String in StoryArc.arrive_lines(k):
			assert_has(texts, line)
		var said: int = bag.wren._queue.size()
		director.signal_up()
		assert_eq(bag.wren._queue.size(), said, pid + ": once")


func _welcome_radio() -> HomewardDirector:
	var bag: StoryBag = autofree(StoryBag.new())
	bag.wren = add_child_autofree(Wren.new())
	bag.wren.set_process(false)
	bag.objectives = autofree(DepotJob.new())
	bag.objectives.world = bag
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	bag.wren.line_out.connect(bar.show_line)
	var director: HomewardDirector = autofree(HomewardDirector.new())
	director.world = bag
	return director


func _answer(bar: Subtitles, speaker: String) -> void:
	for tick: int in 160:
		if not bar.is_busy(speaker):
			return
		bar._process(0.2)
	fail_test("the %s transmission never ended" % speaker)


func test_first_welcome_reaches_the_radio_before_the_depot_job_and_optional_memo() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	GameState.flags["signal_tower"] = 1
	Glim.st()["found"] = true
	var enabled := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	var director := _welcome_radio()
	var bar := Subtitles.current
	var toasts: Array[String] = []
	var listen := func(text: String, _kind: String) -> void: toasts.append(text)
	EventBus.toast.connect(listen)
	bar.hush(5.0)
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.sites = autofree(OrbitSites.new())
	orbit.sites.hop = autofree(HubHop.new())
	director.world.orbit = orbit
	var destination := Loader.flight_destination
	Loader.flight_destination = "Ochre"
	director._schedule_arrival(1)
	Loader.flight_destination = destination
	assert_false(Homeward.beat_done("ochre_arrive"), "never spend the welcome during descent")
	orbit.sites.hop.hopped.emit(0)  # even a skipped landing reaches this signal
	assert_true(Homeward.beat_done("ochre_arrive"), "save the receipt before a pilot can immediately return")
	director._arrival_beat(1)
	assert_true(Codex.is_unlocked("homeward:ochre_arrive"), "the site closure notice is readable at once")
	assert_true(toasts.is_empty(), "the notice cannot take WREN’s slot")
	assert_eq(director.world.wren.queued(), 1)
	director.world.wren._process(0.1)
	assert_false(Homeward.beat_done("ochre_arc_arrive"), "the title still covers the radio")
	assert_true(Homeward.beat_done(HomewardDirector.OCHRE_VOICE_DUE))
	assert_true(bar.is_busy("wren"))
	bar.hush(0.0)
	_answer(bar, "wren")
	assert_true(Homeward.beat_done("ochre_arc_arrive"))
	assert_false(Homeward.beat_done(HomewardDirector.OCHRE_VOICE_DUE))
	assert_true(toasts.is_empty(), "leave the next slot open for the active task")
	var old := GameState.upgrades
	GameState.upgrades = {"baler": 1}
	CradleMode.profile["travel_upgrades"] = {"baler": 1}
	var guide := preload("res://systems/glim/glim_guide.gd").new()
	var tip := guide.task_cue({"id": "ochre_depot", "text": "Clean three hexes"}, {"to": "hex"}, director.world.objectives)
	GameState.upgrades = old
	assert_string_contains(tip.text, "tools")
	assert_string_contains(tip.text, Currencies.local_unit("ochre"))
	bar.queue_line(tip.text, "glim")
	_answer(bar, "glim")
	assert_eq(toasts.size(), 1)
	assert_string_contains(str(toasts), "Codex")
	director._arrival_beat(1)
	assert_eq(toasts.size(), 1)
	assert_eq(director.world.wren.queued(), 0)
	EventBus.toast.disconnect(listen)
	Settings.subtitles_enabled = enabled


func test_the_memo_stays_in_the_codex_if_lumi_has_already_finished_the_task() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	GameState.flags["signal_tower"] = 1
	Glim.st()["found"] = true
	var enabled := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	var director := _welcome_radio()
	watch_signals(EventBus)
	director._arrival_beat(1)
	director.world.wren._process(0.1)
	_answer(Subtitles.current, "wren")
	director.world.objectives.job = "hub_fly_2"
	Subtitles.current.queue_line("Next stop, The Fallen Wheel.", "glim")
	_answer(Subtitles.current, "glim")
	assert_signal_not_emitted(EventBus, "toast")
	assert_true(Codex.is_unlocked("homeward:ochre_arrive"))
	Settings.subtitles_enabled = enabled


func test_ochre_interrupted_welcome_resumes_once_without_a_stale_notice() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	GameState.flags["signal_tower"] = 1
	Homeward.mark_beat("ochre_arrive")
	Homeward.mark_beat(HomewardDirector.OCHRE_VOICE_DUE)
	var director := _welcome_radio()
	var enabled := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	watch_signals(EventBus)
	director._restore_records()
	director._arrival_beat(1)
	assert_true(Codex.is_unlocked("homeward:ochre_arrive"))
	var wr := director.world.wren as Wren
	assert_string_contains(str(wr._queue), "back to Verdance")
	wr._process(0.1)
	_answer(Subtitles.current, "wren")
	assert_true(Homeward.beat_done("ochre_arc_arrive"))
	director._arrival_beat(1)
	assert_eq(wr.queued(), 0)
	assert_signal_not_emitted(EventBus, "toast")
	Settings.subtitles_enabled = enabled


func test_a_break_during_the_first_yard_report_preserves_wrens_welcome() -> void:
	GameState.flags["signal_tower"] = 2
	var enabled := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	var director := _welcome_radio()
	var bar := Subtitles.current
	bar.hush(2.0)
	director._arrival_beat(0)
	director._arrival_beat(0)
	assert_eq(director.world.wren.queued(), 1)
	director.world.wren._process(0.1)
	assert_true(bar.is_busy("wren"))
	assert_false(Homeward.beat_done("verdance_arc_arrive"), "the return title still covers the welcome")
	var saved := CradleMode.to_dict()
	bar.free()
	CradleMode.profile = CradleMode.from_dict(saved)
	var resumed := _welcome_radio()
	resumed._restore_arrival()
	await wait_process_frames(2)
	assert_eq(resumed.world.wren.queued(), 1, "one complete welcome after Continue")
	resumed.world.wren._process(0.1)
	assert_true(Subtitles.current.is_busy("wren"))
	_answer(Subtitles.current, "wren")
	assert_true(Homeward.beat_done("verdance_arc_arrive"))
	assert_false(Homeward.beat_done(HomewardDirector.ARRIVAL_DUE.verdance))
	resumed._arrival_beat(0)
	assert_eq(resumed.world.wren.queued(), 0, "already heard on the first return")
	Settings.subtitles_enabled = enabled


func test_skipped_first_return_keeps_the_welcome_without_delaying_the_yard_report() -> void:
	GameState.flags["signal_tower"] = 2
	var director := _welcome_radio()
	add_child(director)
	director.set_process(false)
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.sites = autofree(OrbitSites.new())
	orbit.sites.hop = autofree(HubHop.new())
	director.world.orbit = orbit
	var destination := Loader.flight_destination
	Loader.flight_destination = "Verdance"
	Homeward.mark_beat(HomewardDirector.OCHRE_VOICE_DUE)
	Homeward.queue_rocket_arrival(0)
	director._restore_arrival()
	Loader.flight_destination = destination
	assert_true(Homeward.beat_done("ochre_arc_arrive"), "flying straight back retires the instructions")
	assert_false(Homeward.beat_done(HomewardDirector.ARRIVAL_DUE.verdance), "no welcome before touchdown")
	orbit.sites.hop.hopped.emit(0)
	assert_true(Homeward.beat_done(HomewardDirector.ARRIVAL_DUE.verdance), "saved before the landing checkpoint")
	assert_eq(director.world.wren.queued(), 0, "the first slot is for the crew report")
	var enabled := Settings.subtitles_enabled
	Settings.subtitles_enabled = false
	director._arrival_beat(0)
	Settings.subtitles_enabled = enabled
	assert_true(Homeward.beat_done("verdance_arc_arrive"))
	assert_false(Homeward.beat_done(HomewardDirector.ARRIVAL_DUE.verdance), "a muted welcome never becomes a recurring reminder")


func test_muted_arrival_keeps_the_memo_without_waiting_for_a_spoken_line() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	GameState.flags["signal_tower"] = 1
	var director := _welcome_radio()
	var enabled := Settings.subtitles_enabled
	Settings.subtitles_enabled = false
	director._arrival_beat(1)
	Settings.subtitles_enabled = enabled
	assert_true(Codex.is_unlocked("homeward:ochre_arrive"))
	assert_true(Homeward.beat_done("ochre_arc_arrive"))
	assert_false(Homeward.beat_done(HomewardDirector.OCHRE_VOICE_DUE))


func test_full_tanks_still_point_to_the_unfinished_world() -> void:
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
		Homeward.state()["pct"][Homeward.planet_def(k)["id"]] = 1.0
	Homeward.state()["pct"]["ochre"] = 0.99999
	Homeward.state()["drive"] = 6
	assert_string_contains(Homeward.drive_blocker(true), "Ochre")
	assert_true(StoryArc.full())
	assert_string_contains(StoryArc.route_hint(), "Ochre")
	assert_string_contains(StoryArc.route_hint(), "99%")
	assert_eq(Objectives.home_route(true, true)["id"], "home_restore", "the map and a finished world point to the remaining work")
	Homeward.state()["pct"]["ochre"] = 1.0
	assert_string_contains(StoryArc.route_hint(), "Homeward")


func test_last_tool_points_back_to_a_clean_verdance_before_landing_grants_credit() -> void:
	Homeward.state().drive = 6
	Homeward.state().pct.verdance = 0.90
	Homeward.mark_beat(StoryArc.exit_beat(0))
	for k: int in range(1, Homeward.planets().size()):
		Homeward.make_planet_world(k)
		Homeward.state().pct[Homeward.planet_def(k).id] = 1.0
		Homeward.grant_techs(k)
	CradleMode.profile.current = Homeward.world_of(4)
	var previous := RemoteProgress.sample
	var survey := {"globe": true, "pct_n": 8726, "share": 8725.0 / 8726.0}
	RemoteProgress.sample = {"world": CradleMode.worlds()[Homeward.world_of(0)], "snap": survey}
	var back := tr("Return to Landing Yard on Verdance")
	assert_eq(StoryArc.route_hint(), tr("Restore every planet. %s is %d%% clean.") % [Homeward.planet_name(0), 99])
	survey.share = 1.0
	Homeward.techs().erase("heat_core")
	assert_ne(StoryArc.route_hint(), back, "clean land alone cannot lift the tool limit")
	Homeward.grant_techs(4)
	assert_eq(StoryArc.route_hint(), back)
	assert_eq(Objectives.home_route(false, true).desc, back)
	assert_eq(Homeward.drive_blocker(true), back)
	assert_eq(Homeward.stored_pct(0), 0.90)
	assert_false(Homeward.beat_done(Homeward.GREEN_LOG))
	RemoteProgress.sample = previous

	CradleMode.profile.current = 0
	Homeward.hud_override = 1.0
	assert_eq(Homeward.store_current(Homeward.measure_current()), [0] as Array[int])
	assert_true(Homeward.beat_done(Homeward.GREEN_LOG))
	assert_eq(Homeward.drive_blocker(true), "")
	assert_eq(Objectives.home_route(true, true).id, "home_drive_7")


func test_ongoing_restoration_guides_the_return_visit_through_the_last_cell() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	Homeward.state()["drive"] = 6
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
		Homeward.state()["pct"][Homeward.planet_def(k)["id"]] = 1.0
	Homeward.state()["pct"]["ochre"] = 0.25
	Homeward.techs().append_array(["tide_pump", "heat_core"])
	assert_true(Objectives.home_route(false, false).is_empty(), "finish the existing local story first")
	var visit := Objectives.home_route(false, true)
	var o: Objectives = autofree(Objectives.new())
	assert_eq(visit["id"], "home_restore")
	assert_eq(visit["target"], 0.30)
	assert_string_contains(visit.text, "Ochre")
	assert_string_contains(visit.text, "30%")
	assert_eq(o.step_target(visit)["to"], "hex")
	assert_string_contains(visit["desc"], "Ochre")
	Homeward.techs().clear()
	Homeward.hud_override = 0.98
	var blocked := Objectives.home_route(false, true)
	assert_string_contains(blocked["desc"], Homeward.tech_name("tide_pump"))
	assert_string_contains(blocked.text, "Tidewell")
	assert_ne(o.step_target(blocked)["to"], "hex", "more clearing cannot raise a capped survey")
	Homeward.techs().append_array(["tide_pump", "heat_core"])
	Homeward.store_current(1.0)
	assert_eq(Objectives.home_route(false, true)["id"], "home_return")


func test_campaign_cards_follow_the_local_route_and_inherited_rocket() -> void:
	var ob: Objectives = autofree(Objectives.new())
	var cfg: Dictionary = Economy.read_json(Objectives.PATH)
	var goals: Dictionary = Economy.read_json("res://data/goals.json")
	GameState.flags["rocket_tier"] = 3
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		var steps := PlanetSteps.objectives(cfg["objectives"], planet)
		var wakes := 0
		var exit_share := false
		for d: Dictionary in steps:
			assert_false(d["id"] in ["dump3", "glim", "shuttle"], planet)
			if d.get("key") == "hubs_woken":
				wakes += 1
				assert_false(Objectives.step_why(d).contains("Gantry Crane"), planet)
			if d.get("key") == "rocket_tier":
				assert_eq(ob.value_of(d), 3.0, "the rocket comes with Lumi")
			if d["type"] == "planet_pct":
				assert_eq(ob.step_target(d)["to"], "hex", planet)
				if float(d["target"]) == (0.2 if planet == "anvil" else Homeward.leave_pct(Homeward.planet_index(planet))):
					exit_share = true
		assert_eq(wakes, HubPlan.main_total(planet) - 1, planet)
		assert_true(exit_share, planet)
		for g: Dictionary in PlanetSteps.goals(goals["goals"], planet):
			assert_false(str(g["text"]).contains("Verdance"), planet)


func test_return_card_waits_for_all_five_and_follows_the_last_seed() -> void:
	Homeward.state()["drive"] = 6
	for k: int in Homeward.planets().size():
		(Homeward.state()["pct"] as Dictionary)[str(Homeward.planet_def(k)["id"])] = 1.0
	(Homeward.state()["pct"] as Dictionary)["rime"] = 0.99999
	assert_true(Objectives.home_route(true).is_empty())
	(Homeward.state()["pct"] as Dictionary)["rime"] = 1.0
	assert_eq(Objectives.home_route(false)["id"], "home_return")
	assert_eq(Objectives.home_route(true)["id"], "home_drive_7")
	Homeward.state()["drive"] = 7
	assert_eq(Objectives.home_route(true)["id"], "home_last_seed")
	GameState.flags["home_last_seed"] = true
	assert_eq(Objectives.home_route(true)["id"], "home_launch")
	Homeward.state()["done"] = true
	assert_true(Objectives.home_route(true).is_empty())


func _arrival(share: float, loaded: bool = true) -> ReturnYard:
	var yard: ReturnYard = autofree(ReturnYard.new())
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = autofree(OrbitSites.new())
	var survey: ReturnSurvey = autofree(ReturnSurvey.new())
	survey.fraction = share
	yard.orbit.sites.sm = survey
	yard.goals = autofree(Goals.new())
	yard.goals.world = yard
	yard.goals.load_chain()
	for g: Dictionary in yard.goals.chain:
		yard.goals._done[g.id] = true
		if g.id == "home_land_1":
			break
	if loaded:
		yard.orbit.layers = autofree(OrbitLayers.new())
	return yard


func test_first_free_return_sets_one_earned_target_after_away_work_and_keeps_the_rocket_open() -> void:
	Homeward.state().drive = 5
	Homeward.state().pct.verdance = 0.15
	assert_eq(StoryArc.verdance_return_hint(), "", "the outbound flight comes first")
	var early := _arrival(0.15)
	assert_eq(early.goals.chain[early.goals.current()[0]].id, "perfect_1")
	Homeward.make_planet_world(1)
	CradleMode.profile.current = 1
	assert_eq(SystemMap.launch_blocker(null, 0), "")
	assert_string_contains(StoryArc.verdance_return_hint(), "68%")
	var map: SystemMap = autofree(SystemMap.new())
	var detail: VBoxContainer = autofree(VBoxContainer.new())
	map._arc_rows(detail, 0, false)
	assert_eq(detail.get_child_count(), 2, "one reason under the existing fuel and power line")
	assert_eq((detail.get_child(1) as Label).text, StoryArc.verdance_return_hint())
	CradleMode.profile.current = 0
	var yard := _arrival(0.15, false)
	yard.goals.current()
	assert_false(GameState.flags.has("verdance_return_job"), "no target before away work is restored")
	(yard.orbit.sites.sm as ReturnSurvey).fraction = 0.188
	yard.orbit.layers = autofree(OrbitLayers.new())
	var g := yard.goals
	var i: int = g.current()[0]
	assert_eq(g.chain[i].id, "verdance_return_68")
	assert_eq(g.target_of(i), 0.2)
	assert_eq(g.value_of(i), 0.188)
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	ob.revealed = true
	var step := ob.current()
	assert_eq(ob.step_target(step).to, "hex")
	assert_string_contains(step.desc, "Fly on")
	assert_eq(SystemMap.launch_blocker(null, 1), "", "the optional job cannot gate a flight")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again := _arrival(0.1999)
	g = again.goals
	i = g.current()[0]
	assert_eq(g.target_of(i), 0.2, "Continue keeps the original finish line")
	assert_lt(g.value_of(i), g.target_of(i))
	(again.orbit.sites.sm as ReturnSurvey).fraction = 0.2
	g.quiet = true
	assert_eq(g.check(), i)
	g.complete(i)
	assert_eq(GameState.get_currency("cubes").to_float(), 20000.0)
	assert_eq(GameState.get_currency("parts").to_float(), 50.0)
	var paid := _arrival(0.2)
	assert_eq(paid.goals.chain[paid.goals.current()[0]].id, "perfect_1", "paid once for this limit")
	Homeward.techs().append("deep_drill")
	var drill := _arrival(0.2)
	assert_eq(drill.goals.chain[drill.goals.current()[0]].id, "verdance_return_80")


func test_pending_survey_finishes_at_the_old_limit_even_if_lumi_flies_out_for_the_drill() -> void:
	Homeward.state().drive = 5
	Homeward.make_planet_world(1)
	var g := _arrival(0.6799).goals
	assert_eq(g.target_of(g.current()[0]), 0.68)
	Homeward.techs().append("deep_drill")
	var returned := _arrival(0.683).goals
	var i: int = returned.current()[0]
	assert_eq(returned.chain[i].id, "verdance_return_68")
	assert_gte(returned.value_of(i), returned.target_of(i), "the crew's work counts too")
	assert_eq(Homeward.cap_for(0), 0.8)


func test_return_cleared_while_away_settles_then_offers_new_tool_job_before_continue() -> void:
	Homeward.state().drive = 5
	Homeward.make_planet_world(1)
	var old := _arrival(5933.0 / 8726.0).goals
	assert_eq(old.chain[old.current()[0]].id, "verdance_return_68")
	CradleMode.profile.current = 1
	Homeward.store_current(1375.0 / 5499.0)
	CradleMode.profile.current = 0
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var ob: Objectives = autofree(Objectives.new())
	ob.revealed = true
	ob.world = _arrival(6570.0 / 8726.0)
	assert_eq(ob.current().id, "verdance_return_68")
	assert_true(ob._fold_front(), "pay the original survey")
	assert_eq(GameState.get_currency("parts").to_float(), 50.0)
	var fresh := ob.current()
	assert_eq(fresh.id, "verdance_return_80", "new work should not require a reload")
	assert_eq(fresh.target, 0.76)
	assert_eq(SystemMap.launch_blocker(null, 1), "")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	ob.world = _arrival(6631.0 / 8726.0)
	assert_eq(ob.current().id, fresh.id)
	assert_eq(ob.current().target, fresh.target, "keep 76%, even within a quarter point")
	assert_false(ob._fold_front(), "one block left")
	(ob.world.orbit.sites.sm as ReturnSurvey).fraction = 6632.0 / 8726.0
	assert_true(ob._fold_front())
	assert_eq(GameState.get_currency("parts").to_float(), 100.0)
	assert_eq(GameState.get_currency("cubes").to_float(), 40000.0)
	ob.world = _arrival(0.79)
	assert_false(ob._fold_front())
	assert_eq(ob.current().id, "perfect_1", "a single offer per tool")
	assert_eq(GameState.get_currency("parts").to_float(), 100.0)


func test_map_shows_the_tool_for_current_return_work_and_retires_it_after_payment() -> void:
	Homeward.state().drive = 6
	Homeward.make_planet_world(1)
	var map := GlobeView.new()
	map.areas_fn = func() -> Array: return [{"name": "Landing Yard", "kind": "home", "ok": 578, "n": 940, "here": true}]
	var survey := {"counts": Vector2i(6570, 8726), "destination": ""}
	map.survey_fn = func() -> Dictionary: return survey
	add_child_autofree(map)
	Homeward.hud_override = 6570.0 / 8726.0
	for id: String in ["deep_drill", "tide_pump", "cryo_beacon", "heat_core"]:
		Homeward.techs().append(id)
		var yard := _arrival(Homeward.hud_override)
		var g := yard.goals
		var i := g.current()[0]
		var hint := StoryArc.verdance_return_hint()
		map._refresh_progress()
		assert_string_contains(map.read_progress().planet, hint)
		assert_eq(map.read_progress().here_pct, 61, "the yard still has its own progress")
		survey.destination = "Tank Hill"
		map._refresh_progress()
		assert_string_contains(map.read_progress().planet, "Tank Hill")
		assert_false(map.read_progress().planet.contains(hint), "named flight comes first")
		survey.destination = ""
		g.quiet = true
		(yard.orbit.sites.sm as ReturnSurvey).fraction = g.target_of(i)
		assert_eq(g.check(), i)
		map._refresh_progress()
		assert_false(map.read_progress().planet.contains(hint), "restore the signal after the survey")


func test_all_six_yards_and_system_button_fit_above_the_fold_after_a_tool_unlock() -> void:
	Homeward.state().drive = 6
	Homeward.make_planet_world(1)
	Homeward.hud_override = 6570.0 / 8726.0
	Homeward.techs().append("deep_drill")
	_arrival(Homeward.hud_override).goals.current()
	var view := SubViewport.new()
	view.size = Vector2i(960, 540)
	add_child_autofree(view)
	var map := GlobeView.new()
	var rows: Array = [{"name": "Landing Yard", "kind": "home", "here": true, "ok": 578, "n": 940}]
	for i: int in 5:
		# Several translations wrap across two lines.
		rows.append({"name": "Long translated yard name %d" % i, "kind": "awake", "ok": 600, "n": 940})
	map.areas_fn = func() -> Array: return rows
	map.survey_fn = func() -> Dictionary: return {"counts": Vector2i(6570, 8726)}
	map.open_system = func() -> void: pass
	map.travel_in_map = false
	view.add_child(map)
	map._root.visible = true
	map._rocket_card.visible = false
	map._sync_hint()
	map._refresh_progress()
	map._fit_top()
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1280, 720)]:
		view.size = size
		await get_tree().process_frame
		await get_tree().process_frame
		assert_eq(map._area_rows.get_child_count(), 6)
		assert_true(map._system_btn.is_visible_in_tree())
		assert_true(view.get_visible_rect().encloses(map._system_btn.get_global_rect()))
		assert_false(map._top_plate.get_global_rect().intersects(map._left_card.get_global_rect()))
	assert_eq(map._left_card.scale, Vector2.ONE)


func test_tidewell_opens_the_next_drive_without_cancelling_the_existing_survey() -> void:
	Ways.told()
	Homeward.state().drive = 5
	Homeward.make_planet_world(1)
	var offered := _arrival(5933.0 / 8726.0).goals
	assert_eq(offered.target_of(offered.current()[0]), 0.68)
	for k: int in [1, 2]:
		if k == 2:
			Homeward.make_planet_world(k)
		CradleMode.profile.current = k
		Homeward.store_current(0.25)
	CradleMode.profile.current = 0
	assert_eq(Homeward.progress_blocker(Homeward.drive_def(6)), "")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var yard := _arrival(5933.0 / 8726.0)
	var goal := yard.goals
	var i := goal.current()[0]
	assert_eq(goal.chain[i].id, "verdance_return_68")
	assert_eq(goal.check(), -1, "one more block still required")
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)
	(yard.orbit.sites.sm as ReturnSurvey).fraction = 5934.0 / 8726.0
	goal.quiet = true
	assert_eq(goal.check(), i)
	assert_eq(GameState.get_currency("parts").to_float(), 50.0)
	var again := _arrival(0.7).goals
	assert_eq(again.chain[again.current()[0]].id, "perfect_1", "no new job while the drive is ready")


func test_old_verdance_survey_is_paid_once_when_crew_and_restoration_finished_while_away() -> void:
	Homeward.state().drive = 5
	Homeward.make_planet_world(1)
	var issued := _arrival(0.6799).goals
	assert_eq(issued.chain[issued.current()[0]].id, "verdance_return_68")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	Homeward.state().drive = 6
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
		if k > 0:
			Homeward.state().pct[Homeward.planet_def(k).id] = 1.0
			Homeward.grant_techs(k)
	assert_true(StoryArc.full())
	var yard := _arrival(1.0, false)
	assert_eq(Homeward.store_current(1.0), [0] as Array[int])
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	assert_false(ob._fold_front(), "wait for the live land count")
	yard.orbit.layers = autofree(OrbitLayers.new())
	assert_true(ob._fold_front(), "settle while the final trip has priority")
	assert_eq(Objectives.home_route(true).id, "home_drive_7")
	assert_eq(GameState.get_currency("cubes").to_float(), 20000.0)
	assert_eq(GameState.get_currency("parts").to_float(), 50.0)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	ob.world = _arrival(1.0)
	assert_false(ob._fold_front())
	assert_eq((GameState.flags.get("goals_done", []) as Array).count("verdance_return_68"), 1)
	assert_eq(GameState.get_currency("parts").to_float(), 50.0)


func test_clean_verdance_points_to_each_reachable_tool_before_hunting_for_optional_shards() -> void:
	Ways.told()
	Homeward.state().drive = 5
	Homeward.make_planet_world(1)
	# The 8,726-block earned return finished 42 goals, up to Chest Size 3.
	GameState.flags["goals_done"] = ["home_land_1", "verdance_return_68", "perfect_1", "compartment_3"]
	GameState.flags["verdance_return_job"] = {"id": "verdance_return_68", "target": 16}
	var ob: Objectives = autofree(Objectives.new())
	ob.revealed = true
	for k: int in range(1, Homeward.planets().size()):
		Homeward.hud_override = 1.0
		Homeward.store_current(1.0)
		var yard := _arrival(1.0)
		ob.world = yard
		ob._refresh_route()
		if k == 3:
			assert_eq(Objectives.texts(ob.current())[0], tr("Build the Mk VI drive"))
			assert_string_contains(ob.current().get("desc", ""), Homeward.planet_name(k))
			assert_true(Homeward.discovered(k), "Rime's own rocket tab offers the drive")
			assert_false(Homeward.can_reach(k))
			var due: Dictionary = Homeward.next_drive().cost
			assert_eq(ob.step_price(ob.current()), due)
			GameState.currencies = {"cubes": BigNum.from_float(due.cubes), "parts": BigNum.from_float(due.parts - 1)}
			var card := ObjectiveCard.new()
			add_child_autofree(card)
			card.objectives = ob
			card.visible = true
			card._step_t = ObjectiveCard.WHY_S + 1.0
			card._process(0.1)
			assert_true(card._why.visible)
			assert_string_contains(card._why.text, Homeward.planet_name(k))
			assert_false(card._hint.visible, "on cleared land the route replaces digging for Parts")
			assert_true(card._chips.visible)
			assert_eq(card._chips.get_child_count(), 2)
			GameState.add_currency("parts", BigNum.from_float(1))
			card._process(0.1)
			assert_false(card._chips.visible, "fully funded")
			assert_true(Homeward.buy_drive(), "paid on Verdance from the Rime tab")
			ob._refresh_route()
			assert_eq(ob.step_price(), {})
			card._process(0.1)
			assert_false(card._chips.visible)
			assert_true(card._why.visible, "the tool destination stays after payment")
		assert_true(Homeward.unlocked(k), "the suggested world is available from the current rocket")
		var tool := str(Homeward.tech_defs()[k - 1].id)
		assert_eq(Objectives.texts(ob.current())[0], StoryArc.tool_goal(tool))
		assert_string_contains(ob.current().get("desc", ""), tr("Other planets"))
		assert_ne(ob.step_target(ob.current()).to, "hex", "no remaining counted scrap")
		assert_false(yard.goals._done.has("shards_1"), "free-play jobs remain untouched")
		if k > 1:
			Homeward.make_planet_world(k)
		CradleMode.profile.current = k
		Homeward.hud_override = 0.25
		Homeward.store_current(0.25)
		assert_true(Homeward.has_tech(tool))
		CradleMode.profile.current = 0
	Homeward.hud_override = 1.0
	assert_eq(Homeward.store_current(1.0), [0] as Array[int])
	ob._refresh_route()
	assert_eq(ob.current().id, "shards_1", "the hint retires as soon as Verdance is complete")


func test_paid_survey_can_suggest_one_unvisited_yard_on_the_actual_rocket_list() -> void:
	var prior := GameState.orbit
	GameState.orbit = {"rocket_site": 0}
	Homeward.make_planet_world(1)
	Homeward.state().drive = 5
	Homeward.hud_override = 0.16
	GameState.flags = {"goals_done": ["home_land_1"], "rocket_tier": 3}
	var yard := _arrival(0.151)
	var picker: ReturnPicker = autofree(ReturnPicker.new())
	picker.sm = yard.orbit.sites.sm
	picker.purpose = autofree(HubPurpose.new())
	picker.purpose.site = 0
	picker.rocket_spot = autofree(Node3D.new())
	picker.rows = [{"site": 9, "name": "Garden Row"}, {"site": 1, "name": "Crane Court", "locked": "Upgrade"},
		{"site": 3, "name": "Tank Hill"}, {"site": 5, "name": "Bus Depot"}]
	yard.orbit.sites = picker
	var o: Objectives = autofree(Objectives.new())
	o.world = yard
	o.revealed = true
	assert_eq(o.current().id, "verdance_return_68")
	assert_eq(o.return_invite_until_ms, 0)
	o._goal_seen = o._goal_index()
	(picker.sm as ReturnSurvey).fraction = 0.16
	o._complete_goal()
	assert_gt(o.return_invite_until_ms, Time.get_ticks_msec())
	assert_eq(GameState.get_currency("parts").to_float(), 50.0)
	for site: int in [9, 7, 8, 2, 4]:
		HubPlan.state(site)["woken"] = true
	HubPlan.state(3)["seen"] = true
	var director := GlimDirector.new()
	director.name = "GlimDirector"
	yard.add_child(director)
	var juno := director.guide
	var cue := juno.next_cue(o)
	assert_eq(cue.get("id"), "return_yard")
	assert_string_contains(str(cue.get("text")), "Bus Depot")
	assert_eq(o.current().id, "perfect_1", "an invitation does not replace the card")
	picker.so = yard.orbit
	yard.orbit.w = yard
	yard.objectives = o
	assert_eq(picker._picker_destinations()[0].site, 9, "no change before Juno speaks")
	juno._invitation = cue
	var first: Dictionary = picker._picker_destinations()[0]
	assert_eq(first.site, 5)
	assert_true(first.get("preferred", false), "confirm follows Juno even on a free-play card")
	yard.goals._done["perfect_1"] = true
	assert_eq(picker._picker_destinations()[0].site, 9, "a new goal retires the old invitation")
	yard.goals._done.erase("perfect_1")
	HubPlan.state(3).erase("seen")
	assert_eq(picker._picker_destinations()[0].site, 9, "never substitute a different stop")
	HubPlan.state(3)["seen"] = true
	var expires := o.return_invite_until_ms
	o.return_invite_until_ms = 0
	assert_eq(picker._picker_destinations()[0].site, 9, "normal focus after the invitation")
	o.return_invite_until_ms = expires
	assert_eq(SystemMap.launch_blocker(null, 1), "")
	GameState.flags["glim_guide"] = {"return_yard": true}
	assert_ne(juno.next_cue(o).get("id"), "return_yard")
	GameState.flags.erase("glim_guide")
	GameState.flags["rocket_tier"] = 1
	assert_eq(juno._return_destination(yard), "", "no supply capacity")
	GameState.flags["rocket_tier"] = 3
	picker.rows.pop_back()
	assert_eq(juno._return_destination(yard), "", "do not suggest a town outside the picker")
	GameState.orbit = prior


func test_paid_return_guides_automated_yard_without_granting_a_manual_sale() -> void:
	var prior := GameState.orbit
	GameState.orbit = {"rocket_site": 0}
	Homeward.make_planet_world(1)
	Homeward.state().drive = 5
	Homeward.hud_override = 0.151
	GameState.flags = {"rocket_tier": 3}
	GameState.stats = {"cubes_cashed": 9, "robot_bales": 300}
	var yard := _arrival(0.151)
	yard.goals._done.erase("cash_10")
	GameState.flags.goals_done = yard.goals._done.keys()
	for site: int in [9, 7, 8, 2, 4]:
		HubPlan.state(site)["woken"] = true
	var juno := GlimDirector.new()
	juno.name = "GlimDirector"
	yard.add_child(juno)
	var picker: ReturnPicker = autofree(ReturnPicker.new())
	picker.sm = yard.orbit.sites.sm
	picker.purpose = autofree(ReturnTown.new())
	picker.purpose.site = 0
	picker.rocket_spot = Node3D.new()
	add_child_autofree(picker.rocket_spot)
	picker.rocket_spot.position = Vector3(8, 3, 12)
	picker.rows = [{"site": 1, "name": "Crane Court", "locked": "Upgrade"}, {"site": 5, "name": "Bus Depot"}]
	yard.orbit.sites = picker
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	ob.revealed = true
	ob.chain = PlanetSteps.objectives(Economy.read_json(Objectives.PATH).objectives)
	ob.step = ob.chain.size()
	ob._refresh_route()
	assert_eq(ob.current().id, "verdance_return_68", "earn the survey before suggesting a flight")
	(picker.sm as ReturnSurvey).fraction = 0.16
	Homeward.hud_override = 0.16
	ob._goal_seen = ob._goal_index()
	ob._complete_goal()
	ob._refresh_route()
	var offer := ob.current()
	assert_eq(offer.id, "return_yard")
	assert_eq(ObjectiveCard.title_of(offer), tr("Fly to %s") % "Bus Depot")
	assert_eq(ObjectiveCard.picture_of(offer), "rocket")
	assert_eq(offer.get("_survey_stop"), "Bus Depot")
	assert_eq(ob.step_target(offer).get("pos"), picker.rocket_spot.global_position)
	assert_eq(juno.guide.next_cue(ob).get("id"), "return_yard")
	assert_eq(SystemMap.launch_blocker(null, 1), "")
	assert_false(yard.goals._done.has("cash_10"))
	assert_eq(GameState.stats.cubes_cashed, 9)
	assert_eq(GameState.get_currency("cubes").to_float(), 20000.0)

	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	yard.goals.load_chain()
	var resumed: Objectives = autofree(Objectives.new())
	resumed.world = yard
	resumed.revealed = true
	resumed.chain = ob.chain
	resumed.step = ob.step
	resumed._refresh_route()
	assert_eq(resumed.current().id, "return_yard")
	assert_eq(resumed.return_invite_until_ms, 0, "Continue keeps the marker without replaying the line")
	assert_eq(resumed.step_target(resumed.current()).get("pos"), picker.rocket_spot.global_position)
	picker.purpose.site = 5
	HubPlan.state(5)["seen"] = true
	resumed._refresh_route()
	assert_eq(resumed.current().id, "visit_5", "the local job takes over on landing")
	picker.purpose.site = 0
	resumed._refresh_route()
	assert_eq(resumed.current().id, "cash_10", "only a locked and a visited town remain")
	picker.rows.append({"site": 3, "name": "Tank Hill"})
	resumed._refresh_route()
	assert_string_contains(ObjectiveCard.title_of(resumed.current()), "Tank Hill")
	var visited := GameState.orbit.duplicate(true)
	for entry: Dictionary in HubPlan.entries("verdance"):
		if not HubPlan.is_main("verdance", entry.site):
			HubPlan.state(entry.site)["seen"] = true
	picker.rows[1]["state"] = "Asleep: 2 of 4 hexes clean"
	resumed._refresh_route()
	var back := resumed.current()
	assert_eq(back.get("_survey_stop"), "Bus Depot")
	assert_eq(back.get("text"), "Back to Bus Depot")
	assert_eq(back.get("desc"), picker.rows[1].state)
	assert_eq(juno.guide._return_destination(yard), "", "skip the first crew invitation on a revisit")
	assert_false(resumed._return_yard(-1).has("_goal"), "no challenge index when none remain")
	assert_eq(resumed._return_yard(-1).get("_survey_stop"), "Bus Depot")
	GameState.orbit = visited
	for i: int in 6:
		picker.sm.sites.append({"cell": i})
	picker.purpose.site = 5
	GameState.orbit["rocket_site"] = 5
	resumed._refresh_route()
	assert_eq(resumed.current().id, "visit_5")
	yard.patch = autofree(Patch.new())
	resumed.waypoint = autofree(Waypoint.new())
	resumed.waypoint.set_target(Vector3.ZERO)
	resumed.situation = "Carry a bale"
	resumed.situation_to = "depot"
	HubPlan.state(5)["woken"] = true
	picker.purpose.woke.emit(5)
	assert_eq(resumed.current().id, "return_yard", "no frame of Sell 10 bales before the next flight")
	assert_string_contains(ObjectiveCard.title_of(resumed.current()), "Tank Hill", "another yard after the Last Bus")
	assert_eq(resumed.situation, "")
	assert_true(resumed.waypoint.points_to(picker.rocket_spot.global_position))
	assert_false(yard.goals._done.has("cash_10"))
	assert_eq(GameState.stats.cubes_cashed, 9)
	yard.patch = null

	# Once the last yard wakes the crew can keep advancing the land survey
	# without another reward or a personal sale from Lumi.
	var partial := GameState.orbit.duplicate(true)
	for entry: Dictionary in HubPlan.entries("verdance"):
		var site := int(entry.site)
		if not HubPlan.is_main("verdance", site):
			HubPlan.state(site).merge({"seen": true, "woken": true}, true)
	assert_eq(HubPlan.next_site("verdance"), -1)
	for mark: Array in [[0.16, 0.20], [0.20, 0.25], [0.66, 0.68]]:
		Homeward.hud_override = mark[0]
		(picker.sm as ReturnSurvey).fraction = mark[0]
		resumed._refresh_route()
		var card := resumed.current()
		assert_eq(card.id, "home_restore")
		assert_eq(card.type, "planet_pct")
		assert_almost_eq(resumed.target_of(card), mark[1], 0.000001)
		assert_eq(resumed.step_target(card).to, "hex")
		assert_false(resumed._fold_front())
	Homeward.hud_override = 0.68
	(picker.sm as ReturnSurvey).fraction = 0.68
	resumed._refresh_route()
	var trip := resumed.current()
	assert_eq(ObjectiveCard.title_of(trip), StoryArc.tool_goal("deep_drill"))
	assert_eq(resumed.step_target(trip).get("pos"), picker.rocket_spot.global_position)
	assert_eq(GameState.stats.cubes_cashed, 9)
	assert_false(yard.goals._done.has("cash_10"))
	assert_eq(GameState.get_currency("cubes").to_float(), 20000.0)
	assert_eq(GameState.get_currency("parts").to_float(), 50.0)

	GameState.orbit = partial
	Homeward.hud_override = 0.16
	(picker.sm as ReturnSurvey).fraction = 0.16
	resumed._refresh_route()
	GameState.stats.cubes_cashed = 10
	assert_true(resumed._fold_front())
	resumed._refresh_route()
	assert_eq(resumed.current().id, "perfect_1", "later optional jobs keep their turn")
	assert_eq(GameState.get_currency("cubes").to_float(), 20080.0)
	assert_false(resumed._fold_front())
	assert_eq(GameState.flags.goals_done.count("cash_10"), 1)
	GameState.orbit = prior


func test_staffed_final_yard_offers_the_drill_before_the_required_flight() -> void:
	var prior := GameState.orbit
	GameState.orbit = {"rocket_site": 0}
	Homeward.make_planet_world(1)
	Homeward.state().drive = 5
	Homeward.hud_override = 0.3363
	GameState.flags = {"rocket_tier": 3, "verdance_return_job": {"id": "verdance_return_68", "target": 16}}
	var yard := _arrival(0.3363)
	yard.goals._done["verdance_return_68"] = true
	GameState.flags.goals_done = yard.goals._done.keys()
	yard.goals.load_chain()
	for entry: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(entry.site))["woken"] = true
	var picker: ReturnPicker = autofree(ReturnPicker.new())
	picker.sm = yard.orbit.sites.sm
	picker.purpose = autofree(ReturnTown.new())
	picker.purpose.site = 0
	picker.rocket_spot = Node3D.new()
	add_child_autofree(picker.rocket_spot)
	yard.orbit.sites = picker
	var ob: Objectives = autofree(Objectives.new())
	ob.revealed = true
	assert_false(ob._return_yard(-1).has("_drill_option"), "world still loading")
	ob.world = yard
	ob._refresh_route()
	assert_eq(ob.current().id, "home_restore")
	assert_false(ob._home_route.has("_drill_option"), "an empty yard cannot promise away work")
	yard.fleet = autofree(ReturnCrew.new())
	var guide := GlimDirector.GuideVoice.new()
	var drill := StoryArc.tool_goal("deep_drill")
	for mark: Array in [[0.3363, 0.35], [0.35, 0.40], [0.66, 0.68]]:
		Homeward.hud_override = mark[0]
		(picker.sm as ReturnSurvey).fraction = mark[0]
		ob._refresh_route()
		assert_false(ob.current().has("_drill_option"), "no marker yet")
		# Supply the marker that a loaded SurveyRoute adds to this card.
		ob._home_route["_survey_cell"] = 17
		var card := ob.current()
		assert_almost_eq(ob.target_of(card), mark[1], 0.000001)
		assert_eq(ob.step_target(card).to, "hex")
		assert_eq(card._survey_cell, 17)
		assert_eq(card.desc, StoryArc.verdance_return_hint() + "\n" + drill)
		var cue := guide.task_cue(card, ob.step_target(card), ob)
		assert_eq(cue.get("id"), "home_restore/drill", "one speech key across milestones")
		assert_string_contains(cue.text, drill)
		ob._home_route["_survey_stop"] = "Bus Depot"
		assert_false(ob.current().has("_drill_option"), "the next yard takes priority")
	Homeward.hud_override = 0.68
	(picker.sm as ReturnSurvey).fraction = 0.68
	ob._refresh_route()
	assert_eq(ObjectiveCard.title_of(ob.current()), drill)
	assert_eq(ob.step_target(ob.current()).get("pos"), picker.rocket_spot.global_position)
	assert_false(ob.current().has("_drill_option"))
	var trip := ob.current()
	var pad := ob.step_target(trip)
	assert_eq(guide.task_cue(trip, pad, ob).get("id"), "home_restore/drill_limit")
	Homeward.techs().append("deep_drill")
	assert_ne(guide.task_cue(trip, pad, ob).get("id"), "home_restore/drill_limit", "retire even on the previous card")
	ob._refresh_route()
	assert_false(ob._home_route.has("_drill_option"), "the drill is already aboard")
	GameState.orbit = prior


func test_paid_survey_keeps_land_targets_after_starter_goals_and_pays_optional_work() -> void:
	var prior := GameState.orbit
	GameState.orbit = {"rocket_site": 0}
	Homeward.make_planet_world(1)
	Homeward.state().drive = 5
	Homeward.hud_override = 0.30
	GameState.flags = {"rocket_tier": 3, "verdance_return_job": {"id": "verdance_return_68", "target": 16}}
	var yard := _arrival(0.30)
	yard.goals._done["verdance_return_68"] = true
	yard.goals._done["compartment_3"] = true
	GameState.flags.goals_done = yard.goals._done.keys()
	yard.goals.load_chain()
	var ob: Objectives = autofree(Objectives.new())
	ob.world = yard
	ob.revealed = true
	ob.chain = PlanetSteps.objectives(Economy.read_json(Objectives.PATH).objectives)
	ob.step = ob.chain.size()
	for entry: Dictionary in HubPlan.entries("verdance"):
		var site := int(entry.site)
		if not HubPlan.is_home("verdance", site) and site != 5:
			HubPlan.state(site)["woken"] = true
	ob._refresh_route()
	assert_eq(ob.current().id, "perfect_1")
	ob._goal_seen = ob._goal_index()
	HubPlan.state(5)["woken"] = true
	ob._refresh_route()
	assert_eq(ob.current().id, "home_restore")
	assert_almost_eq(ob.target_of(ob.current()), 0.35, 0.000001)
	assert_false(ob._fold_front())
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)

	GameState.stats["perfect_cubes"] = 1
	ob._refresh_route()
	assert_false(ob._fold_front(), "a previously visible goal finishes on the card")
	assert_eq(ob.current().id, "perfect_1")
	ob._complete_goal()
	ob._refresh_route()
	assert_eq(ob.current().id, "home_restore")
	assert_eq(GameState.get_currency("cubes").to_float(), 40.0)
	GameState.stats["shards_found"] = 1
	ob._refresh_route()
	assert_true(ob._fold_front(), "an unseen goal still pays quietly")
	assert_eq(ob.current().id, "home_restore")
	assert_false(ob._fold_front())
	assert_eq(GameState.flags.goals_done.count("perfect_1"), 1)
	assert_eq(GameState.flags.goals_done.count("shards_1"), 1)
	assert_eq(GameState.get_currency("cubes").to_float(), 100.0)

	for goal: Dictionary in yard.goals.chain:
		yard.goals._done[goal.id] = true
	Homeward.hud_override = 0.35
	(yard.orbit.sites.sm as ReturnSurvey).fraction = 0.35
	ob._refresh_route()
	assert_eq(ob._goal_index(), -1)
	assert_almost_eq(ob.target_of(ob.current()), 0.40, 0.000001, "the next marker needs no unpaid goal")
	GameState.orbit = prior


func test_verdance_restoration_and_home_credit_do_not_wait_for_optional_goals() -> void:
	Homeward.make_planet_world(1)
	Homeward.state().drive = 6
	GameState.flags["goals_done"] = ["home_land_1"]
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
	var yard := _arrival(0.32)
	yard.goals._done["perfect_1"] = true
	yard.goals._done["compartment_3"] = true
	var o: Objectives = autofree(Objectives.new())
	o.world = yard
	o.revealed = true
	assert_eq(o.current().id, "shards_1")
	Homeward.hud_override = 0.32
	o._refresh_route()
	assert_eq(o.current().id, "home_restore")
	assert_eq(o.step_target(o.current()).to, "hex")
	assert_eq(o.current().target, 0.35)
	assert_string_contains(o.current().desc, "68%")
	Homeward.hud_override = 0.68
	o._refresh_route()
	assert_eq(o.current().desc, StoryArc.tool_goal("deep_drill"))
	assert_ne(o.step_target(o.current()).to, "hex")
	for d: Dictionary in Homeward.planets():
		Homeward.state().pct[d.id] = 1.0
	yard.orbit.sites.sm.nearest = 0
	o._refresh_route()
	assert_eq(o.current().id, "home_drive_7")
	Homeward.state().drive = 7
	o._refresh_route()
	assert_eq(o.current().id, "home_last_seed")
	GameState.flags["home_last_seed"] = true
	o._refresh_route()
	assert_eq(o.current().id, "home_launch")
	assert_false(yard.goals._done.has("shards_1"), "preserve the side job for free play")


func test_the_tool_target_follows_the_trip_then_leaves_both_maps_and_the_memo() -> void:
	Homeward.state().drive = 5
	Homeward.store_current(0.67999)
	assert_eq(StoryArc.local_tool_goal(1), "", "keep the first trip's own purpose")
	Homeward.store_current(0.68)
	var line := StoryArc.tool_goal("deep_drill")
	assert_string_contains(line, "25%")
	assert_string_contains(line, Homeward.planet_name(1))
	assert_eq(StoryArc.local_tool_goal(2), "", "only the source has that job")
	var panel: SystemMap = autofree(SystemMap.new())
	var destination: VBoxContainer = autofree(VBoxContainer.new())
	panel._arc_rows(destination, 1, false)
	assert_eq(destination.get_child_count(), 2, "the target replaces the generic reason")
	assert_eq((destination.get_child(1) as Label).text, line)
	Homeward.make_planet_world(1)
	CradleMode.profile.current = 1
	PlanetCfg.current = "ochre"
	var here: VBoxContainer = autofree(VBoxContainer.new())
	panel._arc_rows(here, 1, true)
	assert_eq(here.get_child_count(), 2)
	assert_eq((here.get_child(1) as Label).text, line)
	var map := GlobeView.new()
	map.areas_fn = func() -> Array: return [{"name": "Old Haul Depot", "kind": "home", "ok": 10, "n": 10, "here": true}]
	var survey := {"counts": Vector2i(1374, 5499)}
	map.survey_fn = func() -> Dictionary: return survey
	add_child_autofree(map)
	Homeward.store_current(1374.0 / 5499.0)
	map._refresh_progress()
	assert_eq(map.read_progress().here_pct, 100)
	assert_eq(map.read_progress().pct, 24)
	assert_string_contains(map.read_progress().planet, line)
	assert_string_contains(WorldBanner.planet_notes(1), line)
	assert_false(Homeward.has_tech("deep_drill"))
	assert_eq(SystemMap.launch_blocker(null, 0), "", "a tool is never a return fare")
	survey.counts.x = 1375
	Homeward.store_current(1375.0 / 5499.0)
	assert_true(Homeward.has_tech("deep_drill"))
	assert_eq(Homeward.cap_for(0), 0.80)
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	map._refresh_progress()
	assert_false(map.read_progress().planet.contains(line))
	assert_false(WorldBanner.planet_notes(1).contains(line))
	var finished: VBoxContainer = autofree(VBoxContainer.new())
	panel._arc_rows(finished, 1, true)
	assert_eq(finished.get_child_count(), 1)
	assert_eq(StoryArc.local_tool_goal(2), "", "Verdance still has room below the new limit")


func test_a_later_world_can_also_need_the_trip_while_verdance_is_below_its_limit() -> void:
	Homeward.state().drive = 5
	Homeward.store_current(0.15)
	Homeward.make_planet_world(1)
	CradleMode.profile.current = 1
	Homeward.store_current(0.74999)
	assert_eq(StoryArc.local_tool_goal(2), "")
	Homeward.store_current(0.75)
	assert_eq(StoryArc.local_tool_goal(2), StoryArc.tool_goal("tide_pump"))
	assert_eq(StoryArc.local_tool_goal(4), "", "the next tool waits for its own limit")
	assert_eq(Homeward.stored_pct(0), 0.15)


func test_research_row_keeps_the_planet_target_and_the_local_prerequisite() -> void:
	var study := Research.def("dune_charts")
	study["study_only"] = false  # the lists leave studies without an effect out; its row still shows the rule
	for id: String in ["field_notebook", "conveyor", "auto_baler", "recycler", "haul_routes"]:
		Research.grant(id)
	Homeward.state().drive = 5
	Homeward.store_current(0.68)
	var prior := tr(str(Research.def("rocket_cargo").name))
	var line := StoryArc.tool_goal("deep_drill")
	assert_eq(Research.reason("dune_charts"), line)
	var find := func(row: Dictionary) -> bool: return row.id == "dune_charts"
	assert_eq(BenchLists.research().filter(find)[0].requires, prior)
	Homeward.make_planet_world(1)
	var locked: Dictionary = BenchLists.research().filter(find)[0]
	assert_eq(locked.state, "locked")
	assert_string_contains(locked.requires, prior)
	assert_string_contains(locked.requires, line)
	assert_false(locked.has("act"))
	CradleMode.profile.current = 1
	Homeward.store_current(0.25)
	CradleMode.profile.current = 0
	assert_eq(BenchLists.research().filter(find)[0].requires, prior)
	assert_false(Research.can_start("dune_charts"))
	Research.grant("rocket_cargo")
	assert_eq(BenchLists.research().filter(find)[0].state, "short", "cost still applies")
	study["study_only"] = true
	assert_eq(BenchLists.research().filter(find), [])


func test_verdance_return_follows_legacy_unlock_order_and_never_promises_blocked_land() -> void:
	Homeward.state().drive = 6
	# All four ports are charted in this older profile. It can collect
	# the Heat Core before the Cryo Beacon.
	for k: int in range(1, 5):
		Homeward.make_planet_world(k)
	for pair: Array in Homeward.planet_def(0).needs_tech:
		var tech := str(pair[0])
		var cap := float(pair[1])
		var src := Homeward.planet_index(str(Homeward.tech_def(tech).planet))
		assert_eq(Homeward.cap_for(0), cap)
		Homeward.hud_override = cap
		var line := StoryArc.verdance_return_hint()
		assert_eq(StoryArc.local_tool_goal(src), line)
		assert_string_contains(line, Homeward.tech_name(tech))
		assert_string_contains(line, Homeward.planet_name(src))
		assert_string_contains(line, "25%")
		var blocked := _arrival(cap)
		assert_eq(blocked.goals.chain[blocked.goals.current()[0]].id, "perfect_1")
		Homeward.state().pct[Homeward.planet_def(src).id] = 0.25
		assert_eq(Homeward.grant_techs(src), [tech] as Array[String])
		if Homeward.cap_for(0) < 1.0:
			assert_string_contains(StoryArc.verdance_return_hint(), Homeward.tech_name(tech))
	assert_eq(Homeward.cap_for(0), 1.0)
	assert_string_contains(StoryArc.verdance_return_hint(), "Finish restoring")
	Homeward.techs().erase("heat_core")
	Homeward.hud_override = 0.81
	assert_string_contains(StoryArc.verdance_return_hint(), "97%", "the last ground waits for Anvil")
	Homeward.techs().append("heat_core")
	assert_string_contains(StoryArc.verdance_return_hint(), "Finish restoring")


func test_verdance_rocket_follows_the_tool_trip_and_exposes_the_drive_purchase() -> void:
	Ways.told()
	var map := SystemMap.new()
	add_child_autofree(map)
	Homeward.state().drive = 5
	Homeward.make_planet_world(1)
	Homeward.hud_override = 1.0
	Homeward.state().pct.verdance = 0.68
	assert_eq(map._rocket_destination(0), 1, "first return for the drill")
	Homeward.state().pct.ochre = 0.25
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	Homeward.techs().append("deep_drill")
	map.open_map(false, true)
	assert_eq(map.selected, 2, "the crew has already reached the pump limit")
	assert_eq(map._first.text, tr("Launch"))
	assert_false(map._first.disabled)
	map.close_map()
	map.open_map()
	assert_eq(map.selected, 0, "the survey still starts at home")
	map.close_map()
	Homeward.make_planet_world(2)
	Homeward.techs().append("tide_pump")
	# A legacy profile can retain the tool with a lower local survey.
	Homeward.state().pct.tidewell = 0.14999
	var survey := Homeward.leave_text(2)
	assert_eq(StoryArc.verdance_return_hint(), survey)
	assert_eq(StoryArc.local_tool_goal(2), survey)
	var trip := Objectives._return_trip()
	assert_eq(trip.text, survey)
	assert_string_contains(trip.desc, Homeward.planet_name(2))
	assert_true(trip._tool_trip.is_empty(), "no drive price before the survey is complete")
	assert_true(Homeward.spot(3))
	assert_eq(map._rocket_destination(0), 2, "a sighting cannot replace the trip back to Tidewell")
	Homeward.state().pct.tidewell = Homeward.leave_pct(2)
	assert_eq(Objectives._return_trip().text, tr("Build the Mk VI drive"))
	for id: String in Homeward.next_drive().cost:
		GameState.currencies[id] = BigNum.from_float(Homeward.next_drive().cost[id])
	map.open_map(false, true)
	assert_eq(map.selected, 3, "the next route goes through Rime")
	assert_eq(map._first.text, tr("Build the drive"))
	assert_false(map._first.disabled)
	assert_eq(Homeward.drive(), 5, "selecting a destination spends nothing")
	if map._first.text == tr("Build the drive") and not map._first.disabled:
		map._first.pressed.emit()
	assert_eq(Homeward.drive(), 6)
	assert_eq(map.selected, 3, "keep the tool destination after payment")
	assert_eq(map._first.text, tr("Launch"))
	assert_false(map._first.disabled)
	map.close_map()
	map.open_map(false, true)
	assert_eq(map.selected, 3)
	assert_eq(map._first.text, tr("Launch"))
	map._select(1)
	map.close_map()
	map.open_map(false, true)
	assert_eq(map.selected, 1, "a pilot's explicit choice takes priority")
	map.close_map()
	Homeward.make_planet_world(3)
	Homeward.state().pct.rime = 0.25
	Homeward.techs().append("cryo_beacon")
	var fresh := SystemMap.new()
	autofree(fresh)
	assert_eq(fresh._rocket_destination(0), 4, "last tool for Verdance")
	Homeward.techs().append("heat_core")
	assert_eq(fresh._rocket_destination(0), 0, "no tool trip left")


func test_verdance_cleanup_yields_to_the_next_drive_and_the_home_trip() -> void:
	Ways.told()
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(2)
	Homeward.state().drive = 5
	Homeward.state().pct.tidewell = 0.25
	var drive := _arrival(0.19)
	assert_eq(drive.goals.chain[drive.goals.current()[0]].id, "perfect_1")
	Homeward.state().drive = 6
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
	var final := _arrival(0.25)
	assert_eq(final.goals.chain[final.goals.current()[0]].id, "perfect_1")
	Homeward.state().drive = 7
	assert_eq(StoryArc.verdance_return_hint(), "")
	assert_eq(Objectives.home_route(true).id, "home_last_seed")


func test_first_flight_goal_is_complete_on_return_to_verdance() -> void:
	var g: Goals = autofree(Goals.new())
	g.load_chain()
	var index := -1
	for i: int in g.chain.size():
		if g.chain[i]["id"] == "home_land_1":
			index = i
	assert_gte(index, 0)
	if index >= 0:
		Homeward.mirror_stats()
		assert_lt(g.value_of(index), g.target_of(index))
		Homeward.make_planet_world(1)
		CradleMode.profile["current"] = 1
		Homeward.mirror_stats()
		assert_eq(g.value_of(index), g.target_of(index))
		CradleMode.profile["current"] = 0
		GameState.stats = {"planets_visited": 1.0}  # Loading the predeparture world.
		Homeward.mirror_stats()
		assert_eq(g.value_of(index), g.target_of(index))


func test_wren_relay_survives_a_return_without_repairing_a_broken_mast() -> void:
	var wren: Wren = autofree(Wren.new())
	GameState.flags["signal_tower"] = 2
	CradleMode.bank()
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	GameState.flags = {"signal_tower": 0}
	assert_false(wren.awake())
	assert_eq(SignalTower.signal_label(), "")
	assert_eq(SignalTower.next_cost(), {"cubes": 50.0})
	GameState.flags["signal_tower"] = 1
	assert_eq(wren.stage(), 1)
	assert_string_contains(SignalTower.signal_label(), "50%")
	assert_eq(GameState.flags["signal_tower"], 1, "the yard owns its physical mast")
	GameState.flags["signal_tower"] = 3
	CradleMode.bank()
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.profile)))
	CradleMode.profile["current"] = 0
	GameState.flags = {"signal_tower": 2}
	assert_eq(wren.stage(), 2)
	assert_string_contains(SignalTower.signal_label(), "75%")
	assert_eq(SignalTower.next_cost(), SignalTower.cfg().tiers[3].cost)
	assert_true(GameState.stats.get("signal_tower_tiers", 0) == 0)
	CradleMode.profile = CradleMode.default_profile()
	assert_eq(SignalTower.tier(), 2, "a separate save has its own network")


func test_full_survey_and_missing_tools_share_one_actionable_map_line() -> void:
	Homeward.state().drive = 5
	# All four ports are charted in this older profile. It can collect
	# the Heat Core before the Cryo Beacon.
	for k: int in range(1, 5):
		Homeward.make_planet_world(k)
	var map := GlobeView.new()
	map.areas_fn = func() -> Array: return [{"name": "Landing Yard", "kind": "home", "ok": 42, "n": 42, "here": true}]
	var sample := {"counts": Vector2i(675, 1000), "destination": ""}
	map.survey_fn = func() -> Dictionary: return sample
	add_child_autofree(map)
	map._refresh_progress()
	assert_false(map.read_progress().planet.contains(Homeward.tech_name("deep_drill")), "stay on task below the tool limit")
	sample.counts = Vector2i(8726, 8726)
	Homeward.hud_override = 1.0
	for pair: Array in Homeward.planet_def(0).needs_tech:
		var tech := str(pair[0])
		var cap := roundi(float(pair[1]) * 100.0)
		map._refresh_progress()
		var data := map.read_progress()
		assert_eq(data.here_pct, 100)
		assert_eq(data.ok, 8726)
		assert_eq(data.pct, 100)
		assert_string_contains(data.planet, tr("Land %d%% clean  ·  %s %d%% restored") % [100, Homeward.planet_name(0), cap])
		assert_string_contains(data.planet, StoryArc.verdance_return_hint())
		assert_string_contains(data.planet, Homeward.tech_name(tech))
		sample.destination = "Garden Row"
		map._refresh_progress()
		assert_string_contains(map.read_progress().planet, sample.destination, "a marked trip has priority")
		sample.destination = ""
		Homeward.techs().append(tech)
	map._refresh_progress()
	assert_false(map.read_progress().planet.contains(Homeward.tech_name("heat_core")), "all tools on board")
	assert_eq(StoryArc.tool_goal(""), "")


func test_local_survey_does_not_erase_legacy_credit_or_repeat_a_finished_world() -> void:
	var map: GlobeView = autofree(GlobeView.new())
	var survey := {"n": 1000, "frac": 0.72, "pct": 72}
	Homeward.state().pct.verdance = 0.82
	assert_string_contains(map._restoration_note(survey), "82%")
	Homeward.state().pct.verdance = 1.0
	assert_eq(map._restoration_note(survey), "")
	var system: SystemMap = autofree(SystemMap.new())
	for shown: bool in [false, true]:
		if shown:
			Homeward.mark_beat(Homeward.GREEN_SHOWN)
		var card: VBoxContainer = autofree(VBoxContainer.new())
		system._arc_rows(card, 0, true)
		assert_eq(card.get_child_count(), 1, "a finished world keeps its gift without another tool target")
		assert_eq((card.get_child(0) as Label).text, StoryArc.gives_text(0))
		assert_eq(StoryArc.local_tool_goal(1), "")
	assert_false(Homeward.has_tech("deep_drill"), "preserving old credit does not grant a tool")


func test_follow_compact_cards_to_full_recovery_from_each_final_planet() -> void:
	for last: int in Homeward.planets().size():
		CradleMode.profile = CradleMode.default_profile()
		Homeward.state()["drive"] = 6
		for k: int in Homeward.planets().size():
			if k > 0:
				Homeward.make_planet_world(k)
			CradleMode.profile["current"] = k
			# This test exercises unrestricted recovery after all four tools are earned.
			Homeward.store_current(0.15 if k == 0 else 0.25)
			Homeward.mark_beat(StoryArc.exit_beat(k))
		assert_true(StoryArc.full())
		for offset: int in Homeward.planets().size():
			var k := (last + offset + 1) % Homeward.planets().size()
			CradleMode.profile["current"] = k
			assert_eq(Homeward.cap_for(k), 1.0)
			for step in 21:
				if Homeward.restored(k):
					break
				var card := Objectives.home_route(false, true)
				assert_string_contains(card.text, Homeward.planet_name(k))
				var before := Homeward.stored_pct(k)
				var target := float(card.get("target", 0.0))
				assert_gt(target, before)
				assert_lte(target - before, 0.050001)
				Homeward.store_current(target)
			assert_true(Homeward.restored(k))
			if not Homeward.all_restored():
				var next := StoryArc.next_unfinished()
				var flight := Objectives.home_route(false, true)
				assert_eq(flight.text, tr("Fly to %s") % Homeward.planet_name(next))
				assert_string_contains(flight.desc, Homeward.planet_name(next))
		assert_true(Homeward.all_restored())
		assert_eq(Objectives.home_route(false, true).id, "home_return")
		CradleMode.profile["current"] = 0
		assert_eq(Objectives.home_route(true, true).id, "home_drive_7")


func test_follow_return_cards_after_departing_at_fifteen_percent_without_tools() -> void:
	CradleMode.profile = CradleMode.default_profile()
	Homeward.state()["drive"] = 6
	for k: int in 5:
		if k > 0:
			assert_true(Homeward.unlocked(k))
			Homeward.make_planet_world(k)
		CradleMode.profile["current"] = k
		Homeward.store_current(0.15 if k < 4 else 0.5)
		Homeward.mark_beat(StoryArc.exit_beat(k))
	assert_false(Homeward.has_tech("deep_drill"))
	assert_false(Homeward.has_tech("tide_pump"))
	assert_false(Homeward.has_tech("cryo_beacon"))
	CradleMode.profile["current"] = 0
	var flights := {}
	for step in 110:
		if Homeward.all_restored():
			break
		var here := Homeward.current_planet()
		var card := Objectives.home_route(false, true)
		if card.get("type") == "planet_pct":
			var before := Homeward.stored_pct(here)
			var target := float(card.target)
			assert_lte(target - before, 0.050001)
			assert_lte(target, Homeward.cap_for(here))
			Homeward.store_current(target)
			assert_gt(Homeward.stored_pct(here), before)
			continue
		var destination := -1
		for k: int in 5:
			if card.get("text") == tr("Fly to %s") % Homeward.planet_name(k):
				destination = k
		if destination < 0 or destination == here:
			fail_test("Unusable flight instruction on %s: %s" % [Homeward.planet_name(here), card])
			return
		assert_true(Homeward.unlocked(destination))
		flights[destination] = true
		CradleMode.profile["current"] = destination
	assert_eq(flights.size(), 5)
	assert_true(Homeward.all_restored())
	assert_eq(Objectives.home_route(false, true).id, "home_return")


func test_halfway_records_have_one_personal_reply_even_after_reentry() -> void:
	for k in range(1, 5):
		Homeward.make_planet_world(k)
		CradleMode.profile["current"] = k
		var director := _welcome_radio()
		var key := director._pid() + "_half"
		director._doc_beat(key, "home_half")
		director._doc_beat(key, "home_half")
		var wr := director.world.wren as Wren
		assert_true(Codex.is_unlocked("homeward:" + key))
		assert_eq(wr._queue.size(), 1)
		assert_eq(wr._queue[0].text, StoryArc._lines(k, "half")[0])
		assert_false(director._opening_letter)


func test_onward_flight_names_unvisited_planet_after_the_local_story() -> void:
	Homeward.state()["drive"] = 5
	Homeward.state()["pct"]["verdance"] = 0.15
	assert_true(Objectives._onward_flight().is_empty(), "keep the first boarding lesson")
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	Homeward.hud_override = Homeward.leave_pct(1) - 0.001
	Homeward.mark_beat(Homeward.leave_story_beat(1))  # Ochre's story has come to its way onward
	assert_true(Objectives._onward_flight().is_empty())
	Homeward.hud_override = Homeward.leave_pct(1)
	var o: Objectives = autofree(Objectives.new())
	o.revealed = true
	o.chain = [{"id": "ochre_exit", "type": "planet_pct", "target": Homeward.leave_pct(1)}]
	o._refresh_route()
	assert_true(o._home_route.is_empty(), "finish the cleanup step first")
	o.step = 1
	o._refresh_route()
	assert_eq(o.current().get("text"), "Fly to Tidewell")
	assert_string_contains(str(o.current().get("desc")), "Other planets")
	assert_ne(o.step_target(o.current()).get("to"), "hex")
	Homeward.make_planet_world(2)
	Ways.told()
	assert_true(Objectives._onward_flight().is_empty(), "return visits keep their own objectives")
	CradleMode.profile["current"] = 2
	assert_true(Objectives._onward_flight().is_empty(), "Rime needs the next drive")
	Homeward.state()["drive"] = 6
	assert_eq(Objectives._onward_flight().get("text"), "Fly to Rime")
