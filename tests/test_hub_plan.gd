extends GutTest
## [v6hubs] Every hub's purpose (planet/sites/hub_plan.gd, data/planets.json "verdance".hubs): the
## data is whole, the rocket lists the right hubs, a wake gives what the hub gives, boosts apply,
## and the picker's rows say why to go.

const LANDMARKS: Array[String] = ["water_tower", "crane", "ferris_wheel", "radio_mast", "smokestack", "old_bus", "windpump", "lighthouse", "tower_crane"]

var _orbit: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _upgrades: Dictionary
var _research: Variant
var _active: String


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate(true)
	_upgrades = GameState.upgrades.duplicate(true)
	_research = Research.state().duplicate(true)
	_active = HubPlan.active_planet
	GameState.orbit = {"schema": 1}
	for site: int in range(1, 16):  # these are about the steps after the base's bin (test_far_yard.gd has that one)
		FarYard.mark_built(site, FarYard.BIN)
	HubPlan.active_planet = "verdance"


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	GameState.upgrades = _upgrades
	var st: Dictionary = Research.state()
	st.clear()
	st.merge(_research)
	Research.reload()
	HubPlan.active_planet = _active
	for site: int in _own_chains:
		if _own_chains[site] == null:
			HubPlan.entry("ochre", site).erase("chain")
		else:
			HubPlan.entry("ochre", site)["chain"] = _own_chains[site]
	_own_chains.clear()
	HubPlan.reload()


## Ochre's own job list at a base is its planet's business and may change; these tests need the
## planet's plain list (clean, workbench, wake) and get it here. after_each puts the real one back.
var _own_chains: Dictionary = {}

func _plain_jobs(site: int) -> void:
	var e: Dictionary = HubPlan.entry("ochre", site)
	_own_chains[site] = e.get("chain")
	e["chain"] = [{"do": "clean", "hexes": 6}, {"do": "build", "id": "bench"}]  # HubPlan.chain adds the bin and the wake


class LocalCrew extends HubPurpose:
	var robots: int = 0
	var repairs: int = 0
	var spots_ready := true
	var landmark_pos := Vector3.ZERO

	func landmark(_site: int) -> Dictionary:
		return {"pos": landmark_pos} if landmark_pos != Vector3.ZERO else {}

	func build_target() -> Variant:
		return Vector3(12, 9, 5) if spots_ready else null

	func crew_summary(_i: int) -> Dictionary:
		return {"robots": robots}

	func robots_at(_i: int) -> int:
		return robots

	func _outposts_here(_i: int) -> int:
		return repairs


func _garden_row(prior_clears: int = 0) -> LocalCrew:
	var yard: LocalCrew = autofree(LocalCrew.new())
	yard.sm = autofree(SiteManager.new())
	yard.sm.cells = SphereCells.new(8)
	yard.sm.regions.resize(10)
	yard.sm.regions[9] = PackedInt32Array(range(8))
	yard.sm.cells.set_state(6, 5)  # water and land under the base do not count
	yard.sm.cells.flags[7] = SphereCells.F_HUB
	for c: int in prior_clears:
		yard.sm.cells.set_junk(c, 0.0)
	HubPlan.state(9).merge({"seen": true, "base": yard.clean_cells(9)})
	return yard


func test_return_counts_all_the_towns_without_moving_the_first_flight_goal() -> void:
	var old := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	assert_eq(HubPlan.awake_progress("verdance"), Vector2i(1, 6))
	for e: Dictionary in HubPlan.entries("verdance"):
		if HubPlan.is_main("verdance", e.site) and e.site != 0:
			HubPlan.state(e.site)["woken"] = true
	assert_eq(HubPlan.awake_progress("verdance"), Vector2i(6, 6))
	CradleMode.worlds().append({"index": 1, "planet": "ochre"})
	assert_eq(HubPlan.awake_progress("verdance"), Vector2i(6, 10))
	for n: int in range(7, 11):
		HubPlan.state(HubPlan.next_site("verdance"))["woken"] = true
		assert_eq(HubPlan.awake_progress("verdance"), Vector2i(n, 10))
		assert_eq(HubPlan.restored_main("verdance"), 6)
	CradleMode.profile = old


func test_expanded_hud_counts_finished_yards_after_the_last_wake() -> void:
	var yard := _garden_row()
	yard.site = 3  # Tank Hill
	yard.sm.cells = SphereCells.new(562)
	yard.sm.levels.resize(10)
	yard.sm.levels.fill(5)
	for i: int in 10:
		yard.sm.sites.append({"cell": 552 + i})
		yard.sm.regions[i] = PackedInt32Array([552 + i])
		if i != 0 and i != 6:
			HubPlan.state(i)["woken"] = true
	yard.sm.regions[2] = PackedInt32Array(range(552))  # Fairground
	yard.sm.cells.set_state(559, 5)  # No surveyed land at one base.
	for c: int in 551:
		yard.sm.cells.set_junk(c, 0.0)
	yard._update_levels()
	var before := yard.hud_lines()
	assert_string_contains(before.planet, "9/10", "Lake Light is still asleep")
	HubPlan.state(6)["woken"] = true
	yard._update_levels()
	assert_eq(HUD.split_line(yard.hud_lines().planet)[1], tr("%d of %d bases clean") % [0, 10], "neither 551/552 nor 0/0")
	yard.sm.cells.set_junk(551, 0.0)
	yard._update_levels()
	assert_eq(HUD.split_line(yard.hud_lines().planet)[1], tr("%d of %d bases clean") % [1, 10])
	yard.sm.cells.set_junk(552, 0.0)  # Landing Yard
	yard.sm.cells.set_junk(557, 0.0)  # Bus Depot
	yard._update_levels()
	yard._update_levels()
	assert_eq(yard.hud_lines().field, before.field, "the local row still reports Tank Hill")
	assert_eq(HUD.split_line(yard.hud_lines().planet)[1], tr("%d of %d bases clean") % [3, 10])


func test_first_hex_brings_in_local_help_for_the_next_three() -> void:
	var yard := _garden_row()
	var step: Dictionary = yard.current_step(9)
	assert_eq(step["do"], "clean")
	assert_eq(step["need"], 1)
	yard.sm.cells.set_junk(0, 0.0)
	assert_eq(yard.current_step(9)["id"], "bench")
	FarYard.mark_built(9, "bench")
	assert_eq(yard.current_step(9)["id"], "bot_bay")
	FarYard.mark_built(9, "bot_bay")
	assert_eq(yard.current_step(9)["do"], "robot")
	yard.robots = 1
	step = yard.current_step(9)
	assert_eq(step["do"], "clean")
	assert_eq(step["have"], 1, "Lumi's first hex still counts")
	assert_eq(step["need"], 4)
	yard.sm.cells.set_junk(1, 0.0)
	yard.sm.cells.set_junk(2, 0.0)
	assert_false(yard.can_wake(9))
	GameState.orbit = {"schema": 1}.merged(SliceOrbit.kept_keys(GameState.orbit))
	yard.sm.cells.set_state(2, 0)
	yard.sm.cells.set_junk(2, 1.0)
	assert_eq(yard.current_step(9)["have"], 3, "fresh junk after Continue keeps the best count")
	assert_eq(yard.steps(9)[0]["have"], 1, "the opening count stops at 1/1")
	yard.sm.cells.set_junk(2, 0.0)
	yard.sm.cells.set_junk(3, 0.0)
	assert_true(yard.can_wake(9))


func test_early_crew_leaves_only_two_cleanable_hexes_at_garden_row() -> void:
	var yard := _garden_row(4)
	assert_eq(yard.current_step(9)["do"], "clean")
	yard.sm.cells.set_junk(4, 0.0)
	assert_eq(yard.current_step(9)["id"], "bench")
	FarYard.mark_built(9, "bench")
	FarYard.mark_built(9, "bot_bay")
	yard.robots = 1
	assert_eq(yard.current_step(9)["need"], 2)
	assert_eq(yard.current_step(9)["have"], 1)
	assert_false(yard.can_wake(9))
	yard.sm.cells.set_junk(5, 0.0)
	assert_true(yard.can_wake(9))
	assert_eq(yard.cleaned_here(9), 2)
	assert_false(HubPlan.woken(9), "the wake must still be paid")


func test_spotless_before_arrival_still_requires_machines_and_a_robot() -> void:
	var yard := _garden_row(6)
	assert_eq(yard.cleaned_here(9), 0)
	assert_eq(yard.current_step(9)["id"], "bench")
	FarYard.mark_built(9, "bench")
	assert_eq(yard.current_step(9)["id"], "bot_bay")
	FarYard.mark_built(9, "bot_bay")
	assert_eq(yard.current_step(9)["do"], "robot")
	GameState.orbit = {"schema": 1}.merged(SliceOrbit.kept_keys(GameState.orbit))
	yard.sm.cells.set_state(2, 0)
	yard.sm.cells.set_junk(2, 1.0)
	yard.robots = 1
	assert_true(yard.can_wake(9), "returning litter must not reopen cleanup after Continue")


class RuinedYard extends LocalCrew:
	var ruin := {"hex": 2, "have": 28, "need": 50}

	func outpost_focus() -> Dictionary:
		return ruin


func test_gantry_quotes_the_outpost_at_a_distance_only_after_the_ground_is_ready() -> void:
	var yard: RuinedYard = autofree(RuinedYard.new())
	yard.sm = autofree(SiteManager.new())
	yard.sm.cells = SphereCells.new(8)
	yard.sm.regions.resize(10)
	yard.sm.regions[7] = PackedInt32Array(range(8))
	HubPlan.state(7).merge({"seen": true, "clean_best": 4})
	FarYard.mark_built(7, "bench")
	FarYard.mark_built(7, "bot_bay")
	yard.robots = 1
	var o := _yard_card(yard, "hub_wake_3")
	yard.site = 7
	var view := GoalsPanel.new()
	view.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(view)
	var hud := view.objective
	hud.bind(o)
	hud._process(12.0)
	assert_eq(o.current().desc, "Clean the hex with the ruined outpost.")
	assert_true(hud._bar.visible)
	assert_eq(hud._count.text, "28% / 50%")
	assert_false(hud._reward_row.visible)
	yard.ruin = {"price": {"cubes": 450, "parts": 26}}
	GameState.currencies.cubes = BigNum.from_float(450)
	GameState.currencies.parts = BigNum.from_float(25)
	hud._process(12.0)
	assert_true(hud._chips.visible)
	assert_false(hud._reward_row.visible)
	GameState.currencies.parts = BigNum.from_float(26)
	hud._process(12.0)
	assert_false(hud._chips.visible)
	var row := hud._reward_row
	assert_true(row.visible)
	assert_false(hud._count.visible)
	assert_false(hud._bar.visible)
	assert_eq(row.get_child_count(), 5)
	if row.get_child_count() == 5:
		assert_eq(row.get_child(0).text, "Repair outpost")
		assert_eq(row.get_child(1).currency, "cubes")
		assert_eq(row.get_child(2).text, "450")
		assert_eq(row.get_child(3).currency, "parts")
		assert_eq(row.get_child(4).text, "26")
	var original := TranslationServer.get_locale()
	for lang: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		hud._process(0.1)
		assert_lte(hud.get_combined_minimum_size().x, ObjectiveCard.W, lang)
		assert_true(row.visible, "%s should show the cube and gear, row width %s" % [lang, row.get_combined_minimum_size().x])
	TranslationServer.set_locale(original)
	view.expanded = true
	hud._process(0.1)
	assert_eq(hud._why.text, "Repair a ruined outpost.")
	assert_false(row.visible)


func test_previous_four_hex_save_at_gantry_still_needs_its_outpost() -> void:
	var yard: LocalCrew = autofree(LocalCrew.new())
	HubPlan.state(7).merge({"seen": true, "clean_best": 4})
	assert_eq(yard.current_step(7)["id"], "bench")
	FarYard.mark_built(7, "bench")
	FarYard.mark_built(7, "bot_bay")
	yard.robots = 1
	assert_eq(yard.current_step(7)["do"], "outposts")
	yard.repairs = 1
	assert_true(yard.can_wake(7))
	assert_false(HubPlan.woken(7), "the actual wake still needs to be paid for")
	assert_false(GameState.flags.get("rocket_piece_plates", false))


func test_data_is_whole() -> void:
	var es: Array = HubPlan.entries("verdance")
	assert_eq(es.size(), 10, "one entry per Verdance hub")
	var sites: Dictionary = {}
	var orders: Dictionary = {}
	var pieces: Dictionary = {}
	for e: Dictionary in es:
		var s: int = int(e["site"])
		assert_false(sites.has(s), "site %d listed once" % s)
		sites[s] = true
		assert_false(orders.has(int(e["order"])), "order %d used once" % int(e["order"]))
		orders[int(e["order"])] = true
		assert_true(s >= 0 and s < 10)
		assert_ne(str(e.get("name", "")), "", "hub %d has a name" % s)
		assert_ne(str(e.get("desc", "")), "", "hub %d says why to go" % s)
		assert_true(HubPlan.TOWN_NAMES.has(str(e.get("town", ""))), "hub %d town type" % s)
		assert_true(VerdanceSite.KINDS.has(str(e.get("town", ""))), "hub %d town is a look the site can build" % s)
		assert_true(HubPlan.landmark_kind("verdance", s) in LANDMARKS, "hub %d landmark kind" % s)
		assert_ne(str((e["landmark"] as Dictionary).get("name", "")), "")
		if HubPlan.is_home("verdance", s):
			assert_eq(s, 0, "home is the start site")
			assert_true(HubPlan.chain("verdance", s).is_empty())
			continue
		var ch: Array = HubPlan.chain("verdance", s)
		assert_eq(str((ch[ch.size() - 1] as Dictionary)["do"]), "wake", "hub %d's chain ends in the wake" % s)
		assert_true(e.get("gift") is Dictionary, "hub %d gives something" % s)
		if HubPlan.is_main("verdance", s):
			var pid: String = str((e["piece"] as Dictionary)["id"])
			assert_false(pieces.has(pid), "one rocket piece per hub")
			pieces[pid] = true
			assert_false(e.has("boosts"), "Verdance's per-hub multiplier is Hub.trade_mult, not a boost")
			assert_ne(str(e.get("hint", "")), "", "main hub %d has an arrival line" % s)
		var g: Dictionary = e["gift"]
		if g.has("research"):
			assert_true(Research.exists(str(g["research"])), "gift research exists")
		if g.has("design"):
			assert_false(Designs.def(str(g["design"])).is_empty(), "gift design exists")
	assert_eq(HubPlan.main_total("verdance"), 6)
	assert_eq(pieces.size(), 5, "hubs 2-6 each give a rocket piece")


func test_rocket_lists_home_restored_and_next() -> void:
	var first: int = HubPlan.next_site("verdance")
	assert_eq(first, 9, "Garden Row is the first stop")
	var listed: Array = []
	for i: int in 10:
		if HubPlan.listed("verdance", i):
			listed.append(i)
	assert_eq(listed, [0, 9], "home and the next stop only")
	assert_eq(HubPlan.restored_main("verdance"), 1)
	HubPlan.wake("verdance", 9)
	assert_eq(HubPlan.restored_main("verdance"), 2)
	assert_eq(HubPlan.next_site("verdance"), 7)
	assert_true(HubPlan.listed("verdance", 9) and HubPlan.listed("verdance", 7))
	assert_false(HubPlan.listed("verdance", 5), "extras wait for the main path")
	for s: int in [7, 8, 2, 4]:
		HubPlan.wake("verdance", s)
	assert_eq(HubPlan.restored_main("verdance"), 6)
	assert_true(HubPlan.listed("verdance", 5), "extras open once six bases stand")
	assert_eq(int(GameState.flags.get("rocket_pieces", 0)), 5)


func test_wake_gives_the_hubs_gift_once() -> void:
	var parts0 := GameState.get_currency("parts").to_float()
	var rocket: Dictionary = YardBuilds.def("shuttle")["cost"]
	var cubes0: float = GameState.get_currency("cubes").to_float()
	var lines: Array[String] = HubPlan.wake("verdance", 9)
	assert_true(HubPlan.woken(9))
	assert_true(bool(GameState.flags.get("rocket_piece_repair", false)), "Garden Row provides the first rocket's coil")
	assert_true(bool(GameState.flags.get("hub_woken_9", false)))
	assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes0, 3000.0, 0.01, "[v13goals] its gift is cubes now")
	assert_gte(GameState.get_currency("cubes").to_float() - cubes0, float(rocket["cubes"]))
	assert_almost_eq(GameState.get_currency("parts").to_float() - parts0, float(rocket["parts"]), 0.01)
	assert_true(Research.has("wild_mint"), "Garden Row brings the mint (it grows by itself)")
	assert_gt(lines.size(), 2)
	assert_true(HubPlan.wake("verdance", 9).is_empty(), "a second wake gives nothing")
	assert_almost_eq(GameState.get_currency("parts").to_float() - parts0, float(rocket["parts"]), 0.01)
	assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes0, 3000.0, 0.01)


func test_boosts_apply_only_while_woken() -> void:
	# No hub on Verdance has boosts (the per-hub multiplier is Hub.trade_mult); the mechanism stays
	# for other planets, so it is tested on made-up data.
	HubPlan._data = {"testworld": {"hubs": [
		{"site": 0, "order": 1, "home": true, "name": "A"},
		{"site": 1, "order": 2, "name": "B", "boosts": [{"stat": "cube_value_mult", "mult": 1.5, "text": "t"}]},
		{"site": 2, "order": 3, "name": "C", "boosts": [{"stat": "*.speed", "mult": 1.3, "text": "t"}]}]}}
	HubPlan.active_planet = "testworld"
	assert_almost_eq(HubPlan.stat_mod("cube_value_mult", 2.0), 2.0, 0.0001)
	HubPlan.wake("testworld", 1)
	assert_almost_eq(HubPlan.stat_mod("cube_value_mult", 2.0), 3.0, 0.0001)
	assert_almost_eq(HubPlan.stat_mod("scoopie.speed", 1.0), 1.0, 0.0001)
	HubPlan.wake("testworld", 2)
	assert_almost_eq(HubPlan.stat_mod("scoopie.speed", 1.0), 1.3, 0.0001, "every robot's speed")
	assert_almost_eq(HubPlan.stat_mod("scoop_rate", 1.0), 1.0, 0.0001, "Lumi's own stats are not robot stats")
	assert_eq(HubPlan.breakdown("cube_value_mult").size(), 1)
	HubPlan.active_planet = ""
	assert_almost_eq(HubPlan.stat_mod("cube_value_mult", 2.0), 2.0, 0.0001)


func test_town_label_tells_a_harbour() -> void:
	assert_eq(HubPlan.town_name("verdance", 9), "Suburb")
	assert_eq(HubPlan.town_name("verdance", 9, "harbour"), "Harbour town", "the lake's override shows in the label")
	assert_true(VerdanceSite.is_harbour(func(_x: float, _z: float) -> bool: return true))
	assert_false(VerdanceSite.is_harbour(func(_x: float, _z: float) -> bool: return false))
	assert_false(VerdanceSite.is_harbour(Callable()))


func test_wake_cost_grows() -> void:
	var c0: float = float(HubPlan.wake_cost("verdance").get("cubes", 0.0))
	assert_gt(c0, 0.0)
	HubPlan.wake("verdance", 9)
	assert_gt(float(HubPlan.wake_cost("verdance").get("cubes", 0.0)), c0, "each base costs more than the last")


func test_state_reads_never_touch_a_save_without_a_plan() -> void:
	GameState.orbit = {}
	assert_false(HubPlan.woken(3))
	assert_false(HubPlan.seen(3))
	assert_almost_eq(HubPlan.stat_mod("cube_value_mult", 1.0), 1.0, 0.0001)
	assert_true(GameState.orbit.is_empty(), "reading state adds no key")


func test_return_to_the_wheel_quotes_the_next_local_bill_after_the_last_hex() -> void:
	var profile := CradleMode.profile
	var planet := PlanetCfg.current
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	CradleMode.profile.current = 1
	PlanetCfg.current = "ochre"
	HubPlan.active_planet = "ochre"
	_plain_jobs(1)
	GameState.flags = {"rocket_tier": 3}
	var yard := _garden_row()
	yard.planet = "ochre"
	yard.sm.regions[1] = yard.sm.regions[9]
	assert_eq(yard.status_text(1), tr("New"))
	HubPlan.state(1).merge({"seen": true, "base": 0})
	for c: int in 5:
		yard.sm.cells.set_junk(c, 0.0)
	assert_eq(yard.status_text(1), tr("Asleep: %d of %d hexes clean") % [5, 6])
	yard.sm.cells.set_junk(5, 0.0)
	var build := yard.status_text(1)
	assert_string_contains(build, FarYard.title("bench"))
	assert_string_contains(build, Currencies.cost_text({"cubes": 150}))
	assert_false(FarYard.is_built(1, "bench"))
	FarYard.mark_built(1, "bench")
	var wake := yard.status_text(1)
	assert_string_contains(wake, HubPlan.landmark_name("ochre", 1))
	assert_string_contains(wake, Currencies.cost_text({"cubes": 600, "parts": 30}))
	assert_false(HubPlan.woken(1))
	CradleMode.profile = profile
	PlanetCfg.current = planet


func test_picker_rows_say_why_to_go() -> void:
	var p := RocketPicker.new()
	add_child_autofree(p)
	p.entries_fn = func() -> Array: return [
		{"site": 0, "name": "Landing Yard", "km": 1.2, "town": "Old town", "offer": "Home.", "state": "Home: 12% clean", "robots": "3 robots working", "tag": "HOME"},
		{"site": 7, "name": "Gantry Works", "km": 2.5, "town": "Industrial town", "offer": "Hull plates for the rocket.", "state": "New", "robots": "", "tag": "NEXT STOP"},
		{"site": 8, "name": "Signal Heights", "km": 3.0, "locked": "Upgrade the rocket first"}]
	p.planet_line_fn = func() -> String: return "Bases restored: 2 of 6"
	p.open()
	var texts: Array = []
	for l: Node in p._root.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	for want: String in ["Landing Yard", "HOME", "NEXT STOP", "Hull plates for the rocket.", "Bases restored: 2 of 6"]:
		assert_true(texts.has(want), "the list shows '%s'" % want)
	assert_true(texts.has("Home: 12% clean  ·  3 robots working"), "state and robots on one line")
	assert_eq(p.offered_sites(), [0, 7, 8], "home first")
	var fly: Array = p._list.find_children("*", "Button", true, false)
	assert_false((fly[1] as Button).disabled)
	assert_true((fly[2] as Button).disabled, "a hub past the rocket's limit can't be flown to")
	assert_true(texts.has("Upgrade the rocket first"))
	p.close()
	await get_tree().process_frame  # Let the replaced prompt glyphs retire.


## [v6hubs] Each far main-path hub says why Lumi came (story_reasons hub_fly_<order>), home doesn't.
func test_every_far_main_hub_has_an_arrival_reason() -> void:
	HubPlan.reload()
	for e: Dictionary in HubPlan.entries("verdance"):
		var i: int = int(e["site"])
		if HubPlan.is_home("verdance", i):
			assert_eq(HubPlan.reason("verdance", i), "", "home has no reason line")
		elif HubPlan.is_main("verdance", i):
			var r: String = HubPlan.reason("verdance", i)
			assert_ne(r, "", "%s has a reason" % e["id"])
			assert_ne(r, str(e.get("desc", "")), "%s's reason comes from story_reasons" % e["id"])


func test_gantry_arrival_points_to_the_crane_after_the_climb() -> void:
	var arrival := HubPurpose.arrival_reason("verdance", 7)
	assert_ne(arrival, HubPlan.reason("verdance", 7))
	assert_eq(arrival, Objectives.goal_reason({"id": "hub_wake_3"}))
	assert_eq(HubPurpose.arrival_reason("verdance", 9), HubPlan.reason("verdance", 9))


## [v6hubs] The hop's timings are data (hub_defaults.hop) and keep it well under 10 s on screen.
func test_hop_timings_come_from_data() -> void:
	HubPlan.reload()
	var h: Dictionary = HubPlan.defaults("verdance").get("hop", {})
	assert_false(h.is_empty(), "verdance has hub_defaults.hop")
	assert_almost_eq(HubHop.leg_s(), float(h["leg_s"]), 0.001)
	assert_almost_eq(HubHop.duration(), float(h["spool_s"]) + float(h["leg_s"]) * 2.0 + float(h["land_s"]) + float(h["fade_s"]) * 2.0, 0.001)
	assert_lt(HubHop.duration(), 10.0)
	assert_almost_eq(HubHop.leg_alt(1.0, true), float(h["cruise_alt_m"]), 0.01)


## [calm] A wake's gains reach the message bar as one line, not one toast each.
func test_wake_gains_are_one_line() -> void:
	var lines: Array[String] = ["Rocket piece: Seed Stock", "+30 Seeds", " ", "Everything sells for x3.5 now."]
	var one: String = HubPlan.gain_line(lines)
	assert_eq(one, "Rocket piece: Seed Stock · +30 Seeds · Everything sells for x3.5 now")
	assert_eq(HubPlan.gain_line([] as Array[String]), "")
	var src: String = FileAccess.get_file_as_string("res://planet/sites/hub_purpose.gd")
	assert_false("for ln: String in lines" in src, "the wake sends its gains as one toast (HubPlan.gain_line)")
## [missions] A rocket piece with its own found line says that line on the wake, in place of the plain
## "Rocket piece: <name>" (one line either way: no extra toast); a piece without one keeps the plain line.
func test_a_rocket_piece_says_its_own_line() -> void:
	var lines: Array[String] = HubPlan.wake("verdance", 7)  # Gantry Works: the hull plates
	assert_true(bool(GameState.flags.get("rocket_piece_plates", false)))
	assert_has(lines, TranslationServer.translate(str(HubPlan.entry("verdance", 7)["piece"]["line"])))
	for l: String in lines:
		assert_false(l.begins_with("Rocket piece:"), "the plain line is replaced, not added to: %s" % l)
	for s: int in [9, 8, 2, 4]:  # every town's piece on Verdance says what it is
		var pc: Variant = HubPlan.entry("verdance", s).get("piece", null)
		assert_true(pc is Dictionary and str((pc as Dictionary).get("line", "")) != "", "site %d's piece has its found line" % s)


func test_gantry_repair_and_later_components_stay_fitted_on_the_real_ship() -> void:
	GameState.flags = {}
	var ship := ShipModel.new()
	add_child_autofree(ship)
	HubPlan.wake("verdance", 9)
	ship.refit(1)
	assert_eq(ship.condition, ShipModel.COND_SOUND)
	assert_true(ship.pieces.is_empty())
	GameState.flags["rocket_frame_bent"] = true
	ship.refit(1)
	assert_eq(ship.condition, ShipModel.COND_WRECK)
	assert_not_null(ship.find_child("WreckBits", true, false))
	ship.refit(1, true)
	assert_ne(ship.condition, ShipModel.COND_WRECK, "the coil can still get Lumi home for supplies")
	assert_true(ship.pieces.is_empty(), "a detour is not a free repair")
	HubPlan.wake("verdance", 7)
	assert_false(GameState.flags.has("rocket_frame_bent"))
	ship.refit(1)
	assert_eq(ship.condition, ShipModel.COND_PATCHED)
	assert_not_null(ship.piece_node("plates"))
	for site: int in [8, 2, 4]:
		HubPlan.wake("verdance", site)
		ship.refit(3)
		for part: String in HubPlan.entry("verdance", site)["piece"]["fit"]:
			assert_not_null(ship.piece_node(part), part)
	assert_false(Designs.is_unlocked("pixel"), "a town cannot skip Pixel's Locker goals")
	assert_eq(ship.pieces.size(), ShipModel.PIECES.size())
	var before := ship.plume
	ship.refit(3)
	assert_same(ship.plume, before, "polling the pad does not rebuild the rocket")
	GameState.flags["locker_owned"] = true
	assert_true(ShipStyle.wear("paints", "sunset"))
	ship.refit(3)
	assert_eq((ship._mats["paint"] as ShaderMaterial).get_shader_parameter("paint_color"), ShipStyle.paint_color())
	ship.refit(5)
	for part: String in ShipModel.PIECES:
		assert_not_null(ship.piece_node(part), "the orbital drive keeps " + part)


func test_campaign_sites_have_a_plan_including_optional_stops() -> void:
	for planet: String in PlanetCfg.ids():
		var count: int = int(GlobeSpec.of(planet)["hub_count"])
		assert_eq(HubPlan.entries(planet).size(), count, planet)
		for site: int in count:
			assert_false(HubPlan.entry(planet, site).is_empty(), "%s site %d" % [planet, site])
	assert_eq(HubPlan.main_total("anvil"), 19)
	for e: Dictionary in HubPlan.entries("anvil").slice(19):
		var site: int = e["site"]
		assert_false(HubPlan.is_main("anvil", site))
		assert_ne(SiteBuilders.hub_prefab("anvil", site), "")


func test_missing_optional_site_is_reported() -> void:
	var hubs: Array = PlanetCfg.all()["anvil"]["hubs"]
	var last: Variant = hubs.pop_back()
	var issues := PlanetCfg.problems("anvil")
	hubs.append(last)
	assert_true(issues.has("anvil: site %d has no planned hub in hubs[]" % int(last["site"])))


class TravelWorld extends Node3D:
	var field: HexField
	var orbit: SliceOrbit
	var objectives: Objectives
	var goals: Goals
	var hub: Hub
	var fleet: Fleet
	var wren: Wren
	var patch: Patch
	var depot: Node3D


class Walker extends Patch:
	func _ready() -> void:
		pass


func _yard_card(yard: LocalCrew, id: String) -> Objectives:
	var world: TravelWorld = autofree(TravelWorld.new())
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = world.orbit
	sites.sm = yard.sm
	for i: int in 10:
		sites.sm.sites.append({"transform": Transform3D(Basis(), Vector3(10 * i, 5, 0))})
	world.orbit.sites = sites
	sites.purpose = yard
	yard.sites = sites
	yard.site = 9
	var o: Objectives = autofree(Objectives.new())
	o.world = world
	o.revealed = true
	var cfg: Dictionary = Economy.read_json(Objectives.PATH)
	for d: Dictionary in cfg["objectives"]:
		if d["id"] == id:
			o.chain.append(d)
	return o


func test_gantry_wake_points_to_an_optional_purchase_at_the_local_workbench() -> void:
	GameState.flags = {"bench_tier": 2, "rocket_frame_bent": true}
	var yard := _garden_row()
	var w := _yard_card(yard, "").world as TravelWorld
	w.orbit.globe = autofree(OrbitPlanet.new())
	w.orbit.globe.spec = GlobeSpec.of("verdance")
	w.fleet = autofree(SphereFleet.new())
	w.fleet.world = w
	yard.site = 7
	yard.sm.nearest = yard.site
	FarYard.mark_built(yard.site, "bench")
	FarYard.mark_built(yard.site, "bot_bay")
	if not DevHooks.has("fabricator"):
		assert_false(HubBuilds.listed(w, "bot_fabricator"))
	var plans := func() -> Array:
		return BenchBots.rows(w.fleet, Callable()).filter(func(item: Dictionary) -> bool: return item.cat == "fabricator")
	assert_true(plans.call().is_empty())
	var gave := HubPlan.wake("verdance", yard.site)
	var preview: Array = plans.call()
	assert_eq(preview.size(), 1)
	if not preview.is_empty():
		assert_eq(preview[0].id, "fabricator_preview")
		assert_false(preview[0].has("act"))
	var news := HubPurpose.wake_line("Gantry Crane is awake. Gantry Works keeps cleaning when you fly on.", gave)
	var captions := Subtitles.chunks(news)
	assert_eq(captions.size(), 2, "keep the repair and the plans together in the existing reward caption")
	assert_string_contains(captions[-1], "Frame repaired")
	assert_string_contains(captions[-1], "Bot Fabricator")
	assert_string_contains(captions[-1], "under Base")
	assert_false(BotFabricator.built(w), "the wake leaves the purchase to the player")
	assert_false(Homeward.at_home_site(w))
	assert_true(UpgradesScreen.tab_visible("patch", w))
	var price := BotFabricator.cost("verdance")
	for currency: String in price:
		GameState.currencies[currency] = BigNum.from_float(price[currency])
	var rows := BenchLists.upgrades(w).filter(func(row: Dictionary) -> bool: return row.id == "bot_fabricator")
	assert_eq(rows.size(), 1)
	if rows.is_empty():
		return
	assert_eq(rows[0].cat, "base")
	assert_eq(rows[0].state, "ready")
	assert_string_contains(rows[0].desc, "Bot Bay → Fabricator")
	BotFabricator.state("verdance")["mix"] = {"scoopie": 3, "haulbug": 1}  # older visit, no purchase
	assert_true(rows[0].act.call())
	assert_false(HubBuilds.listed(w, "bot_fabricator"))
	var controls := BenchBots.rows(w.fleet, Callable()).filter(func(row: Dictionary) -> bool: return row.cat == "fabricator")
	assert_eq(controls.map(func(row: Dictionary) -> String: return row.id), ["fabricator", "fabricator_upgrade", "priority"])
	var fab := BotFabricator.of(w)
	assert_true(fab.paused())
	AutoplayBot._fabricator_mix(w)
	assert_false(fab.paused())
	assert_true(fab.protected_funds())
	assert_eq(fab.weight("scoopie"), 2)
	assert_eq(fab.weight("haulbug"), 1)


func test_restored_yard_does_not_offer_a_flight_before_the_base_upgrade() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "")
	var w := o.world as TravelWorld
	w.objectives = o
	yard.so = w.orbit
	yard.site = 8
	for i: int in [9, 7, 8]:
		HubPlan.state(i)["woken"] = true
	for d: Dictionary in Economy.read_json("res://data/goals.json")["goals"]:
		if d.id in ["base_4", "rocket_tier_3", "base_5"]:
			o.chain.append(d)
	assert_eq(o.chain.size(), 3)
	for i: int in o.chain.size():
		o.step = i
		assert_true(yard._card_says_it(), o.current().id)
	o.revealed = false
	assert_false(yard._card_says_it(), "the station can guide when there is no objective")
	o.revealed = true
	yard.site = 2
	assert_false(yard._card_says_it(), "a new yard still has local work")


func test_woken_main_yards_leave_the_next_milestone_to_the_objective_card() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "")
	var w := o.world as TravelWorld
	w.objectives = o
	yard.so = w.orbit
	yard.site = 4
	for i: int in [9, 7, 8, 2, 4]:
		HubPlan.state(i)["woken"] = true
	for d: Dictionary in Economy.read_json("res://data/goals.json")["goals"]:
		if d.id in ["pct_17", "tier_1", "pct_21", "pct_25", "home_drive_5", "home_land_1"]:
			o.chain.append(d)
	assert_eq(o.chain.size(), 6)
	for i: int in o.chain.size():
		o.step = i
		assert_true(yard._card_says_it(), o.current().id)
	o.step = 0
	o.situation = "An event is running"
	assert_true(yard._card_says_it())
	o.situation = ""
	assert_true(yard._card_says_it(), "clearing a hint cannot flash the departure requirement")
	yard.site = 5
	assert_false(yard._card_says_it(), "an optional stop keeps its own instructions")
	yard.site = 4
	o.revealed = false
	assert_false(yard._card_says_it(), "station fallback when there is no objective")
	o.revealed = true
	HubPlan.state(4)["woken"] = false
	assert_false(yard._card_says_it(), "an unfinished base keeps its own instructions")


## A planet's 10% survey with bases still to come after it: flights may be taken ahead during it.
## The tests below use this chain of their own, so a planet may lay out its story as it likes.
const SURVEY_ROUTE: Array = [{"hub": 2}, {"hub": 3},
	{"id": "ochre_power", "text": "Clean 10% of Ochre", "type": "planet_pct", "target": 0.1, "radio": true,
		"desc": "Fly to new bases. Each one you wake cleans while you’re away."},
	{"hubs": "rest"}]


func test_ochre_places_an_early_crew_without_losing_the_survey_or_its_earned_jobs() -> void:
	var planet := PlanetCfg.current
	PlanetCfg.current = "ochre"
	HubPlan.active_planet = "ochre"
	GameState.flags = {"rocket_tier": 3}
	GameState.stats = {"hubs_seen": 2, "hubs_woken": 2}
	GameState.orbit["rocket_owned"] = true
	var yard := _garden_row()
	yard.planet = "ochre"
	_plain_jobs(3)
	yard.sm.planet_id = "ochre"
	yard.sm.cells = SphereCells.new(100)
	yard.sm.built.resize(10)
	yard.sm.built[2] = 1
	yard.sm.regions[3] = PackedInt32Array(range(6))
	yard.sm.regions[2] = PackedInt32Array(range(6, 100))
	for h: int in 100:
		yard.sm._region_of[h] = 3 if h < 6 else 2
	var o := _yard_card(yard, "")
	var w := o.world as TravelWorld
	w.objectives = o
	yard.so = w.orbit
	yard.site = 2
	for i: int in [1, 2]:
		HubPlan.state(i).merge({"seen": true, "woken": true}, true)
	o.chain = PlanetSteps.expand_own(SURVEY_ROUTE, "ochre")
	while o.chain[o.step].id != "ochre_power":
		o.step += 1
	var survey := o.step
	o._refresh_route()
	assert_eq(o.current().id, "ochre_power")
	assert_true(yard._card_says_it(), "the survey replaces the duplicate next-flight panel")
	assert_string_contains(Objectives.step_why(o.current()), "Fly")
	assert_eq(o.step_target(o.current()).to, "hex")
	assert_true(HubPlan.listed("ochre", 3))
	GameState.orbit["rocket_site"] = 2
	var guide := GlimDirector.GuideVoice.new()
	var cue := guide.task_cue(o.current(), {}, o)
	assert_string_contains(cue.text, "Bench Cut")
	assert_eq(o.flight_destination(o.current()), "Bench Cut")
	assert_string_contains(Objectives.step_why(o.current()), "Bench Cut")
	assert_eq(o.step_target(o.current()).to, "hex", "the flight remains optional")
	assert_string_contains(cue.text, Currencies.cost_text({"parts": 200}))
	GameState.flags.rocket_tier = 1
	assert_eq(guide.task_cue(o.current(), {}, o), {}, "no suggestion to fly to a locked yard")
	assert_eq(o.flight_destination(o.current()), "")
	assert_false(Objectives.step_why(o.current()).contains("Bench Cut"))
	GameState.flags.rocket_tier = 3
	yard.site = 3
	HubPlan.state(3).merge({"seen": true, "base": 0})
	o._refresh_route()
	assert_eq(o.current().text, "Wake Bench Cut")
	assert_eq(o.current().desc, "Clean 6 hexes near Bench Cut.")
	var view := GoalsPanel.new()
	view.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(view)
	var hud := view.objective
	hud.bind(o)
	hud._process(0.1)
	assert_eq(hud._title.text, "Clean near Bench Cut")
	assert_eq(hud._plabel, "0 / 6")
	var radio := Subtitles.new()
	radio.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(radio)
	radio._phase = 2
	radio._cur = {"text": "Lumi?", "speaker": "wren"}
	radio.pill().visible = true
	hud._process(0.1)
	assert_true(Hotbar.radio_active())
	assert_eq(hud._title.text, "Clean near Bench Cut")
	assert_eq(hud._plabel, "0 / 6")
	assert_false(hud._why.visible)
	radio.pill().visible = false
	hud._process(0.1)
	assert_eq(hud._title.text, "Clean near Bench Cut")
	assert_eq(hud._plabel, "0 / 6")
	assert_true(hud._why.visible)
	assert_eq(hud._why.text, "Wake Bench Cut")
	view.expanded = true
	hud._process(0.1)
	assert_eq(hud._title.text, "Wake Bench Cut")
	assert_eq(hud._why.text, "Clean 6 hexes near Bench Cut.")
	view.expanded = false
	assert_eq(o.chapter_label(), "Clean 10% of base areas")
	assert_eq(o.progress()[1], "0 / 6")
	assert_true(yard._card_says_it(), "one card for one job")
	assert_eq(o.step_target(o.current()).to, "hex")
	var pad := yard.sm.pad_xf(3).origin
	assert_false(o._can_nudge_scoop(pad), "a bare landing pad needs no warning about missing trash")
	var outside := pad + Vector3(0, 0, 50)
	w.orbit.sites.picker = autofree(RocketPicker.new())
	w.orbit.sites.picker.is_open = true
	assert_false(o._can_nudge_scoop(outside), "the rocket picker keeps the named destination")
	w.orbit.sites.picker.is_open = false
	w.orbit.sites.hop = autofree(HubHop.new())
	w.orbit.sites.hop.flying = true
	assert_false(o._can_nudge_scoop(outside), "flying over empty land is not time spent searching for trash")
	w.orbit.sites.hop.flying = false
	assert_true(o._can_nudge_scoop(outside), "the hint remains available outside town")
	assert_eq(o.value_of(o.current()), 0.0, "earlier wakes cannot advance this job")
	for h: int in 6:
		yard.sm.cells.set_junk(h, 0.0)
	var cost := FarYard.cost("ochre", "bench")
	for k: String in cost:
		GameState.currencies[k] = BigNum.from_float(float(cost[k]))
	yard.spots_ready = false
	assert_eq(o.step_target(o.current()).to, "", "Continue waits for the workbench instead of marking another hex")
	assert_false(o._can_nudge_scoop(pad + Vector3(0, 0, 50)), "a slow-loading yard does not send Lumi after trash")
	assert_true(guide.next_cue(o).is_empty(), "Juno waits for the physical spot before speaking")
	yard.spots_ready = true
	assert_eq(o.step_price(), cost)
	assert_eq(o.step_target(o.current()).get("pos"), yard.build_target())
	assert_string_contains(guide.next_cue(o).text, "Workbench")
	yard.site = 0
	o._refresh_route()
	assert_eq(o.current().id, "ochre_power", "flying away restores the survey immediately")
	yard.site = 3
	o._refresh_route()
	assert_eq(o.step_price(), cost, "landing again resumes after those six clears")
	FarYard.mark_built(3, "bench")
	assert_eq(o.step_price(), HubPlan.wake_cost("ochre"))
	var before := GameState.get_currency("parts").to_float()
	HubPlan.wake("ochre", 3)
	yard.sm.built[3] = 1
	o._refresh_route()
	assert_eq(o.current().id, "ochre_power")
	assert_eq(o.step, survey)
	GameState.orbit["rocket_site"] = 3
	var following := guide.task_cue(o.current(), {}, o)
	assert_ne(following.id, cue.id)
	assert_string_contains(following.text, "Mirror Field")
	assert_string_contains(Objectives.step_why(o.current()), "Mirror Field")
	assert_string_contains(following.text, Currencies.cost_text({"cubes": 4000}))
	assert_almost_eq(o.value_of(o.current()), 0.06, 0.0001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), before + 200.0, 0.001)
	yard.site = 4
	HubPlan.state(4).merge({"seen": true, "base": 0})
	yard.sm.regions[4] = PackedInt32Array(range(20, 26))
	o._refresh_route()
	assert_eq(o.current().text, "Wake Mirror Field")
	for h: int in range(6, 10):
		yard.sm.cells.set_junk(h, 0.0)
	o._refresh_route()
	assert_eq(o.current().id, "ochre_power", "when progress crosses ten percent the actual story can advance")
	assert_gte(o.value_of(o.current()), o.target_of(o.current()))
	GameState.stats["hubs_seen"] = 4
	o.complete()
	assert_eq(o.current().id, "hub_wake_5", "skip the paid tiers, flights and Bench Cut without a string of completed cards")
	assert_eq(GameState.flags["objective_step"], o.step)
	assert_almost_eq(GameState.get_currency("parts").to_float(), before + 200.0, 0.001, "no extra landmark gift")
	PlanetCfg.current = planet


func test_ochre_optional_visit_keeps_the_departure_survey_until_the_earned_threshold() -> void:
	var planet := PlanetCfg.current
	PlanetCfg.current = "ochre"
	HubPlan.active_planet = "ochre"
	GameState.flags = {"rocket_tier": 3}
	GameState.stats = {"hubs_seen": 6, "hubs_woken": 5}
	GameState.orbit["rocket_owned"] = true
	var yard := _garden_row()
	yard.planet = "ochre"
	_plain_jobs(6)
	yard.sm.planet_id = "ochre"
	yard.sm.cells = SphereCells.new(100)
	yard.sm.built.resize(8)
	yard.sm.regions[5] = PackedInt32Array(range(88))
	yard.sm.regions[6] = PackedInt32Array(range(88, 94))
	yard.sm.regions[7] = PackedInt32Array(range(94, 100))
	for h: int in 100:
		yard.sm._region_of[h] = 5 if h < 88 else (6 if h < 94 else 7)
		if h < 18:
			yard.sm.cells.set_junk(h, 0.0)
	for i: int in range(1, 6):
		HubPlan.state(i).merge({"seen": true, "woken": true})
		yard.sm.built[i] = 1
	var o := _yard_card(yard, "")
	o.world.objectives = o
	yard.so = o.world.orbit
	o.chain = PlanetSteps.objectives([], "ochre")
	o.step = o.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("ochre_exit")
	GameState.flags["objective_step"] = o.step
	var survey := o.step
	yard.site = 6
	HubPlan.state(6).merge({"seen": true, "base": 0})
	o._refresh_route()
	assert_eq(o.current().text, "Wake Slag Dunes")
	assert_eq(o.progress()[1], "0 / 6")
	assert_true(yard._card_says_it())
	var panel := GoalsPanel.new()
	add_child_autofree(panel)
	var card := panel.objective
	card.bind(o)
	assert_eq(card.chapter_text(), "")
	panel.expanded = true
	card._process(0.1)
	assert_eq(card.chapter_text(), "Clean 25% of base areas")
	for h: int in range(88, 94):
		yard.sm.cells.set_junk(h, 0.0)
	assert_eq(o.step_price(), FarYard.cost("ochre", "bench"))
	yard.site = 5
	o._refresh_route()
	assert_eq(o.current().id, "ochre_exit")
	assert_eq(card.chapter_text(), "Chapter 10 · The last order", "Ochre has chapters now: the last one titles the survey")
	assert_true(o.step_price().is_empty())
	yard.site = 6
	o._refresh_route()
	assert_eq(o.step_price(), FarYard.cost("ochre", "bench"))
	FarYard.mark_built(6, "bench")
	assert_eq(o.step_price(), HubPlan.wake_cost("ochre"))
	HubPlan.wake("ochre", 6)
	yard.sm.built[6] = 1
	o._refresh_route()
	assert_eq(o.current().id, "ochre_exit")
	assert_true(yard._card_says_it(), "no duplicate local card after the wake")
	yard.site = 7
	HubPlan.state(7).merge({"seen": true, "base": 0})
	o._refresh_route()
	assert_eq(o.current().text, "Wake Sun-Glass Flats")
	yard.sm.cells.set_junk(18, 0.0)
	o._refresh_route()
	assert_eq(o.current().id, "ochre_exit")
	assert_gte(o.value_of(o.current()), o.target_of(o.current()))
	assert_eq(GameState.flags.objective_step, survey)
	assert_false(HubPlan.woken(7), "the last optional bill was never paid")
	PlanetCfg.current = planet


func test_voluntary_return_yard_uses_the_local_work_list_until_lumi_leaves() -> void:
	var profile := CradleMode.profile
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	Homeward.state().drive = 5
	GameState.flags = {"goals_done": ["home_land_1", "verdance_return_68"], "rocket_tier": 3}
	GameState.stats = {"hubs_woken": 5}
	var yard := _garden_row()
	var o := _yard_card(yard, "")
	var w := o.world as TravelWorld
	w.objectives = o
	w.goals = autofree(Goals.new())
	w.goals.world = w
	w.goals.chain = [{"id": "shards_1", "key": "shards_found", "text": "Find a memory shard"}]
	yard.so = w.orbit
	for i: int in [9, 7, 8, 2, 4]:
		HubPlan.state(i)["woken"] = true
	yard.site = 5
	yard.sm.regions[5] = yard.sm.regions[9]
	HubPlan.state(5).merge({"seen": true, "base": 0})
	o._refresh_route()
	assert_eq(o.current().text, "Wake Bus Depot")
	assert_eq(o.step_target(o.current()).to, "hex")
	assert_eq(o.progress()[1], "0 / 1")
	assert_true(yard._card_says_it(), "one card and one marker in the optional town")
	assert_false(yard._landmark_due(yard._card_says_it(), yard.can_wake(5)), "no Last Bus pin between scoops")
	assert_eq(o.value_of(o.current()), 0.0, "five wakes on the main route never complete this one")
	yard.sm.cells.set_junk(0, 0.0)
	var cost := FarYard.cost("verdance", "bench")
	assert_eq(o.step_price(), cost)
	for k: String in cost:
		GameState.currencies[k] = BigNum.from_float(float(cost[k]))
	assert_eq(o.step_target(o.current()).get("pos"), yard.build_target())
	yard.site = 0
	o._refresh_route()
	assert_eq(o.current().id, "shards_1", "leaving costs no progress and restores the interrupted job")
	assert_eq(SystemMap.launch_blocker(null, 1), "", "Ochre is still open")
	yard.site = 5
	o._refresh_route()
	assert_eq(o.step_price(), cost, "the unbuilt bench still comes next")
	FarYard.mark_built(5, "bench")
	FarYard.mark_built(5, "bot_bay")
	yard.robots = 1
	assert_eq(o.progress()[1], "1 / 4")
	for h: int in [1, 2, 3]:
		yard.sm.cells.set_junk(h, 0.0)
	assert_eq(o.step_price(), HubPlan.wake_cost("verdance"))
	assert_false(yard._landmark_due(yard._card_says_it(), yard.can_wake(5)), "save for the bus first")
	for currency: String in o.step_price():
		GameState.currencies[currency] = BigNum.from_float(o.step_price()[currency])
	assert_true(yard._landmark_due(yard._card_says_it(), yard.can_wake(5)), "the funded repair has a marker")
	HubPlan.state(5)["woken"] = true
	o._refresh_route()
	assert_eq(o.current().id, "shards_1")
	assert_eq(GameState.flags.goals_done, ["home_land_1", "verdance_return_68"], "no second gift or goal")
	CradleMode.profile = profile
	PlanetCfg.current = planet


func test_backtracking_returns_to_the_right_yard_before_charging_its_wake() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "hub_wake_2")
	yard.site = 0
	assert_string_contains(o.current()["desc"], "Garden Row")
	assert_eq(o.step_target(o.current()).get("pos"), yard.sm.pad_xf(9).origin)
	assert_true(o.step_price().is_empty())
	yard.site = 9
	assert_string_contains(o.current()["desc"], "1 hex")
	assert_true(o.step_price().is_empty(), "no wake bill during cleanup")
	for i: int in 4:
		yard.sm.cells.set_junk(i, 0.0)
	FarYard.mark_built(9, "bench")
	FarYard.mark_built(9, "bot_bay")
	yard.robots = 1
	assert_eq(o.step_price(), HubPlan.wake_cost("verdance"), "the Windpump has a price before the first rocket exists")


func test_carrying_a_bale_back_to_garden_row_keeps_the_road_until_arrival() -> void:
	var saved := [GameState.world, JunkCube.planet_radius, Pace.heavy_at, Pace.heavy_need, PlanetCfg.current]
	GameState.world = {}
	GameState.stats = {}
	GameState.upgrades = {"baler": 1, "lift_strength": 1}
	PlanetCfg.current = "verdance"
	JunkCube.planet_radius = 0.0
	Pace.heavy_at = 0
	var yard := _garden_row()
	var o := _yard_card(yard, "hub_wake_2")
	var w := o.world as TravelWorld
	w.depot = add_child_autofree(Node3D.new())
	w.patch = Walker.new()
	w.patch.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w.patch)
	w.patch.position = Vector3.RIGHT * 150.0
	w.patch.carried.append(autofree(JunkCube.new()))
	yard.sm.sites[9].transform = Transform3D(Basis(), Vector3.RIGHT * 1800.0)
	var pad := yard.sm.pad_xf(9).origin
	GameState.flags["walk_from_m"] = 1200.0
	assert_true(o.is_lost())
	for site: int in [0, -1]:
		yard.site = site
		assert_false(o.walking(o.current()), "the original story walk stays complete")
		w.patch.position = pad - Vector3.RIGHT * (1600.0 if site == 0 else 620.0)
		assert_eq(o.progress(), [-1.0, "1.6 km" if site == 0 else "620 m"])
		assert_eq(GameState.flags.walk_from_m, 1200.0, "preserve the original walk distance")
		o.situation = o.situation_hint()
		assert_string_contains(o.situation, "Garden Row")
		assert_eq(o.waypoint_target(), pad)
		assert_eq(o.walk_point(o.current()), pad)
	Pace.heavy_at = Time.get_ticks_msec()
	Pace.heavy_need = Pace.SIZE_LARGE
	o.situation = o.situation_hint()
	assert_eq(o.waypoint_target(), pad, "roadside scrap cannot redirect the trip")
	Pace.heavy_at = 0
	yard.site = 9
	assert_null(o.walk_point(o.current()), "arrival restores the local job")
	assert_eq(o.progress()[1], "0 / 1", "show the first local block on arrival")
	yard.site = 0
	GameState.orbit["rocket_owned"] = true
	assert_null(o.walk_point(o.current()), "a rocket trip has no road arrows")
	assert_eq(o.progress()[1], "", "a rocket trip has no walking distance")
	assert_eq(o.step_target(o.current()).pos, yard.sm.pad_xf(0).origin)
	GameState.orbit.erase("rocket_owned")
	HubPlan.state(9).woken = true
	assert_null(o.walk_point(o.current()), "a completed wake cannot start a walk")
	var steps: Array = Economy.read_json(Objectives.PATH)["objectives"]
	o.chain = steps.filter(func(d: Dictionary) -> bool: return d.id == "shuttle")
	var bill: Dictionary = YardBuilds.def("shuttle").cost
	GameState.currencies.cubes = BigNum.from_float(bill.cubes)
	GameState.currencies.parts = BigNum.from_float(bill.parts - 1)
	o.situation = o.situation_hint()
	assert_eq(o.waypoint_target(), w.depot.global_position, "keep local delivery while the rocket is short")
	assert_null(o.walk_point(o.current()))
	GameState.currencies.parts = BigNum.from_float(bill.parts)
	o.situation = o.situation_hint()
	assert_string_contains(o.situation, "Garden Row")
	assert_eq(o.waypoint_target(), pad)
	assert_eq(o.walk_point(o.current()), pad)
	GameState.world = saved[0]
	JunkCube.planet_radius = saved[1]
	Pace.heavy_at = saved[2]
	Pace.heavy_need = saved[3]
	PlanetCfg.current = saved[4]


func test_local_clear_keeps_the_action_during_radio_and_only_counts_work_in_this_region() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "hub_wake_2")
	o._set_survey(o.current())
	assert_eq(o.survey_yard, 9, "first cleanup highlights Garden Row")
	assert_true(o._bank_allows(0))
	assert_false(o._bank_allows(8), "never guide to work which cannot advance this yard")
	assert_eq(o.survey_work, Vector2i(0, 1))
	var field := HexField.new()
	o.world.field = field
	field.clean_threshold = 0.9
	field.hex_axial.resize(9)
	field.hex_clean.resize(9)
	field.hex_hub.resize(9)
	field.hex_total.resize(9)
	field.hex_total.fill(1.0)
	field.hex_left.resize(9)
	field.hex_left.fill(0.55)
	o.target_hex = 8
	assert_eq(o.progress(false, o.current()), [0.0, "0 / 1"], "an adjacent region has a separate survey")
	o.target_hex = 0
	var view := GoalsPanel.new()
	view.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(view)
	var hud := view.objective
	hud.bind(o)
	var radio := Subtitles.new()
	radio.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(radio)
	radio._phase = 2
	radio._cur = {"text": "Lumi?", "speaker": "wren"}
	radio.pill().visible = true
	hud._process(0.1)
	assert_true(Hotbar.radio_active())
	assert_eq(hud._title.text, "Clean 1 hex first.")
	assert_eq(hud._pic.kind, "hex")
	assert_false(hud._why.visible)
	assert_almost_eq(hud._progress, 0.5, 0.001)
	assert_eq(hud._plabel, "0 / 1")
	radio.pill().visible = false
	hud._process(0.1)
	assert_eq(hud._title.text, "Clean 1 hex first.")
	assert_eq(hud._why.text, "Recover the lift coil")
	assert_true(hud._why.visible)
	assert_eq(yard.cleaned_here(9), 0)
	assert_eq(o.finishing_yard_hex(), -1)
	field.hex_left[0] = 0.25
	hud._process(0.1)
	assert_eq(o.finishing_yard_hex(), 0)
	assert_string_contains(hud._why.text, "Finish the marked hex near Garden Row.")
	assert_eq(hud._plabel, "0 / 1", "almost done does not pay or count")
	field.hex_left[8] = 0.1
	o.target_hex = 8
	assert_eq(o.finishing_yard_hex(), -1, "ignore a neighbouring region")
	o.target_hex = 0
	field.hex_clean[0] = 1
	yard.sm.cells.set_junk(0, 0.0)
	assert_false(o.current().has("_yard_clean"))
	o._set_survey(o.current())
	assert_eq(o.survey_yard, -1, "remove the local outline when the bench becomes the job")
	assert_true(o._bank_allows(8), "leave the area freely after the cleanup step")
	FarYard.mark_built(9, "bench")
	FarYard.mark_built(9, "bot_bay")
	yard.robots = 1
	o._set_survey(o.current())
	assert_eq(o.survey_work, Vector2i(1, 4))
	o.target_hex = 1
	var pr := o.progress(false, o.current())
	assert_eq(pr[1], "1 / 4")
	assert_almost_eq(float(pr[0]), 1.5 / 4.0, 0.001)
	hud._process(0.3)
	assert_eq(hud._bank_slots, 4)
	assert_eq(hud._bank_done, 1)
	assert_almost_eq(hud._bank_work, 0.5, 0.001)
	assert_true(hud._bar.visible and not hud._pips.visible)


func test_first_rocket_shows_the_paid_pad_bill_until_launch_then_names_gantry() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "shuttle")
	HubPlan.state(9).woken = true
	var view := GoalsPanel.new()
	view.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(view)
	var hud := view.objective
	var bill: Dictionary = YardBuilds.def("shuttle").cost
	GameState.currencies = {"cubes": BigNum.from_float(bill.cubes), "parts": BigNum.from_float(bill.parts - 1)}
	hud.bind(o)
	hud._process(10.0)
	assert_true(hud._chips.visible)
	assert_false(hud._reward_row.visible)
	GameState.currencies.parts = BigNum.from_float(bill.parts)
	hud._process(15.0)
	assert_true(hud._reward_row.visible)
	assert_false(hud._chips.visible)
	assert_eq(hud._plabel, "Garden Row")
	if hud._reward_row.get_child_count() == 5:
		assert_eq(hud._reward_row.get_child(0).text, "Launch pad")
		assert_eq(hud._reward_row.get_child(2).text, Currencies.exact_text(bill.cubes))
		assert_eq(hud._reward_row.get_child(4).text, Currencies.exact_text(bill.parts))
	else:
		fail_test("missing rocket bill")
	view.expanded = true
	hud._process(0.1)
	assert_string_contains(hud._why.text, "lift coil")
	assert_false(hud._reward_row.visible)
	GameState.orbit.merge({"rocket_owned": true, "rocket_site": 9}, true)
	GameState.stats["hubs_seen"] = 1
	var assembling := o.current().duplicate()
	assembling["_assembly"] = 0.5
	assert_eq(o.progress(false, assembling), [0.5, "50%"])
	assert_eq(o.step_target(assembling).to, "", "no salvage target while the hull builds")
	assert_true(o._price_for(assembling).is_empty(), "the player has already paid")
	var flight := _yard_card(yard, "hub_fly_3")
	assert_eq(flight.progress(false, flight.current()), [-1.0, "Gantry Works"])


func test_later_flights_name_the_town_instead_of_counting_visits(order: int = use_parameters([4, 5, 6])) -> void:
	var card := _yard_card(_garden_row(), "")
	var target := card.plan_site(order)
	var trip := {"id": "hub_fly_%d" % order, "type": "stat", "key": "hubs_seen", "target": order - 1}
	var town := HubPlan.hub_name("verdance", target)
	GameState.orbit.merge({"rocket_owned": true, "rocket_site": card.plan_site(order - 1)}, true)
	GameState.flags.rocket_tier = 3
	for n: int in range(2, order):
		HubPlan.state(card.plan_site(n)).woken = true
	assert_ne(town, "")
	assert_eq(card.progress(false, trip), [-1.0, town])
	assert_eq(card.progress(true, trip), [-1.0, town])
	assert_eq(card.flight_destination(trip.merged({"_supply_upgrade": true})), "")
	GameState.flags.rocket_tier = 1
	assert_eq(card.flight_destination(trip), "", "the flight is locked")
	GameState.flags.rocket_tier = 3
	HubPlan.state(target).seen = true
	assert_eq(card.flight_destination(trip), "", "arrival retires the departure cue")
	assert_eq(card.progress(false, trip), [1.0, ""], "arrival never flashes a count of towns")
	assert_eq(card.progress(true, trip), [1.0, ""])


func test_garden_row_follows_local_salvage_until_the_machine_or_crew_bill_is_covered() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "hub_wake_2")
	var fleet: SphereFleet = autofree(SphereFleet.new())
	fleet.crew = autofree(SphereCrew.new())
	for model: String in ["scoopie", "scoopie", "haulbug"]:
		fleet.crew.units.append({"type": model, "hub": 0})
	o.world.fleet = fleet
	Research.grant("salvage_logic")
	yard.sm.cells.set_junk(0, 0.0)
	var view := GoalsPanel.new()
	view.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(view)
	var hud := view.objective
	hud.bind(o)
	for job: String in ["bench", "bot_bay", "robot"]:
		var price := FarYard.cost("verdance", job) if job != "robot" else {
			"cubes": fleet.build_cost("scoopie").to_float(), "parts": fleet.build_parts("scoopie").to_float()}
		if job == "robot":
			assert_gt(float(price["cubes"]), float(Economy.robots.scoopie.cost), "the two home Scoopies affect price but cannot fill the local role")
		assert_eq(o.step_price(), price, "local %s cost" % job)
		for missing: String in ["parts", "cubes", ""]:
			if missing != "" and not price.has(missing):
				continue
			for currency: String in ["parts", "cubes"]:
				GameState.currencies[currency] = BigNum.from_float(float(price.get(currency, 0)) - (1.0 if missing == currency else 0.0))
			var card := o.current()
			var target := o.step_target(card)
			assert_eq(o.step_price(), price)
			hud._process(12.0)
			if missing != "":
				assert_false(hud._reward_row.visible)
				assert_true(hud._chips.visible)
				assert_string_contains(card["desc"], "Save up")
				assert_eq(target["to"], "hex", "%s short of %s sends Lumi to salvage" % [job, missing])
				assert_null(target.get("pos"))
			else:
				assert_false(hud._chips.visible)
				assert_true(hud._reward_row.visible, job)
				assert_eq(hud._reward_row.get_child(1).currency, "cubes")
				assert_eq(hud._reward_row.get_child(2).text, Currencies.exact_text(price.cubes))
				if price.has("parts"):
					assert_eq(hud._reward_row.get_child(3).currency, "parts")
					assert_eq(hud._reward_row.get_child(4).text, Currencies.exact_text(price.parts))
				view.expanded = true
				hud._process(0.1)
				assert_eq(hud._why.text, card.desc)
				assert_true(hud._why.visible)
				view.expanded = false
				assert_eq(card["desc"], yard.step_text(9, yard.current_step(9)))
				assert_eq(target["pos"], yard.build_target(), "the paid-up step returns to %s" % job)
		if job != "robot":
			FarYard.mark_built(9, job)
	yard.robots = 1
	assert_true(o.step_price().is_empty(), "the next three local hexes have no price")
	assert_eq(o.step_target(o.current())["to"], "hex")


func test_garden_row_quotes_a_funded_driver_when_extra_cleaners_raise_the_parts_bill() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "hub_wake_2")
	yard.sm.cells.set_junk(0, 0.0)
	FarYard.mark_built(9, "bench")
	FarYard.mark_built(9, "bot_bay")
	Research.unlock_story("haul_rig")
	GameState.flags.erase("fabricator")
	var fleet: SphereFleet = autofree(SphereFleet.new())
	o.world.fleet = fleet
	var crew: SphereCrew = autofree(SphereCrew.new())
	fleet.crew = crew
	crew.grid = SphereGrid.new()
	crew.grid.generate(3)
	crew.surface = SphereSurface.new()
	crew.max_near = 0
	crew.hub_cell = 0
	crew.hubs = PackedInt32Array([0, 9])
	crew.focus = Node3D.new()
	add_child_autofree(crew.focus)
	crew.focus.global_position = crew.surface.ground(crew.grid.centers[9])
	for model: String in ["scoopie", "scoopie", "scoopie", "scoopie", "haulbug"]:
		crew.spawn(model, 0, 0, 0)
	var cleaner := {"cubes": 499.0, "parts": 63.0}
	var driver := {"cubes": 540.0, "parts": 48.0}
	GameState.currencies = {"cubes": BigNum.from_float(540), "parts": BigNum.from_float(63)}
	assert_eq(o.step_price(), cleaner, "when both are affordable, start with cleanup")
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_scoopie"])
	GameState.currencies.parts = BigNum.from_float(47)
	assert_eq(o.step_price(), cleaner, "when neither is affordable, keep the usual target")
	assert_eq(o.step_target(o.current()).to, "hex")
	GameState.currencies.parts = BigNum.from_float(48)
	assert_eq(o.step_price(), driver)
	assert_string_contains(o.current()._yard_offer, tr("Haul Bug"))
	assert_eq(o.step_target(o.current()).get("pos"), yard.build_target())
	assert_eq(BenchBots.opening_row(fleet, o.bench_row()), ["bots", "build_haulbug"])
	assert_not_null(fleet.build("haulbug", crew.focus.global_position))
	assert_true(GameState.get_currency("cubes").is_zero())
	assert_true(GameState.get_currency("parts").is_zero())
	yard.robots = crew.hub_summary(9).robots
	assert_eq(yard.robots, 1)
	assert_eq(fleet.crew_size("clean"), 0)
	assert_eq(yard.current_step(9)["do"], "clean")
	for c: int in [1, 2, 3]:
		yard.sm.cells.set_junk(c, 0.0)
	assert_true(yard.can_wake(9), "Lumi can finish the other three blocks without hiring a local cleaner")
	await get_tree().process_frame


func test_first_hire_at_a_side_yard_only_offers_a_skimmer_with_local_work() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "")
	yard.site = 1  # Crane Court
	o._visiting_yard = yard.site
	yard.sm.regions[1] = yard.sm.regions[9]
	HubPlan.state(1).merge({"seen": true, "base": 0})
	yard.sm.cells.set_junk(0, 0.0)
	FarYard.mark_built(1, "bench")
	FarYard.mark_built(1, "bot_bay")
	for id: String in ["salvage_logic", "haul_rig", "skimmer_rig"]:
		Research.grant(id)
	var fleet: SphereFleet = autofree(SphereFleet.new())
	o.world.fleet = fleet
	fleet.world = o.world
	o.world.orbit.globe = autofree(OrbitPlanet.new())
	o.world.orbit.globe.spec = {"id": "verdance"}
	var crew: SphereCrew = autofree(SphereCrew.new())
	fleet.crew = crew
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	var prior := SphereCrew.active
	crew.visuals = false
	crew.max_near = 0
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, SphereSurface.new(grid.radius_m))
	SphereCrew.active = prior
	crew.hub_cell = 0
	crew.hubs = PackedInt32Array([0, 1])
	crew.focus = Node3D.new()
	add_child_autofree(crew.focus)
	crew.focus.global_position = crew.surface.ground(grid.centers[1])
	GameState.flags.fabricator = {"verdance": {"built": true, "made": {"scoopie": 1}}}
	for i: int in 7:
		crew.spawn("scoopie", 0, 0)
		crew.spawn("haulbug", 0, 0)
	crew.spawn("scoopie", 0, 0)  # Already paid by the Fabricator.
	GameState.currencies = {"cubes": BigNum.from_float(1400), "parts": BigNum.from_float(60)}
	var remote_lake := grid.neighbors(0)[0]
	crew.cells.set_state(remote_lake, 5)
	crew.cells.set_junk(remote_lake, 1.0)
	assert_gt(grid.distance_m(1, remote_lake), crew.region_m())
	assert_true(crew.water_dirty(remote_lake))
	var cleaner := {"cubes": 1226.0, "parts": 108.0}
	assert_eq(o.step_price(), cleaner, "a lake at home cannot employ a local Skimmer")
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_scoopie"])
	var lake := grid.neighbors(1)[0]
	crew.cells.set_state(lake, 5)
	crew.cells.set_junk(lake, 1.0)
	assert_lt(grid.distance_m(1, lake), crew.region_m())
	assert_true(crew.water_dirty(lake))
	assert_eq(o.step_price(), {"cubes": 800.0, "parts": 60.0})
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_skimmer"])
	assert_false(crew.is_claimed(lake), "the quote leaves the pickup free")
	crew.cells.set_junk(lake, 0.0)
	assert_eq(o.step_price(), cleaner, "the last floating pickup is gone")
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_scoopie"])
	crew.focus = null
	assert_eq(o.step_price(), {"cubes": 800.0, "parts": 60.0}, "without a local view keep the usual price fallback")


class FairgroundScale extends FarYard:
	var current_site := 2

	func site() -> int:
		return current_site

	func bin_point() -> Variant:
		return null


## A stroll out of Gantry Works' range: its bench is 700 m away and Landing Yard 2.5 km. The card said
## "Follow the amber marker home to the tall smoke" and the beam stood at Landing Yard.
func test_a_stroll_out_of_a_far_base_leads_back_to_that_base() -> void:
	var saved := [JunkCube.planet_radius, Pace.heavy_at]
	JunkCube.planet_radius = 0.0
	Pace.heavy_at = 0
	GameState.flags = {"signal_tower": 1}
	GameState.upgrades = {"baler": 1}
	GameState.currencies = {"cubes": BigNum.from_float(10000), "parts": BigNum.from_float(1000)}
	var yard := _garden_row()
	var o := _yard_card(yard, "tower2")
	var w := o.world as TravelWorld
	w.depot = add_child_autofree(Node3D.new())
	w.patch = Walker.new()
	w.patch.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w.patch)
	w.patch.position = Vector3.RIGHT * 1800.0
	yard.sm.sites[7].transform = Transform3D(Basis(), Vector3.RIGHT * 2500.0)
	var pad := yard.sm.pad_xf(7).origin
	yard.site = -1
	o.situation = o.situation_hint()
	assert_string_contains(o.situation, "tall smoke", "no bench there yet: home is the only one")
	FarYard.mark_built(7, "bench")
	o.situation = o.situation_hint()
	assert_eq(o.situation, "Back to Gantry Works")
	assert_eq(o.waypoint_target(), pad)
	w.patch.carried.append(autofree(JunkCube.new()))
	o.situation = o.situation_hint()
	assert_string_contains(o.situation, "Gantry Works", "a bale goes to its scale too")
	assert_eq(o.waypoint_target(), pad)
	w.patch.position = Vector3.RIGHT * 900.0
	o.situation = o.situation_hint()
	assert_string_contains(o.situation, "tall smoke", "nearer to Landing Yard: home")
	JunkCube.planet_radius = saved[0]
	Pace.heavy_at = saved[1]


## Walked to a far base that has no bench yet, the rocket parked elsewhere: the card sent him to Landing
## Yard past a nearer base that has one.
func test_a_far_base_without_a_bench_leads_to_the_nearest_bench() -> void:
	var saved := [JunkCube.planet_radius, Pace.heavy_at]
	JunkCube.planet_radius = 0.0
	Pace.heavy_at = 0
	GameState.flags = {"signal_tower": 1}
	GameState.upgrades = {"baler": 1}
	GameState.currencies = {"cubes": BigNum.from_float(10000), "parts": BigNum.from_float(1000)}
	var yard := _garden_row()
	var o := _yard_card(yard, "tower2")
	var w := o.world as TravelWorld
	w.depot = add_child_autofree(Node3D.new())
	w.patch = Walker.new()
	w.patch.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w.patch)
	yard.sm.sites[7].transform = Transform3D(Basis(), Vector3.RIGHT * 2500.0)
	yard.sm.sites[8].transform = Transform3D(Basis(), Vector3.RIGHT * 1800.0)
	w.patch.position = Vector3.RIGHT * 2500.0
	yard.site = 7
	var home: Variant = o.step_target(o.current()).get("pos")
	assert_ne(home, yard.sm.pad_xf(8).origin, "no bench there: home")
	FarYard.mark_built(8, "bench")
	assert_eq(o.step_target(o.current()).get("pos"), yard.sm.pad_xf(8).origin)
	o.situation = o.situation_hint()
	assert_eq(o.situation, "Back to %s" % HubPlan.hub_name("verdance", 8))
	assert_eq(o.waypoint_target(), yard.sm.pad_xf(8).origin)
	yard.sites.rocket_spot = add_child_autofree(Node3D.new())
	assert_true(o.step_target(o.current()).get("fly_home", false), "with the rocket beside him he flies")
	yard.sites.rocket_spot.hide()
	FarYard.mark_built(7, "bench")
	assert_eq(o._near_yard(), -1, "its own bench is on the way up")
	JunkCube.planet_radius = saved[0]
	Pace.heavy_at = saved[1]


func test_continue_at_gantry_waits_for_the_saved_bench_instead_of_pointing_home() -> void:
	var saved := [JunkCube.planet_radius, Pace.heavy_at]
	JunkCube.planet_radius = 0.0
	Pace.heavy_at = 0
	GameState.flags = {"signal_tower": 1}
	GameState.currencies = {"cubes": BigNum.from_float(10000), "parts": BigNum.from_float(1000)}
	var yard := _garden_row()
	var o := _yard_card(yard, "tower2")
	var w := o.world as TravelWorld
	w.depot = add_child_autofree(Node3D.new())
	w.patch = Walker.new()
	w.patch.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w.patch)
	w.patch.position = Vector3.RIGHT * 1600.0
	yard.sm.sites[7].transform = Transform3D(Basis(), w.patch.position)
	yard.sites.rocket_spot = add_child_autofree(Node3D.new())
	yard.sites.rocket_spot.position = w.patch.position + Vector3.FORWARD * 5.0
	var local := FairgroundScale.new()
	local.current_site = 7
	local.name = "FarYard"
	yard.sites.add_child(local)
	yard.site = 7
	assert_true(o.step_target(o.current()).get("fly_home", false), "a yard without a bench still needs a flight")
	FarYard.mark_built(7, "bench")
	HubPlan.state(7)["woken"] = true
	yard.sm.nearest = 0
	assert_true(o.is_lost(), "the only registered bin is still at Landing Yard")
	for site: int in [0, -1, 7]:
		yard.site = site
		o.situation = o.situation_hint()
		assert_eq(o.situation, "", "no smoke or flight instruction during the yard polls")
		assert_null(o.waypoint_target())
		assert_eq(o.bench_row(), ["patch", "hb_signal_tower"])
	var bench: Node3D = add_child_autofree(Node3D.new())
	bench.position = w.patch.position + Vector3.RIGHT * 15.0
	local._models["7:bench"] = bench
	o.situation = o.situation_hint()
	assert_eq(o.situation, "")
	assert_eq(o.waypoint_target(), bench.global_position)
	JunkCube.planet_radius = saved[0]
	Pace.heavy_at = saved[1]


func test_recent_heavy_scrap_keeps_garden_rows_scale_and_funded_jobs_in_reach() -> void:
	var saved := [PlanetCfg.current, Pace.heavy_at, Pace.heavy_need]
	PlanetCfg.current = "verdance"
	GameState.upgrades = {"baler": 1, "lift_strength": 1}
	GameState.currencies = {"cubes": BigNum.from_float(10000), "parts": BigNum.from_float(1000)}
	var yard := _garden_row()
	var o := _yard_card(yard, "hub_wake_2")
	var local := FairgroundScale.new()
	local.current_site = 9
	local.name = "FarYard"
	yard.sites.add_child(local)
	var scale := Depot.new()
	scale.bare = true
	add_child_autofree(scale)
	scale.position = Vector3(-8, 0, 2)
	local._depots[9] = scale
	var bench: Node3D = add_child_autofree(Node3D.new())
	bench.position = Vector3(-8, 0, 7.5)
	local._models["9:bench"] = bench
	var fleet: SphereFleet = autofree(SphereFleet.new())
	fleet.crew = autofree(SphereCrew.new())
	o.world.fleet = fleet
	var pilot: Patch = autofree(Patch.new())
	o.world.patch = pilot
	pilot.carried.append(autofree(JunkCube.new()))
	Pace.heavy_at = Time.get_ticks_msec()
	Pace.heavy_need = Pace.SIZE_LARGE
	o.situation = o.situation_hint()
	assert_string_contains(o.situation, "this base's bin")
	assert_eq(o.waypoint_target(), scale.global_position)
	pilot.carried.clear()
	o.situation = o.situation_hint()
	assert_eq(o.situation_to, "", "no trip home for Lift before the first block")
	yard.sm.cells.set_junk(0, 0.0)
	for job: String in ["bench", "bot_bay", "robot"]:
		o.situation = o.situation_hint()
		assert_eq(o.waypoint_target(), yard.build_target(), job)
		if job != "robot":
			FarYard.mark_built(9, job)
	yard.robots = 1
	o.situation = o.situation_hint()
	assert_eq(o.waypoint_target(), bench.global_position, "the next cleanup can use the local Lift upgrade")
	# The crew finishes the fourth block while the Lift warning is fresh.
	# Lumi can buy Lift II, but the bale in hand can pay for the Windpump.
	for h: int in [1, 2, 3]:
		yard.sm.cells.set_junk(h, 0.0)
	yard.landmark_pos = Vector3(-19, 0, -34)
	var bill := HubPlan.wake_cost("verdance")
	GameState.currencies.cubes = BigNum.from_float(bill.cubes - 50.0)
	GameState.currencies.parts = BigNum.from_float(bill.parts - 1.0)
	assert_true(GameState.can_afford("cubes", Economy.upgrade_cost("lift_strength")))
	assert_eq(o.step_price(), bill)
	assert_eq(o.step_target(o.current()).to, "hex")
	pilot.compartment.add("metal", pilot.capacity())
	o._was_full = true  # The full-chest alert has already played.
	o.situation = o.situation_hint()
	assert_eq(o.situation_kind, "chest", "finish pressing even when both currencies are short")
	pilot.compartment.take_all()
	GameState.currencies.parts = BigNum.from_float(bill.parts)
	pilot.carried.append(autofree(JunkCube.new()))
	o.situation = o.situation_hint()
	assert_string_contains(o.situation, "this base's bin")
	assert_eq(o.waypoint_target(), scale.global_position)
	pilot.carried.clear()
	GameState.currencies.cubes = BigNum.from_float(bill.cubes)
	o.situation = o.situation_hint()
	assert_eq(o.waypoint_target(), yard.landmark_pos, "the sale restores the Windpump marker")
	PlanetCfg.current = saved[0]
	Pace.heavy_at = saved[1]
	Pace.heavy_need = saved[2]


func test_ochre_truck_funding_survives_a_sale_trip_to_the_mirrors() -> void:
	var planet := PlanetCfg.current
	PlanetCfg.current = "ochre"
	HubPlan.active_planet = "ochre"
	GameState.flags = {"rocket_tier": 3}
	GameState.stats = {"hubs_seen": 5, "hubs_woken": 4}
	GameState.orbit.merge({"rocket_owned": true, "rocket_site": 5})
	var yard := _garden_row(6)
	yard.planet = "ochre"
	_plain_jobs(5)
	yard.sm.planet_id = "ochre"
	yard.sm.built.resize(8)
	yard.sm.regions[5] = yard.sm.regions[9]
	var o := _yard_card(yard, "")
	yard.site = 5
	yard.landmark_pos = Vector3(21, 5, 80)
	for i: int in [1, 2, 3, 4]:
		HubPlan.state(i).merge({"seen": true, "woken": true})
		yard.sm.built[i] = 1
	HubPlan.state(5).merge({"seen": true, "base": 0})
	FarYard.mark_built(5, "bench")
	var local := FairgroundScale.new()
	local.current_site = 5
	local.name = "FarYard"
	yard.sites.add_child(local)
	var scale := Depot.new()
	scale.bare = true
	add_child_autofree(scale)
	local._depots[5] = scale
	o.chain = PlanetSteps.objectives([], "ochre")
	while o.chain[o.step].id != "hub_wake_6":
		o.step += 1
	var bill := HubPlan.wake_cost("ochre")
	assert_eq(bill, {"cubes": 200000.0, "parts": 60.0})
	GameState.currencies["parts"] = BigNum.from_float(8727)
	GameState.currencies["cubes"] = BigNum.from_float(43971)
	GameState.upgrades = {"baler": 1}
	assert_eq(o.step_price(), bill)
	assert_eq(o.step_target(o.current()).to, "hex")
	assert_string_contains(o.current().desc, Currencies.local_unit("ochre"))
	assert_string_contains(o.current().desc, "scale")
	scale.hide()
	assert_string_contains(o.current().desc, "Save up")
	scale.show()
	yard.site = 4
	GameState.orbit.rocket_site = 4
	assert_true(o.step_price().is_empty(), "the return flight never waits for money")
	assert_string_contains(o.current().get("desc", ""), "Truck Stop OH-7")
	assert_eq(o.step_target(o.current()).get("pos"), yard.sm.pad_xf(4).origin)
	GameState.currencies["cubes"] = BigNum.from_float(200000)
	assert_eq(o.step_target(o.current()).get("pos"), yard.sm.pad_xf(4).origin, "skip the already paid mirrors")
	yard.site = 5
	GameState.orbit.rocket_site = 5
	assert_eq(o.step_price(), bill)
	assert_eq(o.step_target(o.current()).get("pos"), yard.landmark_pos)
	assert_false(HubPlan.woken(5))
	PlanetCfg.current = planet


func test_big_wheel_funding_keeps_the_scale_and_then_the_landmark_in_reach() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "")
	var w := o.world as TravelWorld
	w.patch = autofree(Patch.new())
	w.goals = autofree(Goals.new())
	w.goals.world = w
	for goal: Dictionary in Economy.read_json("res://data/goals.json")["goals"]:
		if goal.id == "hub_wake_5":
			w.goals.chain.append(goal)
	GameState.flags = {"rocket_tier": 2}
	for i: int in [9, 7, 8]:
		HubPlan.state(i)["woken"] = true
	yard.site = 2
	yard.sm.regions[2] = yard.sm.regions[9]
	HubPlan.state(2).merge({"seen": true, "base": 0})
	yard.landmark_pos = Vector3(48, 9, 12)
	FarYard.mark_built(2, "bench")
	FarYard.mark_built(2, "bot_bay")
	yard.robots = 2
	for h: int in 4:
		yard.sm.cells.set_junk(h, 0.0)
	var bay := FairgroundScale.new()
	bay.name = "FarYard"
	yard.sites.add_child(bay)
	var scale := Depot.new()
	scale.bare = true
	scale.patch = w.patch
	add_child_autofree(scale)
	scale.position = Vector3(-8, 0, 2)
	bay._depots[2] = scale
	# Balance after the fourth local block on the earned Fairground run.
	GameState.currencies["cubes"] = BigNum.from_float(31535)
	GameState.currencies["parts"] = BigNum.from_float(1845)
	var bill := HubPlan.wake_cost("verdance")
	GameState.upgrades = {}
	assert_string_contains(o.current().desc, "Save up for")
	GameState.upgrades.baler = 1
	scale.hide()
	assert_string_contains(o.current().desc, "Save up for")
	scale.show()
	scale.set_physics_process(false)
	assert_string_contains(o.current().desc, "Save up for")
	scale.set_physics_process(true)
	assert_eq(ObjectiveCard.title_of(o.current()), "Recover the fuel cell")
	assert_eq(o.current().desc, "Carry bales to the scale by the bin for cubes.")
	assert_eq(o.step_price(), bill)
	assert_eq(o.step_target(o.current()).to, "hex")
	w.patch.carried.append(autofree(JunkCube.new()))
	var heavy := Pace.heavy_at
	Pace.heavy_at = 0
	o.situation = o.situation_hint()
	Pace.heavy_at = heavy
	assert_string_contains(o.situation, "this base's bin")
	assert_eq(o.waypoint_target(), scale.global_position)
	w.patch.carried.clear()
	o.situation = ""
	GameState.currencies["cubes"] = BigNum.from_float(bill.cubes)
	GameState.currencies["parts"] = BigNum.from_float(bill.parts - 1)
	assert_string_contains(o.current().desc, "Save up for")
	GameState.currencies["parts"] = BigNum.from_float(bill.parts)
	assert_eq(ObjectiveCard.title_of(o.current()), "Recover the fuel cell")
	assert_string_contains(o.current().desc, "Wake the Big Wheel")
	assert_string_contains(o.current()._yard_offer, "Big Wheel")
	var view := GoalsPanel.new()
	view.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(view)
	var hud := view.objective
	hud.bind(o)
	var radio: Subtitles = add_child_autofree(Subtitles.new())
	radio.process_mode = Node.PROCESS_MODE_DISABLED
	radio._phase = 2
	radio._cur = {"text": "Lumi?", "speaker": "glim"}
	var original := TranslationServer.get_locale()
	for lang: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		hud._process(12.0)
		assert_lte(hud.get_combined_minimum_size().x, ObjectiveCard.W, lang)
		assert_true(hud._reward_row.visible or hud._why.visible, lang)
		if hud._reward_row.visible:
			assert_eq(hud._reward_row.get_child(2).text, Currencies.exact_text(bill.cubes))
			assert_eq(hud._reward_row.get_child(4).text, Currencies.exact_text(bill.parts))
		else:
			assert_string_contains(hud._why.text, Currencies.cost_text(bill, 1.0, true))
		radio.pill().visible = true
		hud._process(0.1)
		assert_eq(hud._title.text, o.current()._yard_offer, lang)
		assert_lte(hud.get_combined_minimum_size().x, ObjectiveCard.W, lang)
		assert_false(hud._reward_row.visible or hud._why.visible, lang)
		radio.pill().visible = false
		hud._process(0.1)
		assert_eq(hud._title.text, ObjectiveCard.title_of(o.current()), lang)
	TranslationServer.set_locale(original)
	assert_eq(o.step_target(o.current()).pos, yard.landmark_pos)
	assert_false(HubPlan.woken(2), "the player still wakes it")


func test_juno_names_the_town_and_follows_each_local_job_even_after_backtracking() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "hub_wake_2")
	var voice := GlimDirector.GuideVoice.new()
	yard.site = 0
	assert_string_contains(voice.next_cue(o).text, "Garden Row")
	yard.site = 9
	var first := voice.next_cue(o)
	assert_string_contains(first.text, "Garden Row")
	yard.sm.cells.set_junk(0, 0.0)
	assert_string_contains(voice.town_cue(o, o.current()).text, FarYard.title("bench"))
	FarYard.mark_built(9, "bench")
	assert_string_contains(voice.town_cue(o, o.current()).text, FarYard.title("bot_bay"))
	FarYard.mark_built(9, "bot_bay")
	assert_string_contains(voice.town_cue(o, o.current()).text, "robot")
	yard.robots = 1
	assert_ne(voice.town_cue(o, o.current()).id, first.id, "the second cleanup has its own cue")
	for i: int in 4:
		yard.sm.cells.set_junk(i, 0.0)
	assert_string_contains(voice.town_cue(o, o.current()).text, "Windpump")
	yard.site = 0
	assert_string_contains(voice.next_cue(o).text, "Garden Row")


func test_an_optional_stop_can_make_a_rocket_upgrade_due_early() -> void:
	var yard := _garden_row()
	var o := _yard_card(yard, "hub_fly_3")
	GameState.flags["rocket_tier"] = 1
	GameState.orbit.merge({"rocket_owned": true, "rocket_site": 9})
	HubPlan.state(9)["woken"] = true
	HubPlan.state(5)["woken"] = true
	assert_true(HubPlan.at_limit("verdance"))
	assert_eq(o.current()["text"], "Upgrade the rocket first")
	assert_eq(o.step_price(), RocketTiers.next_def()["cost"])
	assert_eq(o.bench_row(), ["patch", "rocket_tier"])
	GameState.flags["rocket_tier"] = 2
	assert_eq(o.current()["text"], "Fly to the next base")
	assert_true(o.step_price().is_empty())
	assert_eq(o.step_target(o.current()).get("pos"), yard.sm.pad_xf(9).origin, "the parked rocket remains a target outside draw distance")
	HubPlan.state(7)["seen"] = true
	var wake := _yard_card(_garden_row(), "hub_wake_3")
	assert_string_contains(wake.current()["desc"], "Gantry Works")
	assert_true(wake.step_price().is_empty(), "a hop back for supplies should not bill Garden Row again")


func test_upgrading_on_another_planet_counts_on_return_to_verdance() -> void:
	GameState.flags["rocket_tier"] = 3
	GameState.stats.erase("rocket_tier")
	var ob: Objectives = autofree(Objectives.new())
	var goals: Goals = autofree(Goals.new())
	goals.chain = [{"type": "stat", "key": "rocket_tier", "target": 3}]
	assert_eq(ob.value_of(goals.chain[0]), 3.0)
	assert_eq(goals.value_of(0), 3.0)


func test_the_globe_names_the_earned_walk_and_then_the_first_flight() -> void:
	var planet := PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState.flags.erase("yard_global")
	GameState.stats["hubs_seen"] = 0
	GameState.stats["hubs_woken"] = 0
	var yard := _garden_row()
	HubPlan.state(9).erase("seen")
	var ob := _yard_card(yard, "")
	var w := ob.world as TravelWorld
	w.objectives = ob
	yard.so = w.orbit
	yard.site = 0
	yard.sm.planet_id = "verdance"
	yard.sm.built.resize(10)
	yard.sm.built[0] = 1
	yard.sm.regions[0] = PackedInt32Array([1, 2])
	yard.sm.regions[7] = PackedInt32Array([3, 4])
	w.orbit.globe = autofree(OrbitPlanet.new())
	w.orbit.globe.site_manager = yard.sm
	var layers: OrbitLayers = autofree(OrbitLayers.new())
	layers.so = w.orbit
	var map := GlobeView.new()
	map.areas_fn = layers.map_areas
	map.survey_fn = layers.map_survey
	map.hub_names = layers.map_names
	map.hub_dirs = func() -> Array:
		return yard.sm.sites.map(func(s: Dictionary) -> Vector3: return s.transform.origin.normalized())
	map.pod_dir = func() -> Vector3: return Vector3.RIGHT
	add_child_autofree(map)
	for d: Dictionary in Economy.read_json(Objectives.PATH)["objectives"]:
		if d.id in ["base2", "hub_fly_2", "hub_wake_2", "shuttle", "hub_fly_3"]:
			ob.chain.append(d)
	map._place_glyphs()
	map._refresh_progress()
	assert_eq(map.read_progress().rows[1].kind, "locked", "the Workshop still comes first")
	assert_eq(map._glyphs.get_child(9).get_child_count(), 0)
	ob.step = 1
	assert_eq(ob.current().text, "Walk to Garden Row")
	var clue := ob.discovery_hint("USB")
	assert_string_contains(clue, "Garden Row")
	assert_string_contains(clue, "optional")
	for find: Dictionary in preload("res://systems/field_relics.gd").catalog():
		assert_eq(ob.discovery_hint(find.name), "", "passing a light should not give another order")
	map._refresh_progress()
	var walk := map.read_progress()
	assert_string_contains(walk.planet, "Garden Row")
	assert_eq(walk.rows[1].name, "Garden Row")
	assert_eq(map._glyphs.get_child(9).get_child(0).text, "Garden Row")
	assert_eq(walk.rows[2].kind, "locked")
	assert_eq(map._glyphs.get_child(7).get_child_count(), 0)
	var placed := map._glyphs
	yard.site = -1
	yard.sm.nearest = 9
	map._refresh_progress()
	assert_false(map.read_progress().rows[1].here, "the nearer town is still ahead")
	assert_same(map._glyphs, placed, "unchanged labels stay in place")
	assert_false(HubPlan.seen(9), "reading the map never grants arrival")
	assert_false(w.orbit.sites.rocket_unlocked())
	GameState.orbit["rocket_owned"] = true
	assert_eq(layers.map_survey().destination, "Garden Row", "the same trip in an old rocket save")
	GameState.orbit.erase("rocket_owned")
	HubPlan.state(9).seen = true
	yard.site = 0
	ob.step = 2
	assert_eq(layers.map_survey().destination, "Garden Row", "a visit home during the Windpump repair")
	yard.site = 9
	assert_eq(layers.map_survey().destination, "", "work here, no more walking")
	assert_eq(ob.discovery_hint("USB"), "USB", "local finds have their own prompts again")
	HubPlan.state(9).woken = true
	ob.step = 3
	map._refresh_progress()
	assert_eq(map.read_progress().rows[2].kind, "locked", "build the rocket first")
	yard.site = 0
	var price: Dictionary = YardBuilds.def("shuttle").cost
	for key: String in price:
		GameState.currencies[key] = BigNum.from_float(float(price[key]))
	assert_eq(layers.map_survey().destination, "Garden Row", "take the paid-up coil back to the pad")
	GameState.currencies["parts"] = BigNum.from_float(float(price.parts) - 1.0)
	assert_eq(layers.map_survey().destination, "", "earn the missing Part before walking back")
	GameState.currencies["parts"] = BigNum.from_float(float(price.parts))
	GameState.currencies["cubes"] = BigNum.from_float(float(price.cubes) - 1.0)
	assert_eq(layers.map_survey().destination, "", "spending the launch budget locally cancels the trip")
	GameState.currencies["cubes"] = BigNum.from_float(float(price.cubes))
	yard.site = 9
	assert_eq(layers.map_survey().destination, "", "the pad is local")
	GameState.orbit["rocket_owned"] = true
	GameState.orbit["rocket_site"] = 9
	ob.step = 4
	map._refresh_progress()
	var flight := map.read_progress()
	assert_string_contains(flight.planet, "Gantry Works")
	assert_eq(flight.rows[2].name, "Gantry Works")
	assert_eq(map._glyphs.get_child(7).get_child(0).text, "Gantry Works")
	assert_eq(flight.rows[3].kind, "locked")
	assert_false(HubPlan.seen(7))
	HubPlan.state(7).seen = true
	assert_eq(layers.map_survey().destination, "", "the arrival retires the direction")
	PlanetCfg.current = planet
	await wait_process_frames(2)


func test_legacy_rocket_changes_both_garden_row_card_and_wren() -> void:
	var world: TravelWorld = autofree(TravelWorld.new())
	world.wren = autofree(Wren.new())
	world.orbit = autofree(SliceOrbit.new())
	world.orbit.w = world
	world.orbit.sites = autofree(OrbitSites.new())
	world.orbit.sites.so = world.orbit
	var o: Objectives = autofree(Objectives.new())
	o.world = world
	o.revealed = true
	var cfg: Dictionary = Economy.read_json(Objectives.PATH)
	for d: Dictionary in cfg["objectives"]:
		if d["id"] == "hub_fly_2":
			o.chain.append(d)
	GameState.stats["hubs_seen"] = 0
	GameState.flags["signal_tower"] = 1
	GameState.flags["wren_briefed"] = true
	GameState.flags["wren_steps"] = []
	assert_true(o.walking(o.current()))
	assert_eq(o.current()["text"], "Walk to Garden Row")
	GameState.orbit["rocket_owned"] = true
	var step := o.current()
	assert_false(o.walking(step))
	assert_eq(step["text"], "Fly to Garden Row")
	assert_eq(step["short"], step["text"])
	o._narrate()
	assert_eq(world.wren._queue.size(), 1)
	assert_eq(world.wren._queue[0]["text"], tr(Objectives.GARDEN_RADIO))
	assert_eq(o.chain[0]["text"], "Walk to Garden Row", "the next fresh game still walks")


class FarBeam extends Objectives:
	func _arc_beam(_def: Dictionary, _key: String) -> Variant:
		return Vector3(0.0, 9.0, 0.0)  # Garden Row's pad


## "Before you go: build Landing Yard's Depot": the beam stood on Garden Row, over a kilometre away.
func test_the_beam_goes_to_the_workbench_for_the_depot_before_the_walk() -> void:
	var o: FarBeam = autofree(FarBeam.new())
	o.world = autofree(TravelWorld.new())
	var walk: Dictionary = {"id": "hub_fly_2", "walk_to": 1, "type": "stat", "key": "hubs_seen", "target": 2}
	assert_eq(o.step_target(walk)["to"], "place", "on to Garden Row")
	walk["_depot_row"] = true
	assert_eq(o.step_target(walk)["to"], "bench", "first where the card sends him")
	assert_eq(o.step_target(walk)["row"], ["patch", "hub_level"])


func test_rocket_picker_retires_completed_base_offers() -> void:
	assert_eq(OrbitSites.destination_offer("verdance", 9), HubPlan.reason("verdance", 9))
	assert_string_contains(OrbitSites.destination_offer("verdance", 7), "hull plates")
	HubPlan.state(9)["woken"] = true
	assert_eq(OrbitSites.destination_offer("verdance", 9), "")
	assert_ne(OrbitSites.destination_offer("verdance", 7), "")


func test_optional_site_does_not_substitute_for_the_first_lift_coil() -> void:
	var o: Objectives = autofree(Objectives.new())
	var arrive := {"id": "hub_fly_2", "key": "hubs_seen"}
	var wake := {"id": "hub_wake_2", "key": "hubs_woken"}
	GameState.stats["hubs_seen"] = 1
	GameState.stats["hubs_woken"] = 1
	assert_eq(o.value_of(wake), 1.0, "a legacy save can still use its totals")
	HubPlan.state(5)["woken"] = true
	assert_eq(o.value_of(arrive), 0.0)
	assert_eq(o.value_of(wake), 0.0)
	var garden := FarYard.rocket_base("verdance")
	HubPlan.state(garden)["seen"] = true
	assert_eq(o.value_of(arrive), 1.0)
	assert_eq(o.value_of(wake), 0.0)
	HubPlan.state(garden)["woken"] = true
	assert_eq(o.value_of(wake), 1.0)
	var crane := {"id": "hub_wake_3", "key": "hubs_woken"}
	GameState.stats["hubs_woken"] = 2
	assert_eq(o.value_of(crane), 1.0, "two wakes without the crane cannot award hull plates")
	HubPlan.state(7)["woken"] = true
	assert_eq(o.value_of(crane), 2.0)


func test_only_a_finished_route_brings_the_closest_crew_pickup_beside_home() -> void:
	var rows := []
	for site: int in [0, 2, 5, 1, 3, 6]:
		rows.append({"site": site, "home": site == 0, "name": HubPlan.hub_name("verdance", site),
			"pickup": site in [1, 3]})
	OrbitSites._return_offers(rows, "")
	assert_eq(rows[1].site, 2, "the first repairs keep their order")
	for e: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(e.site)["woken"] = true
	var marked := rows.duplicate(true)
	OrbitSites._return_offers(marked, HubPlan.hub_name("verdance", 6))
	assert_eq(marked[1].site, 6)
	assert_eq(marked[1].tag, tr("NEXT STOP"))
	OrbitSites._return_offers(rows, "")
	assert_eq(rows.map(func(r: Dictionary) -> int: return r.site), [0, 1, 2, 5, 3, 6])
	assert_false(rows[1].has("tag"), "this is an optional pickup")
	rows.pop_front()
	rows[0].pickup = false
	OrbitSites._return_offers(rows, "")
	assert_eq(rows[0].site, 3, "from home, an available pickup can come first")


func test_return_picker_marks_the_flight_and_shows_only_unclaimed_gifts() -> void:
	var rows := []
	for site: int in [0, 2, 5, 1, 3, 6]:
		rows.append({"site": site, "home": site == 0, "name": HubPlan.hub_name("verdance", site), "km": 2.5,
			"offer": tr(OrbitSites.destination_offer("verdance", site))})
	var stop := HubPlan.hub_name("verdance", 6)
	OrbitSites._return_offers(rows, stop)
	assert_eq(rows[0].site, 0)
	assert_eq(rows[1].site, 6)
	assert_eq(rows[1].tag, tr("NEXT STOP"))
	assert_eq(rows[1].gift, {"cubes": 30000.0})
	assert_false(rows[2].has("gift"), "the Fairground already names its fuel cell")
	var p := RocketPicker.new()
	add_child_autofree(p)
	p.entries_fn = func() -> Array: return rows
	p.open()
	var gifts := []
	for row: Node in p._list.get_children():
		for node: Node in row.find_children("*", "Control", true, false):
			if node is CurrencyIcon:
				gifts.append(node.currency)
	assert_eq(gifts, ["cubes", "parts", "cubes", "parts"])
	HubPlan.state(6)["woken"] = true
	var visited := [{"site": 6, "name": stop}]
	OrbitSites._return_offers(visited, "")
	assert_false(visited[0].has("gift"))
	p.close()
	await get_tree().process_frame


func test_continue_counts_each_landing_once_including_a_legacy_duplicate() -> void:
	var goals: Goals = autofree(Goals.new())
	goals.chain = [{"type": "districts"}]
	GameState.orbit["hubs_flown"] = JSON.parse_string("[6,0,6,2]")
	assert_eq(goals.value_of(0), maxf(3.0, float(GameState.districts.size())))
	assert_eq(OrbitSites.landing_history(6), [6, 0, 2])
	GameState.orbit["hubs_flown"] = JSON.parse_string(JSON.stringify(OrbitSites.landing_history(7)))
	assert_eq(OrbitSites.landing_history(0), [6, 0, 2, 7])
	assert_eq(goals.value_of(0), maxf(4.0, float(GameState.districts.size())))


func test_offworld_flight_matches_card_and_return(planet: String = use_parameters(["ochre", "rime", "tidewell", "anvil"])) -> void:
	var previous := PlanetCfg.current
	var active := HubPlan.active_planet
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	GameState.flags = {"rocket_tier": 3}
	GameState.orbit["rocket_owned"] = true
	var yard := _garden_row()
	yard.planet = planet
	yard.sm.planet_id = planet
	var card := _yard_card(yard, "")
	yard.site = 0
	var site := card.plan_site(2)
	var town := HubPlan.hub_name(planet, site)
	var steps := PlanetSteps.steps_for(planet)
	var trip: Dictionary = steps[0]
	var repair: Dictionary = steps[1]
	assert_ne(town, "")
	assert_eq(card.flight_destination(trip), town)
	assert_eq(card.progress(false, trip), [-1.0, town])
	var sides: Array = HubPlan.entries(planet).filter(func(e: Dictionary) -> bool: return not HubPlan.is_main(planet, int(e.site)))
	var side: int = 8 if sides.is_empty() else int(sides[0].site)  # Ochre and Tidewell have every base in their story
	var rows := [{"site": 0, "name": "Home", "home": true}, {"site": side, "name": "Other"}, {"site": site, "name": town}]
	OrbitSites._return_offers(rows, town, planet)
	assert_eq(rows[1].name, town)
	assert_true(rows[1].get("preferred", false))
	assert_false(rows[1].has("gift"), "the main path names its own reward")
	assert_eq(rows[2].get("gift", {}), {} if sides.is_empty() else HubPlan.entry(planet, side).get("gift", {}), "a side base shows what it pays")
	HubPlan.state(site).seen = true
	assert_eq(card.flight_destination(trip), "")
	assert_eq(card.flight_destination(repair), town)
	var pilot := Walker.new()
	pilot.set_physics_process(false)
	add_child_autofree(pilot)
	card.world.patch = pilot
	yard.site = -1
	pilot.global_position = yard.sm.sites[site].transform.origin + Vector3.RIGHT * 85.0
	assert_eq(card.flight_destination(repair), "", "no return flight while the yard loads")
	pilot.global_position += Vector3.RIGHT * 500.0
	assert_eq(card.flight_destination(repair), town, "still guide a distant player back")
	yard.site = site
	assert_eq(card.flight_destination(repair), "")
	PlanetCfg.current = previous
	HubPlan.active_planet = active


func test_tidewell_pump_routes_to_salt_until_funded() -> void:
	var planet := PlanetCfg.current
	PlanetCfg.current = "tidewell"
	HubPlan.active_planet = "tidewell"
	GameState.flags = {"rocket_tier": 3}
	GameState.stats = {"hubs_seen": 1}
	GameState.orbit.merge({"rocket_owned": true, "rocket_site": 1})
	var yard := _garden_row(5)
	yard.planet = "tidewell"
	yard.sm.planet_id = "tidewell"
	yard.sm.regions[1] = yard.sm.regions[9]
	var o := _yard_card(yard, "")
	yard.site = 1
	yard.landmark_pos = Vector3(23, 4, 40)
	HubPlan.state(1).merge({"seen": true, "base": 0})
	for id: String in ["bench", "bot_bay"]:
		FarYard.mark_built(1, id)
	yard.robots = 1
	var local := FairgroundScale.new()
	local.current_site = 1
	local.name = "FarYard"
	yard.sites.add_child(local)
	var scale := Depot.new()
	scale.bare = true
	add_child_autofree(scale)
	local._depots[1] = scale
	o.chain = PlanetSteps.objectives([], "tidewell")
	while o.chain[o.step].id != "hub_wake_2":
		o.step += 1
	var bill := HubPlan.wake_cost("tidewell")
	GameState.upgrades = {"baler": 1}
	GameState.currencies["parts"] = BigNum.from_float(9000)
	GameState.currencies["cubes"] = BigNum.from_float(0)
	assert_eq(o.step_price(), bill)
	assert_eq(o.step_target(o.current()).to, "hex")
	assert_eq(o.current().desc, "Carry bales to the scale by the bin for salt.")
	GameState.currencies["cubes"] = BigNum.from_float(bill.cubes)
	assert_eq(o.step_target(o.current()).get("pos"), yard.landmark_pos)
	var w := o.world as TravelWorld
	w.objectives = o
	yard.so = w.orbit
	HubPlan.state(1)["woken"] = true
	for next_id: String in ["tw_keepsake2", "tw_haulbug", "tw_hex25", "tw_base3"]:
		o.step += 1
		assert_eq(o.current().id, next_id)
		assert_true(yard._card_says_it(), "do not suggest Corran Rig during " + next_id)
	yard.sites.rocket_spot = Node3D.new()
	add_child_autofree(yard.sites.rocket_spot)
	assert_string_contains(o.current().desc, "Fly to Saltpan Landing")
	assert_true(o.step_target(o.current()).get("fly_home", false))
	PlanetCfg.current = planet


func test_tidewell_survey_can_visit_the_next_base_then_resume_without_skipping_cleanup() -> void:
	_check_survey_visit("tidewell", "tw_pct10", "Coral Reach")


func test_rime_can_visit_melt_works_during_the_survey() -> void:
	_check_survey_visit("rime", "rime_pipes", "Melt Works")


func test_anvil_can_visit_slagback_quarry_during_the_survey() -> void:
	_check_survey_visit("anvil", "anvil_trail", "Slagback Quarry")


func _check_survey_visit(planet: String, milestone: String, town: String) -> void:
	var old := PlanetCfg.current
	PlanetCfg.current = planet
	HubPlan.active_planet = planet
	GameState.flags = {"rocket_tier": 3}
	GameState.stats = {"hubs_seen": 3, "hubs_woken": 3}
	GameState.orbit.merge({"rocket_owned": true, "rocket_site": 3}, true)
	var yard := _garden_row()
	yard.planet = planet
	yard.sm.planet_id = yard.planet
	yard.sm.cells = SphereCells.new(100)
	yard.sm.built.resize(10)
	yard.sm.built[3] = 1
	yard.sm.regions[3] = PackedInt32Array(range(10, 100))
	yard.sm.regions[4] = PackedInt32Array(range(10))
	for h in 100:
		yard.sm._region_of[h] = 4 if h < 10 else 3
	var o := _yard_card(yard, "")
	var w := o.world as TravelWorld
	w.objectives = o
	yard.so = w.orbit
	yard.site = 3
	for i in [1, 2, 3]:
		HubPlan.state(i).merge({"seen": true, "woken": true}, true)
	o.chain = PlanetSteps.objectives([], planet)
	while o.chain[o.step].id != milestone:
		o.step += 1
	o._refresh_route()
	assert_eq(o.flight_destination(o.current()), town)
	assert_eq(o.step_target(o.current()).to, "hex")
	var guide := GlimDirector.GuideVoice.new()
	assert_string_contains(guide.task_cue(o.current(), {}, o).text, town)
	GameState.flags.rocket_tier = 1
	assert_eq(o.flight_destination(o.current()), "", "no invitation beyond the ship's capacity")
	GameState.flags.rocket_tier = 3
	yard.site = 4
	HubPlan.state(4).merge({"seen": true, "base": 0}, true)
	GameState.orbit.rocket_site = 4
	o._refresh_route()
	assert_eq(o.current().id, "visit_4")
	assert_eq(o.chain[o.step].id, milestone)
	var survey_step := o.step
	for i in range(survey_step + 1, o.chain.size()):
		if o.chain[i].get("type") == "planet_pct":
			o.step = i
			o._refresh_route()
			assert_eq(o.current().id, "visit_4", "a survey milestone must not interrupt a local repair")
	o.step = survey_step
	HubPlan.state(4).woken = true
	o._refresh_route()
	assert_eq(o.current().id, milestone)
	PlanetCfg.current = old


func test_tidewell_story_surveys_never_delay_the_flight_to_rime() -> void:
	var milestones := PackedStringArray()
	var prior := 0.0
	var gate := Homeward.leave_pct(2)
	for entry: Dictionary in PlanetSteps.objectives([], "tidewell"):
		if entry.get("type") != "planet_pct":
			continue
		milestones.append(entry.id)
		var share := float(entry.target)
		assert_gt(share, prior, "a later story goal must move the survey forward")
		assert_lte(share, gate, "leave optional cleanup for the return trip")
		assert_string_contains(Objectives.task_title(entry), "%d%%" % roundi(share * 100))
		prior = share
	assert_eq(prior, gate)
	assert_eq(milestones, PackedStringArray(["tw_pct10", "tw_pct15", "tw_pct20", "tw_pct25"]),
		"keep legacy saves on their original steps")
