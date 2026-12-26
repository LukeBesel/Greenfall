extends GutTest
## [v10base] Owner playtest 3 #100-104: every far base's own yard (planet/sites/far_yard.gd), the
## junk round its pad (YardKeepOut.add_pad) and the ship's heading in the hop (HubHop.nose_along).

var _orbit: Dictionary
var _flags: Dictionary
var _active: String
var _upgrades: Dictionary
var _purse: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_active = HubPlan.active_planet
	_upgrades = GameState.upgrades.duplicate(true)
	_purse = GameState.currencies.duplicate()
	_stats = GameState.stats.duplicate(true)
	GameState.orbit = {"schema": 1}
	HubPlan.active_planet = "verdance"
	SiteReach.play_budget(get_tree(), 0)  # a base built in an earlier test file leaves the slices of play on


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	HubPlan.active_planet = _active
	GameState.upgrades = _upgrades
	GameState.currencies = _purse
	GameState.stats = _stats
	HubPlan.reload()


func test_every_far_base_asks_for_its_own_workbench_before_the_wake() -> void:
	for e: Dictionary in HubPlan.entries("verdance"):
		var s: int = int(e["site"])
		if HubPlan.is_home("verdance", s):
			continue
		var does: Array = HubPlan.chain("verdance", s).map(func(d: Dictionary) -> String: return str(d["do"]))
		assert_eq(HubPlan.chain("verdance", s)[0], {"do": "build", "id": "bin"}, "base %d starts with its trash bin" % s)
		does.pop_front()
		assert_eq(does[0], "clean", "base %d goes on with its junk" % s)
		assert_true(does.has("build"), "base %d has a build step (%s)" % [s, str(does)])
		assert_lt(does.find("build"), does.find("wake"), "base %d: the bench before the wake" % s)
		assert_eq(does[does.size() - 1], "wake")


func test_the_spots_have_prices_and_signs() -> void:
	for id: String in FarYard.ORDER:
		var c: Dictionary = FarYard.cost("verdance", id)
		assert_gt(float(c.get("cubes", 0)), 0.0, "%s has a price" % id)
		var sign_id: String = str((FarYard.SPOTS[id] as Array)[3])
		if id == SLED_POST:
			assert_eq(sign_id, "", "no picture shows a Sled Post: none, not another machine's")
		else:
			assert_ne(str(MachineArt.sign_def(sign_id).get("icon", "")), "", "%s has a picture sign" % id)
		assert_ne(FarYard.title(id), id)
	var sign := MachineArt.sign_post("locker", 2.1).mi(0.12, "S")
	autofree(sign)
	assert_gt(sign.mesh.get_surface_count(), 0, "the locker's sign draws")


func test_built_state_is_per_base_and_saved_in_the_orbit() -> void:
	assert_false(FarYard.is_built(9, "bench"))
	FarYard.mark_built(9, "bench")
	assert_true(FarYard.is_built(9, "bench"))
	assert_false(FarYard.is_built(7, "bench"), "another base's bench is its own")
	assert_false(FarYard.is_built(9, "locker"))
	FarYard.mark_built(9, "bot_bay")
	assert_true(BotBay.built("9"), "the Bot Bay's own store knows")
	assert_false(BotBay.built("7"))
	assert_true(bool(((GameState.orbit["hub_plan"] as Dictionary)["9"] as Dictionary)["yard"]["bench"]), "kept in the orbit save")
	FarYard.mark_built(9, "locker")
	assert_true(bool(GameState.flags.get("locker_owned", false)), "a locker at any base counts as owning one")


## A far base is level 1 until its landmark is woken, then level 2, which opens its Locker.
func test_a_far_locker_waits_for_the_wake() -> void:
	assert_false(FarYard.level_locked("verdance", 9, "bench"))
	assert_false(FarYard.level_locked("verdance", 9, "bot_bay"))
	assert_true(FarYard.level_locked("verdance", 9, "locker"))
	var yard: FarYard = autofree(FarYard.new())
	yard.planet = "verdance"
	var currencies := GameState.currencies.duplicate()
	GameState.currencies = {"cubes": BigNum.from_float(1.0e6), "parts": BigNum.from_float(1.0e4)}
	assert_false(yard.build(9, "locker"))
	assert_eq(GameState.get_currency("cubes").to_float(), 1.0e6, "no charge")
	assert_true(yard._prompt(9, "locker").begins_with("~ "), "a line to read, no key")
	GameState.currencies = currencies
	HubPlan.state(9)["woken"] = true
	assert_false(FarYard.level_locked("verdance", 9, "locker"))
	assert_true(yard._prompt(9, "locker").begins_with("E "))
	assert_false(FarYard.level_locked("no_plan_here", 3, "locker"), "a planet without landmarks never locks it")


## A Locker from before this rule stays, at a base that still sleeps.
func test_an_old_far_locker_stays() -> void:
	FarYard.mark_built(9, "locker")
	assert_true(FarYard.is_built(9, "locker"))
	var yard: FarYard = autofree(FarYard.new())
	assert_string_contains(yard._prompt(9, "locker"), "locker")


class LocalYard extends HubPurpose:
	var workers := 0

	func crew_summary(_site: int) -> Dictionary:
		return {"robots": workers, "text": "1 working" if workers else "No robots here yet"}

	func robots_at(_site: int) -> int:
		return workers

	func town_name(_site: int) -> String:
		return ""

	func status_text(_site: int) -> String:
		return "Asleep"


func test_return_picker_reports_a_hired_worker_before_the_landmark_wakes() -> void:
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.sm = autofree(SiteManager.new())
	sites.so = autofree(SliceOrbit.new())
	sites.so.globe = autofree(OrbitPlanet.new())
	sites.so.globe.terrain = SphereTerrain.new(SphereGrid.new())
	var local: LocalYard = autofree(LocalYard.new())
	sites.purpose = local
	for i: int in 10:
		sites.sm.sites.append({"transform": Transform3D(Basis.IDENTITY, Vector3.UP * 500.0 + Vector3.RIGHT * i)})
	HubPlan.state(9)["seen"] = true
	assert_eq(sites.destinations()[0]["robots"], "", "no redundant empty-crew line")
	local.workers = 1
	var row: Dictionary = sites.destinations()[0]
	assert_eq(row["site"], 9)
	assert_eq(row["robots"], "1 working")
	assert_false(row.has("locked"), "a visited town is always available for a return")
	local._card = autofree(PanelContainer.new())
	local.dismiss_title()
	assert_false(local._card.visible, "departure hides the local card with the HUD")


func test_an_older_saves_woken_base_keeps_its_bench() -> void:
	HubPlan.state(7)["woken"] = true
	assert_true(FarYard.is_built(7, "bench"), "the free field bench of an older save")
	assert_false(FarYard.is_built(7, "locker"))
	FarYard.mark_built(7, "locker")
	assert_true(FarYard.is_built(7, "bench"), "still there once the yard's own state exists")


class PadWorld extends Node3D:
	var orbit := SliceOrbit.new()
	var interactables := Interactables.new()
	var patch: Patch
	var launching := false


func test_continue_parks_only_the_saved_far_rocket_before_the_first_pad_poll() -> void:
	var world := PadWorld.new()
	add_child_autofree(world)
	world.add_child(world.interactables)
	world.add_child(world.orbit)
	world.orbit.w = world
	world.patch = Patch.new()
	world.patch.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(world.patch)
	var sites := OrbitSites.new()
	world.add_child(sites)
	sites.set_process(false)
	sites.so = world.orbit
	world.orbit.sites = sites
	sites.sm = autofree(SiteManager.new())
	sites.rocket_spot = Node3D.new()
	world.add_child(sites.rocket_spot)
	sites.hop = HubHop.new()
	world.add_child(sites.hop)
	for i: int in 2:
		var p := SitePrefab.new()
		p.position = Vector3(600.0 * i, 1800.0, 0)
		p.set_anchor("rocket_pad", Vector3.RIGHT * 9.0)
		p.is_built = true
		world.add_child(p)
		sites.sm.prefabs.append(p)
		sites.sm.sites.append({"transform": p.transform})
	world.patch.global_position = sites.sm.prefab(1).global_position
	GameState.orbit["rocket_site"] = 1
	await world.orbit._build_far_hub()
	assert_null(sites.hop.parked(), "the town alone cannot unlock a ship")
	GameState.orbit["rocket_owned"] = true
	GameState.orbit["rocket_site"] = 0
	await world.orbit._build_far_hub()
	assert_null(sites.hop.parked(), "a distant ship stays on its own pad")
	GameState.orbit["rocket_site"] = 1
	await world.orbit._build_far_hub()
	var ship := sites.hop.parked()
	assert_not_null(ship, "Continue has a ship before gameplay polls the pad")
	if ship:
		assert_eq(ship.global_transform, sites.sm.pad_xf(1))
		assert_true(ship.has_node(HubHop.SOLID_NAME))
		sites._sync_rocket()
		assert_same(sites.hop.parked(), ship)
		assert_eq(sites.hop.get_child_count(), 1, "the next poll reuses the solid ship")
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_crew_routes_follow_the_solid_ship_from_continue_to_the_next_pad() -> void:
	var world := PadWorld.new()
	add_child_autofree(world)
	world.add_child(world.interactables)
	world.add_child(world.orbit)
	world.orbit.w = world
	world.orbit.crews = OrbitCrews.new()
	world.add_child(world.orbit.crews)
	var sites := OrbitSites.new()
	world.add_child(sites)
	sites.so = world.orbit
	world.orbit.sites = sites
	sites.sm = autofree(SiteManager.new())
	sites.rocket_spot = Node3D.new()
	world.add_child(sites.rocket_spot)
	sites.hop = HubHop.new()
	world.add_child(sites.hop)
	var grid := SphereGrid.for_freq(16)
	var surface := SphereSurface.new(grid.radius_m)
	for cell: int in [100, 200]:
		var p := SitePrefab.new()
		p.transform = Transform3D(SphereGrid.frame(grid.centers[cell]), surface.ground(grid.centers[cell]))
		p.set_anchor("rocket_pad", Vector3.ZERO)
		p.is_built = true
		world.add_child(p)
		sites.sm.prefabs.append(p)
		sites.sm.sites.append({"transform": p.transform})
	GameState.orbit["rocket_owned"] = true
	sites._sync_rocket()  # The ship can be solid before OrbitCrews installs the crew.
	var ship := sites.hop.parked()
	assert_true(ship.has_node(HubHop.SOLID_NAME))
	var previous := SphereCrew.active
	var crew := SphereCrew.new()
	crew.visuals = false
	world.add_child(crew)
	world.orbit.crews.crew = crew
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	SphereCrew.active = previous
	var pad := sites.sm.pad_xf(0)
	var a := surface.up_at(pad * (Vector3.LEFT * 6.0))
	var b := surface.up_at(pad * (Vector3.RIGHT * 6.0))
	sites._sync_rocket()
	crew._refresh_swarm_obstacles(0.0)
	assert_false(crew._dry_street(a, b), "the hauler cannot cross the parked hull")
	assert_false(crew._inside_building(surface.up_at(pad * HubHop.STEP_OFF)))
	var walls := crew._walls_at(100)
	assert_false(crew._dry_street(a, b, walls), "distant deliveries avoid the same hull")
	sites._sync_rocket()
	assert_same(crew._walls_at(100), walls, "a pad poll should not rebuild the crew map")
	ship.refit(2 if ship.tier == 1 else 1)
	sites._sync_rocket()
	assert_not_same(crew._walls_at(100), walls, "a refitted solid updates the footprint")
	sites.sm.prefab(0).is_built = false
	sites._sync_rocket()
	crew._refresh_swarm_obstacles(0.0)
	assert_true(crew._dry_street(a, b), "a hidden ship leaves no invisible wall")
	sites.sm.prefab(0).is_built = true
	sites._sync_rocket()
	assert_false(crew._dry_street(a, b, crew._walls_at(100)))
	sites.hop.flying = true
	assert_same(sites.hop._take_parked(), ship)
	assert_true(crew._dry_street(a, b, crew._walls_at(100)), "boarding clears the pad before the next poll")
	sites._sync_rocket()
	crew._refresh_swarm_obstacles(0.0)
	assert_true(crew._dry_street(a, b), "a flight cannot restore the old obstacle")
	ship.name = "ParkedShip"
	GameState.orbit["rocket_site"] = 1
	sites.hop.flying = false
	sites._sync_rocket()
	crew._refresh_swarm_obstacles(0.0)
	assert_true(crew._dry_street(a, b))
	assert_true(crew._inside_building(grid.centers[200]), "the landing blocks only the new pad")


func test_boarding_after_the_map_releases_the_town_title_and_radio() -> void:
	var world := PadWorld.new()
	add_child_autofree(world)
	world.add_child(world.interactables)
	world.add_child(world.orbit)
	world.orbit.w = world
	var radio := Subtitles.new()
	world.add_child(radio)
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = world.orbit
	var town := LocalYard.new()
	town.so = world.orbit
	world.add_child(town)
	sites.purpose = town
	town._build_ui()
	town.show_title(9)
	var title := town._title
	EventBus.ui_modal_changed.emit(true)
	assert_false(title.is_visible_in_tree())
	EventBus.ui_modal_changed.emit(false)
	assert_true(title.is_visible_in_tree(), "the map closed during the arrival title")
	assert_gt(radio._hush_s, 0.0)
	# A refused checkpoint leaves the current arrival alone. In a no-save
	# session the same boarding handoff serves both another planet and Home.
	var keep := [SaveManager.enabled, SaveManager.dev_dir, CradleMode.persist]
	SaveManager.enabled = false
	SaveManager.dev_dir = ""
	CradleMode.persist = true
	assert_false(sites._begin_launch())
	assert_false(world.launching)
	assert_true(title.visible)
	assert_gt(radio._hush_s, 0.0)
	CradleMode.persist = false
	assert_true(sites._begin_launch())
	SaveManager.enabled = keep[0]
	SaveManager.dev_dir = keep[1]
	CradleMode.persist = keep[2]
	assert_true(world.launching)
	assert_false(title.visible, "the old town disappears before the first launch frame")
	assert_true(title.is_queued_for_deletion())
	assert_null(town._title)
	assert_eq(radio._hush_s, 0.0, "flight dialogue can start")


func test_ochre_landing_names_the_depot_and_world_then_fits_its_first_task() -> void:
	var town := HubPurpose.new()
	town.planet = "ochre"
	add_child_autofree(town)
	town._build_ui()
	town.show_title(0)
	var title := town.title_node()
	assert_eq((title.get_child(0) as Label).text, tr("Old Haul Depot").to_upper())
	assert_eq((title.get_child(1) as Label).text, Homeward.planet_name(Homeward.planet_index("ochre")))
	var first: Dictionary = PlanetSteps.objectives([], "ochre")[0]
	assert_eq(first.id, "ochre_depot")
	assert_string_contains(str(first.text), "Ochre")
	assert_string_contains(str(first.desc), "depot")
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.visible = true
	card.set_title(ObjectiveCard.title_of(first))
	card._why.text = Objectives.texts(first)[1]
	card._why.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	for line: Label in [card._title, card._why]:
		assert_eq(line.get_visible_line_count(), line.get_line_count(), "the objective wraps without clipping")
		assert_lte(line.size.x, ObjectiveCard.W)


class ReturnSites extends OrbitSites:
	var share := 1323.0 / 8726.0

	func planet_fraction() -> float:
		return share


func test_return_from_ochre_names_the_live_survey_then_yields_to_the_next_task() -> void:
	var radio := Subtitles.new()
	add_child_autofree(radio)
	var town := HubPurpose.new()
	add_child_autofree(town)
	town.sites = autofree(ReturnSites.new())
	town._build_ui()
	town.sites.arriving_from_orbit = true
	town.show_title(0)
	var title := town.title_node()
	assert_eq(title.get_child_count(), 2, "no second starting kit or first-orbit ceremony")
	assert_eq((title.get_child(0) as Label).text, tr("Landing Yard").to_upper())
	assert_eq((title.get_child(1) as Label).text, tr("%s · Base areas · %s%% clean") % [Homeward.planet_name(0), "15.16"])
	assert_almost_eq(radio._hush_s, HubHop.CANOPY_OPEN_S + HubHop.BOARD_S + 0.5 * HubHop.cfg("title_out_s", 0.9), 0.01)
	var hold := radio._hush_s
	town.dismiss_title()
	town.sites.arriving_from_orbit = false
	town.show_title(0)
	assert_eq((town.title_node().get_child(1) as Label).text, town.town_name(0))
	assert_gt(radio._hush_s, hold, "a local flight keeps the town title timing")


func test_return_to_ochre_shows_the_first_three_hexes() -> void:
	var town := HubPurpose.new()
	town.planet = "ochre"
	add_child_autofree(town)
	var sites: ReturnSites = autofree(ReturnSites.new())
	sites.share = 3.0 / 5499.0
	sites.arriving_from_orbit = true
	town.sites = sites
	town._build_ui()
	town.show_title(0)
	var sub := town.title_node().get_child(1) as Label
	assert_eq(sub.text, tr("%s · Base areas · %s%% clean") % [Homeward.planet_name(1), "0.055"])


func test_earned_orbit_waits_for_the_pad_and_spends_its_one_welcome_there(
		score: String = use_parameters(["on", "off", "held", "radio", "scratch"])) -> void:
	var world := PadWorld.new()
	add_child_autofree(world)
	world.add_child(world.interactables)
	world.add_child(world.orbit)
	world.orbit.sites = autofree(OrbitSites.new())
	var town := HubPurpose.new()
	town.planet = "ochre"
	world.add_child(town)
	town._build_ui()
	world.orbit.sites.purpose = town
	town.sites = world.orbit.sites
	town.sites.arriving_from_orbit = true
	var old_profile := CradleMode.profile
	var d := Homeward.planet_def(1)
	var w := {"planet": "ochre", "type": d.type, "modifiers": d.mods}
	CradleMode.profile = {"current": 0, "worlds": [w]}
	GameState.flags["arrival_crew_levels"] = {"bot_scoopie_scoop_rate": 2}
	var old_loader := [Loader.active, Loader.flight_destination, Loader.first_orbit]
	var previous := [Audio.music_enabled, Settings.music_volume, Audio._turn_wait, Audio._turn_free_s, Audio._sting_last]
	var deck := Tunes.director()
	var selection := [deck.radio, deck._scratch_waiting]
	deck.radio = Tunes.SHUFFLE if score == "radio" else ""
	deck._scratch_waiting = "sunbaked" if score == "scratch" else ""
	Audio.music_enabled = true
	Settings.music_volume = 0.0 if score == "off" else 0.8
	if score == "held":
		Audio.hush_music("orbit_test")
	deck.call("_fade_all", 0.0)  # a song from the test before would take the phrase's place
	Audio._turn_wait = {}
	Audio._turn_free_s = -100.0
	Audio._sting_last = {}
	var old_log := Audio.sound_log
	var log: Node = autofree((load("res://audio/sound_log.gd") as GDScript).new())
	log._done = true  # no report on disk
	Audio.sound_log = log
	Loader.active = true
	Loader.flight_destination = "Ochre"
	Loader.first_orbit = true
	var panel := WorldBanner.show_world(world, w)
	Loader.active = false  # a cover that left early: the card lay over the pad's title for 12 s
	town.sites.flown_in = true
	assert_null(WorldBanner.show_world(world, w), "after a flight only the pad's title")
	Loader.active = old_loader[0]
	Loader.flight_destination = old_loader[1]
	Loader.first_orbit = old_loader[2]
	assert_null(panel, "no second panel over the ship on approach")
	assert_null(town.title_node())
	assert_false(log._stats.has("chime"), "no chime beneath the loader")
	assert_true(Audio._turn_wait.is_empty(), "the six-town phrase waits for the pad")
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = true
	town.show_title(0, true)  # the same pad signal even when the whole approach was skipped
	var title := town.title_node()
	var mark := title.get_child(0)
	assert_eq(mark.get("restored"), false, "the gold six-town flight mark")
	assert_eq(mark.get("_seconds"), 1.8, "reduced motion shows it complete from frame one")
	assert_eq((title.get_child(1) as Label).text, tr("Old Haul Depot").to_upper())
	assert_string_contains((title.get_child(2) as Label).text, WorldGen.describe(w))
	assert_eq(WorldBanner.kit_text(1, true), "", "nothing is given at a landing, so nothing is said about it")
	assert_eq((title.get_child(3) as Label).text, WorldBanner.crew_text())
	assert_eq(Audio._turn_wait.get("sting", ""), "wake" if score == "on" else "")
	Audio._turn_wait = {}
	town.dismiss_title()
	town.sites.arriving_from_orbit = false
	town.show_title(0)
	assert_eq(town.title_node().get_child_count(), 2, "a return only names the pad and planet")
	assert_true(Audio._turn_wait.is_empty(), "a revisit does not replay the phrase")
	var chime: Dictionary = log._stats.get("chime", {})
	assert_eq(int(chime.get("n", 0)) + int(chime.get("drops", 0)), 0 if score == "on" else 1, "one cue per landing")
	deck.radio = selection[0]
	deck._scratch_waiting = selection[1]
	Audio.unhush_music("orbit_test")
	Audio.music_enabled = previous[0]
	Settings.music_volume = previous[1]
	Audio._turn_wait = previous[2]
	Audio._turn_free_s = previous[3]
	Audio._sting_last = previous[4]
	Audio.sound_log = old_log
	Settings.reduced_motion = reduced
	CradleMode.profile = old_profile


func test_unlocked_planet_memos_retain_the_full_briefing() -> void:
	for k: int in range(1, Homeward.planets().size()):
		var d := Homeward.planet_def(k)
		var notes := WorldBanner.planet_notes(k)
		assert_string_contains(notes, WorldBanner.kit_text(k))
		assert_string_contains(notes, tr(str(WorldGen.world_type(d.type).desc)))
		for id: String in d.mods:
			assert_string_contains(notes, tr(str(WorldGen.modifier(id).desc)))


func test_covered_approach_sets_out_only_the_saved_yard_once() -> void:
	var world := PadWorld.new()
	add_child_autofree(world)
	world.add_child(world.interactables)
	world.add_child(world.orbit)
	world.orbit.w = world
	var sites := OrbitSites.new()
	world.add_child(sites)
	world.orbit.sites = sites
	sites.so = world.orbit
	sites.hop = HubHop.new()
	world.add_child(sites.hop)
	sites.hop.flying = true
	sites.sm = SiteManager.new()
	world.add_child(sites.sm)
	sites.sm.prefabs.resize(11)
	sites.sm.sites.resize(11)
	for i: int in [0, 2, 7, 8, 9, 10]:
		var p := SitePrefab.new()
		world.add_child(p)
		p.is_built = i != 2
		p.position = Vector3(i * 100.0, 1800.0, 0)
		sites.sm.prefabs[i] = p
		sites.sm.sites[i] = {"transform": p.transform}
	var yard := FarYard.attach(sites)
	watch_signals(yard)
	HubPlan.state(8)["woken"] = true  # legacy save without a yard dictionary
	FarYard.mark_built(9, "bench")
	GameState.orbit.erase(FarYard.BINS_KEPT)  # both saved before the player built the bins
	FarYard._keep_old_bins()
	GameState.orbit = {"schema": 1}.merged(SliceOrbit.kept_keys(GameState.orbit))
	var saved := GameState.orbit.duplicate(true)
	yard.set_process(false)
	await sites.hop._prepare_pad(sites.sm, 7, 0)
	assert_null(yard.depot(7), "no equipment in a disabled yard")
	yard.set_process(true)
	for i: int in [0, 2, 7, 8, 9, 10]:
		await sites.hop._prepare_pad(sites.sm, i, 0)
	for i: int in [0, 2, 10]:
		assert_null(yard.depot(i), "no bonus yard at home, a missing pad or a town without a plan")
	assert_null(yard.depot(7), "nothing stands at a fresh far base")
	assert_true(yard.bin_waits(7), "its bin is a marked spot")
	assert_false(yard._bays[7].visible, "no lit bay either")
	assert_true(yard.spot_point(7, FarYard.BIN) is Vector3)
	for i: int in [8, 9]:
		assert_not_null(yard.depot(i), "a base from an older save keeps its bin")
	for id: String in FarYard.ORDER:
		assert_false(yard._models["7:" + id].visible, "the first approach gives no free " + id)
		assert_eq(yard._models["9:" + id].visible, id == "bench", "Continue restores the paid bench only")
	assert_true(yard._models["8:bench"].visible, "an older awakened town keeps its bench")
	var depot := yard.depot(9)
	var count := world.interactables.count()
	yard.planet = "ochre"
	sites.sm.prefab(2).is_built = true
	sites.sm.probed[2] = true
	await sites.hop._prepare_pad(sites.sm, 2, 0)
	assert_null(yard.depot(2), "a prefab landing still waits for the walk-in layout")
	yard.planet = "verdance"
	sites.hop.flying = false
	yard.prepare_landing(9)
	assert_eq(yard.depot(9), depot, "the walk-in poll keeps the prepared yard")
	assert_eq(world.interactables.count(), count, "no duplicate controls")
	assert_signal_not_emitted(yard, "built")
	assert_eq(GameState.orbit, saved, "the reveal neither wakes a town nor buys equipment")
	var wallet: float = GameState.get_currency("cubes").to_float()
	assert_true(yard.build(7, FarYard.BIN), "the bin goes up with any wallet")
	assert_eq(GameState.get_currency("cubes").to_float(), wallet, "for free")
	assert_not_null(yard.depot(7))
	assert_true(yard._bays[7].visible)
	assert_false(yard.build(7, FarYard.BIN), "once")
	assert_true(HubPlan.peek(7)["yard"][FarYard.BIN], "kept in the orbit save")


func test_a_far_pad_keeps_junk_off_itself_only() -> void:
	var ko := YardKeepOut.new()
	ko.radius = 1800.0
	ko.xf_inv = Transform3D(Basis(), Vector3(0, -1800.0, 0)).affine_inverse()
	var dir := Vector3(1, 0.4, 0.2).normalized()
	var xf := Transform3D(SphereGrid.frame(dir), dir * 1800.0)
	ko.add_pad(4, xf)
	var at := func(x: float, z: float) -> Vector3: return (xf * Vector3(x, 0, z)).normalized()
	assert_true(ko.blocks(at.call(0.0, 0.0)), "the pad's middle")
	assert_true(ko.blocks(at.call(9.5, -9.5)), "its corner")
	assert_false(ko.blocks(at.call(12.0, 0.0)), "junk lies 1.5 m off the pad's edge")
	assert_false(ko.in_building(at.call(0.0, 0.0)), "Lumi walks on the pad")
	assert_false(ko.blocks(-dir), "nor on the far side of the planet")


func test_the_ship_flies_nose_first() -> void:
	var up := Vector3(0.2, 1.0, 0.1).normalized()
	for fwd: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-0.6, 0.3, 0.7)]:
		var b: Basis = HubHop.nose_along(fwd, up)
		var flat: Vector3 = (fwd - up * fwd.dot(up)).normalized()
		assert_gt(b.z.dot(flat), 0.99, "the nose (+Z) leads along %s" % str(fwd))
		assert_gt(b.y.dot(up), 0.99, "the right way up")
		assert_almost_eq(b.determinant(), 1.0, 0.001, "not mirrored")


# --- The Sled Post of a far base -------------------------------------------------------------------

const SLED_POST: String = "sled_post"


func _own_sled(level: int) -> void:
	HoverSled.register_upgrade()
	GameState.upgrades[HoverSled.UPGRADE_ID] = level


## The far yards of `bases` on Verdance, laid out as on landing there.
func _yards(bases: Array[int]) -> FarYard:
	var world := PadWorld.new()
	add_child_autofree(world)
	world.add_child(world.interactables)
	world.add_child(world.orbit)
	world.orbit.w = world
	var sites := OrbitSites.new()
	world.add_child(sites)
	sites.set_process(false)
	world.orbit.sites = sites
	sites.so = world.orbit
	sites.hop = HubHop.new()
	world.add_child(sites.hop)
	sites.sm = SiteManager.new()
	world.add_child(sites.sm)
	sites.sm.prefabs.resize(11)
	sites.sm.sites.resize(11)
	for i: int in bases:
		var p := SitePrefab.new()
		world.add_child(p)
		p.is_built = true
		p.position = Vector3(i * 100.0, 1800.0, 0)
		sites.sm.prefabs[i] = p
		sites.sm.sites[i] = {"transform": p.transform}
	var yard := FarYard.attach(sites)
	yard.set_process(false)
	for i: int in bases:
		yard.prepare_landing(i)
	return yard


func test_a_far_sled_post_needs_a_sled_and_is_paid_for_once() -> void:
	assert_true(FarYard.ORDER.has(SLED_POST), "every far base has a spot for one")
	var price := FarYard.cost("verdance", SLED_POST)
	assert_eq(price, YardBuilds.def(SLED_POST).get("cost"), "it costs what the home yard's does")
	var yard: FarYard = autofree(FarYard.new())
	yard.planet = "verdance"
	yard.so = autofree(SliceOrbit.new())
	var cubes := float(price.get("cubes", 0)) + 7.0
	var parts := float(price.get("parts", 0)) + 3.0
	GameState.currencies = {"cubes": BigNum.from_float(cubes), "parts": BigNum.from_float(parts)}
	_own_sled(0)
	assert_false(yard.build(9, SLED_POST), "nothing to call yet")
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "no charge")
	assert_false(FarYard.is_built(9, SLED_POST))
	_own_sled(1)
	assert_true(yard.build(9, SLED_POST), "level 1 bases have it: no wake needed")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 7.0, 0.001)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 3.0, 0.001)
	assert_false(yard.build(9, SLED_POST), "once")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 7.0, 0.001)
	assert_false(yard.build(7, SLED_POST), "another base's is paid for too")
	assert_false(FarYard.is_built(7, SLED_POST))
	assert_false(YardBuilds.built(SLED_POST), "nor does the home yard get one")


## The parked sled takes E within 3.0 m and the spot reaches 2.2 m: whoever rode up to the spot got off, on, off.
func test_a_player_who_rides_up_to_the_spot_buys_the_sled_post() -> void:
	_own_sled(1)
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	for stop: Vector3 in [Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(-1.5, 0, 0.5)]:  # he gets off 1.6 m to the right
		GameState.orbit = {"schema": 1}
		GameState.currencies = {"cubes": BigNum.from_float(5000.0), "parts": BigNum.from_float(500.0)}
		var yard := _yards([9])
		var at: Variant = yard.spot_point(9, SLED_POST)
		if at == null:
			fail_test("base 9 has no spot for a Sled Post")
			return
		var w: Node = yard.so.w
		var ia := w.get("interactables") as Interactables
		var p := Patch.new()
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.sphere_motor = SphereMotor.new()
		p.world = w
		w.add_child(p)
		for still: Callable in [p.set_process, p.set_physics_process, p.set_process_unhandled_input]:
			still.call(false)
		p.process_mode = Node.PROCESS_MODE_INHERIT  # switched off he sits in the rocket (HoverSled.takes_e)
		var s := HoverSled.new()
		s.lumi = p
		w.add_child(s)
		p.global_position = (at as Vector3) + stop
		s.mount()
		s._unhandled_input(press)
		assert_false(s.mounted, "the first E gets him off")
		assert_lt(s.global_position.distance_to(p.global_position), HoverSled.REACH, "with the sled still in reach")
		assert_eq(s.prompt(), "", "stopped at %s: the screen does not offer the ride" % str(stop))
		assert_string_contains(ia.prompt(p.global_position), FarYard.title(SLED_POST))
		s._unhandled_input(press)
		assert_false(s.mounted, "the second E is the spot's")
		if s.mounted:
			continue
		assert_true(ia.try_use(p.global_position))
		assert_true(FarYard.is_built(9, SLED_POST), "and buys the post")
		assert_true(s.takes_e(), "once it stands, the sled has E again")


## A workbench lists the start yard's builds wherever it stands: a far base's sold the start yard's Sled
## Post while the marked spot beside the player stayed empty.
func test_a_far_workbench_leaves_the_sled_post_to_its_marked_spot() -> void:
	var was: Dictionary = GameState.world
	GameState.world = {"hub_level": 2}
	GameState.flags["bench_tier"] = 1
	Camp.set_bench_ok(true)
	GameState.flags[SledPost.FLAG] = true
	GameState.currencies = {"cubes": BigNum.from_float(5000.0), "parts": BigNum.from_float(500.0)}
	_own_sled(1)
	var yard := _yards([9])
	var w: Node = yard.so.w
	yard.so.hub_frame = autofree(HubFrame.new())
	var rows := func() -> Array: return BenchLists._base(w).map(func(r: Dictionary) -> String: return str(r["id"]))
	yard.so.hub_frame.hub = 0
	assert_has(rows.call(), SLED_POST, "the start yard's workbench has its own")
	yard.so.hub_frame.hub = 9
	assert_eq(yard.site(), 9)
	assert_does_not_have(rows.call(), SLED_POST, "base 9's leaves it to the marked spot there")
	var cubes := GameState.get_currency("cubes").to_float()
	assert_false(HubBuilds.build(w, SLED_POST))
	assert_false(YardBuilds.built(SLED_POST), "nothing goes up in the start yard")
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "no charge")
	for id: String in ["locker", "bot_bay"]:
		assert_true(HubBuilds.available(w).any(func(e: Dictionary) -> bool: return e["id"] == id), "the start yard's %s stays on the list" % id)
	yard.so.hub_frame.hub = 0
	assert_true(HubBuilds.build(w, SLED_POST), "at home it is still for sale")
	GameState.world = was


func test_a_far_sled_post_is_saved_and_an_older_save_has_none() -> void:
	_own_sled(1)
	GameState.orbit = {"schema": 1, "hub_plan": {"9": {"seen": true, "woken": true, "yard": {"bench": true, "bin": true}}, "7": {"woken": true}}}
	var yard := _yards([7, 9])
	for i: int in [7, 9]:
		assert_false(FarYard.is_built(i, SLED_POST), "a save from before it: nothing for free at base %d" % i)
		assert_not_null(yard.spot_node(i, SLED_POST), "but its spot is marked")
	assert_true(yard.build(9, SLED_POST, true))
	GameState.orbit = {"schema": 1}.merged(JSON.parse_string(JSON.stringify(SliceOrbit.kept_keys(GameState.orbit))))
	var again := _yards([7, 9])
	assert_true(FarYard.is_built(9, SLED_POST))
	var posts: Array = [7, 9].map(func(i: int) -> Node3D: return again._models.get("%d:%s" % [i, SLED_POST]) as Node3D)
	if posts.has(null):
		fail_test("no Sled Post was made")
		return
	assert_true(posts[1].visible, "Continue puts it back up")
	assert_false(posts[0].visible, "only where it was built")


## The home yard's build event names only the build: every far post would have shown with it.
func test_a_far_sled_post_stands_only_once_its_own_base_has_bought_it() -> void:
	_own_sled(0)
	var yard := _yards([7, 9])
	var post := yard._models.get("9:" + SLED_POST) as Node3D
	var other := yard._models.get("7:" + SLED_POST) as Node3D
	var mark := yard.spot_node(9, SLED_POST) as BuildSpot
	if post == null or other == null or mark == null:
		fail_test("base 9 has no spot for a Sled Post")
		return
	var solid := post.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var ia := yard.so.w.get("interactables") as Interactables
	var at: Vector3 = yard.spot_point(9, SLED_POST)
	assert_false(post.visible, "nothing stands after a landing")
	assert_true(solid.disabled)
	assert_false(mark.visible, "no sled: no marked spot either")
	assert_true(ia.nearest(at).is_empty(), "and no E there")
	_own_sled(1)
	mark._refresh()
	assert_true(mark.visible, "a sled bought: the spot is marked")
	assert_string_contains(ia.prompt(at), FarYard.title(SLED_POST))
	YardBuilds.events.built.emit(SLED_POST)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(post.visible or other.visible, "the home yard's Sled Post puts none up out here")
	assert_true(solid.disabled)
	assert_true(yard.build(9, SLED_POST, true))
	await get_tree().process_frame
	assert_true(post.visible)
	assert_false(solid.disabled, "and it is solid")
	assert_false(other.visible, "base 7 has its own to buy")
	assert_true(ia._items.any(func(e: Dictionary) -> bool: return e["node"] == post), "E at the post is the post's")
	assert_ne(ia.nearest(at).get("node"), mark, "and no longer the spot's (the post itself says nothing without a sled to call)")


func test_a_far_sled_post_stands_as_at_home_clear_of_the_other_machines() -> void:
	var sp: Array = FarYard.SPOTS.get(SLED_POST, [])
	if sp.is_empty():
		fail_test("no spot for a Sled Post")
		return
	var pad := Vector3(0, 0, -6.5)  # VerdanceSite.anchors() "rocket_pad"
	assert_almost_eq(sp[0] as Vector3, pad + SledPost.POST, Vector3.ONE * 0.01, "the same place by the rocket as the home yard's")
	var ground := func(at: Vector3, size: Vector2) -> Rect2: return Rect2(Vector2(at.x, at.z) - size * 0.5, size)
	var post: Rect2 = ground.call(sp[0], sp[2])
	var sled: Rect2 = ground.call(pad + SledPost.PARK, Vector2(1.8, 1.8))
	assert_true(Rect2(-10.5, -10.5, 21.0, 21.0).encloses(post), "on the pad")
	var taken: Dictionary = {"rocket": ground.call(pad, FarYard.ROCKET_SIZE), "scale": ground.call(FarYard.DEPOT_AT, Vector2(3.4, 3.4)), "bin": ground.call(FarYard.BIN_AT, Vector2(1.7, 1.7))}
	for id: String in FarYard.ORDER:
		if id != SLED_POST:
			var o: Array = FarYard.SPOTS[id]
			var size: Vector2 = o[2]
			taken[id] = ground.call(o[0], Vector2(size.y, size.x) if absf(sin(float(o[1]))) > 0.5 else size)
	for nm: String in taken:
		assert_false(post.grow(SiteReach.LANE_M).intersects(taken[nm]), "room to walk between it and the %s" % nm)
		assert_false(sled.intersects(taken[nm]), "the called sled does not land in the %s" % nm)


func test_a_prefab_yard_without_room_has_no_sled_post() -> void:
	var a: Array = _anchors()
	var open: Array = _grid([])
	var lay: Dictionary = await FarYard.pick_spots(a[0], a[1], a[2], [], open[0], open[1], 12.0)
	assert_true(lay.has(SLED_POST))
	var shut: Array = _grid([[-61.0, -61.0, 61.0, 61.0]])
	lay = await FarYard.pick_spots(a[0], a[1], a[2], [], shut[0], shut[1], 12.0)
	assert_false(lay.has(SLED_POST), "none rather than one inside a wall")
	assert_true((lay["far"] as PackedStringArray).has(SLED_POST + "(no room)"), "and the log says so")
	assert_true(lay.has("bot_bay"), "the machines a base needs stay on their anchors")


class GivenWalk extends SiteReach.LandingWalk:
	func grid_for(_p: SitePrefab, _ground: SphereTerrain) -> Dictionary:
		return grid


## A prefab base's buildings change with its level, and its yard is laid out again on every load. Without
## room by the rules a paid post goes where Lumi can still walk to it: it was put beside the rocket unseen.
func test_a_paid_sled_post_stays_when_a_later_level_leaves_no_room() -> void:
	HubPlan.active_planet = "ochre"
	_own_sled(1)
	var sg := SphereGrid.new()
	sg.radius_m = 3681.0
	var terrain := SphereTerrain.new(sg)
	terrain.set_noise(0.0, 1.0, 0.0, 1.0)
	var up := Vector3(0.3, 0.8, 0.2).normalized()
	var shut: Array = _grid([[-61.0, -61.0, 61.0, 61.0]])
	# Open only beside the rocket, on its far side: a post fits there, a walking lane round it does not.
	var strip: Array = _grid([[-62.0, -62.0, -6.1, 62.0], [-3.4, -62.0, 62.0, 62.0], [-62.0, -62.0, 62.0, -9.1], [-62.0, -5.9, 62.0, 62.0]])
	for k: int in 3:
		var paid: bool = k > 0
		var ground: Array = shut if k == 1 else strip
		GameState.orbit = {"schema": 1}
		if paid:
			FarYard.mark_built(1, SLED_POST)
		var yard := _yards([])
		yard.planet = "ochre"
		yard.so.globe = autofree(OrbitPlanet.new())
		yard.so.globe.terrain = terrain
		var p := SitePrefab.new()
		yard.so.w.add_child(p)
		p.global_transform = Transform3D(SphereGrid.frame(up), up * terrain.R)
		p.build()
		yard.sm.prefabs[1] = p
		yard.sm.sites[1] = {"transform": p.global_transform}
		yard.sm.probed[1] = true
		var walk := GivenWalk.new()
		walk.grid = {"state": ground[0], "n": ground[1]}
		yard.prepare_landing(1, walk)
		for f: int in 120:
			if yard._models.has("1:bench") and yard._e.has("1:bot_bay"):
				break
			await get_tree().process_frame
		await get_tree().process_frame
		assert_not_null(yard._models.get("1:bench"), "the yard is laid out")
		var post := yard._models.get("1:" + SLED_POST) as Node3D
		if not paid:
			assert_null(post, "no room and none bought: no spot for one")
		elif post == null:
			fail_test("the Sled Post that was paid for is gone")
		else:
			assert_true(post.visible, "the one that was paid for still stands")
			var at: Vector3 = p.to_local(post.global_position)
			var pad: Vector3 = p.anchor_local("rocket_pad").origin
			if ground == shut:
				assert_lt(Vector2(at.x - pad.x - SledPost.POST.x, at.z - pad.z - SledPost.POST.z).length(), 0.05, "nowhere to walk at all: by the rocket")
				continue
			assert_true(_free_under(ground[0], ground[1], at, FarYard.spot_r(SLED_POST)), "on ground Lumi can walk to (%s)" % str(at.snapped(Vector3.ONE * 0.1)))
			assert_true(_free_under(ground[0], ground[1], p.to_local(yard.spot_point(1, SLED_POST)), 0.0), "its E point too")
			assert_gte(Vector2(at.x - pad.x, at.z - pad.z).length(), FarYard.ROCKET_R + FarYard.spot_r(SLED_POST) - 0.01, "off the rocket")


## What `p` draws inside `box` (site-local), by mesh. Kit clutter has no collider: only its faces show it.
static func drawn_in(p: Node3D, box: AABB) -> PackedStringArray:
	var out: PackedStringArray = []
	var inv: Transform3D = p.global_transform.affine_inverse()
	for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = inv * mi.global_transform
		if not (xf * mi.mesh.get_aabb()).intersects(box):
			continue
		for v: Vector3 in mi.mesh.get_faces():
			if box.has_point(xf * v):
				out.append("%s at %s" % [mi.name, str((xf * v).snapped(Vector3.ONE * 0.1))])
				break
	return out


## The site-local box over spot `id` of a Verdance yard, from above the pad's paint and kerbs.
static func spot_box(id: String) -> AABB:
	var sp: Array = FarYard.SPOTS[id]
	var size: Vector2 = sp[2]
	if absf(sin(float(sp[1]))) > 0.5:
		size = Vector2(size.y, size.x)
	return AABB((sp[0] as Vector3) + Vector3(-size.x * 0.5, 0.2, -size.y * 0.5), Vector3(size.x, 2.0, size.y))


## A stack of crates lay across the edge of the Sled Post's spot at levels 1 to 3 of every Verdance base.
func test_nothing_is_drawn_on_the_sled_posts_spot() -> void:
	var up := Vector3(0.3, 0.8, 0.2).normalized()
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "hub_index": 9, "transform": Transform3D(SphereGrid.frame(up), up * 3681.0)}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	assert_gt(drawn_in(p, AABB(Vector3(-11.7, 0.2, -9.7), Vector3(3, 2, 3))).size(), 0, "the crates that are left are found this way")
	for level: int in [1, 3, 5]:
		if level > 1:
			p.set_state(level, 1.0)
			if not p.is_built:
				await p.rebuilt
		assert_eq(", ".join(drawn_in(p, spot_box(SLED_POST))), "", "level %d" % level)


# --- Prefab planets (Ochre, Tidewell, Rime, Anvil): the yard from the prefab's anchors ----------

## SiteReach.audit's walk grid, all reached (3) but the boxes given ([x0, z0, x1, z1], site-local m).
func _grid(blocked: Array) -> Array:
	var n: int = int(SiteReach.HALF_M * 2.0 / SiteReach.STEP) + 1
	var st := PackedByteArray()
	st.resize(n * n)
	st.fill(3)
	for b: Array in blocked:
		for iz: int in n:
			for ix: int in n:
				var x: float = ix * SiteReach.STEP - SiteReach.HALF_M
				var z: float = iz * SiteReach.STEP - SiteReach.HALF_M
				if x >= float(b[0]) and x <= float(b[2]) and z >= float(b[1]) and z <= float(b[3]):
					st[iz * n + ix] = 2
	return [st, n]


## SitePrefab's default anchors for a 12 m clear core.
func _anchors() -> Array:
	var r: float = 12.0
	return [Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(r * 0.5, 0, r * 0.3)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-r * 0.5, 0, r * 0.3)),
		Transform3D(Basis(), Vector3(0, 0, -r * 0.65))]


func _free_under(st: PackedByteArray, n: int, c: Vector3, rad: float) -> bool:
	var at := func(l: Vector3) -> bool:
		var ix: int = int(round((l.x + SiteReach.HALF_M) / SiteReach.STEP))
		var iz: int = int(round((l.z + SiteReach.HALF_M) / SiteReach.STEP))
		return st[iz * n + ix] == 3
	return SiteReach._all_reach(at, c, rad)


func _check_layout(lay: Dictionary, st: PackedByteArray, n: int, core: float, pad: Vector3) -> void:
	var ids: Array[String] = ["depot", "bin", "bench", "locker", "bot_bay", SLED_POST]
	assert_true(lay.has(SLED_POST), "room for a Sled Post")
	if not lay.has(SLED_POST):
		return
	for a: int in ids.size():
		var pa: Vector3 = (lay[ids[a]] as Transform3D).origin
		assert_lte(Vector2(pa.x, pa.z).length(), core + 0.01, "%s inside the clear core" % ids[a])
		assert_true(_free_under(st, n, pa, FarYard.spot_r(ids[a])), "%s stands on open, reachable ground" % ids[a])
		assert_gte(Vector2(pa.x - pad.x, pa.z - pad.z).length(), FarYard.ROCKET_R + FarYard.spot_r(ids[a]), "%s off the rocket" % ids[a])
		if FarYard.SPOTS.has(ids[a]):
			var e: Vector3 = (lay[ids[a]] as Transform3D) * Vector3(0, 0, ((FarYard.SPOTS[ids[a]] as Array)[2] as Vector2).y * 0.5 + 0.9)
			assert_true(_free_under(st, n, e, 0.0), "%s's E point on open ground" % ids[a])
		for b: int in range(a + 1, ids.size()):
			if ids[a] == "depot" and ids[b] == "bin":
				continue  # the bin is the depot's own
			var pb: Vector3 = (lay[ids[b]] as Transform3D).origin
			assert_gte(Vector2(pa.x - pb.x, pa.z - pb.z).length(), FarYard.spot_r(ids[a]) + FarYard.spot_r(ids[b]) + SiteReach.LANE_M - 0.01,
				"a walking lane between %s and %s" % [ids[a], ids[b]])
	assert_eq((lay["far"] as PackedStringArray).size(), 0, "all of it inside the core (%s)" % str(lay["far"]))


func test_a_prefab_yard_on_open_ground_keeps_to_the_anchors() -> void:
	var g: Array = _grid([])
	var a: Array = _anchors()
	var lay: Dictionary = await FarYard.pick_spots(a[0], a[1], a[2], [[Vector3(0, 0, 8.4), 0.5]], g[0], g[1], 12.0)
	_check_layout(lay, g[0], g[1], 12.0, (a[2] as Transform3D).origin)
	assert_eq(lay["depot"], a[0], "the bin bay on the depot anchor")
	assert_eq(lay["bench"], a[1], "the workbench's spot on the bench anchor")
	assert_eq((lay["moved"] as PackedStringArray).size(), 0)


## The sled takes E within 3.0 m: parked 1.5 m from where Lumi stands at another machine, it had that machine's E.
func test_the_called_sled_parks_out_of_reach_of_the_other_machines_e() -> void:
	var g: Array = _grid([])
	var pad: Transform3D = _anchors()[2]
	# The workbench near the rocket, on the side of the Sled Post; the depot across the yard.
	var bench := Transform3D(Basis(Vector3.UP, deg_to_rad(330.0)), Vector3(4.0, 0, -6.93))
	var lay: Dictionary = await FarYard.pick_spots(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 8.0)), bench, pad, [], g[0], g[1], 12.0)
	if not lay.has(SLED_POST):
		fail_test("open ground all round, and no Sled Post")
		return
	var park: Vector3 = (lay[SLED_POST] as Transform3D) * (SledPost.PARK - SledPost.POST)
	for id: String in ["bench", "locker", "bot_bay"]:
		var e: Vector3 = (lay[id] as Transform3D) * Vector3(0, 0, ((FarYard.SPOTS[id] as Array)[2] as Vector2).y * 0.5 + 0.9)
		assert_gt(Vector2(e.x - park.x, e.z - park.z).length(), HoverSled.REACH, "E at the %s is not the parked sled's" % id)
	assert_eq((lay["far"] as PackedStringArray).size(), 0, "and all of it inside the core")


func test_a_prefab_yard_moves_out_of_buildings_and_stays_in_the_core() -> void:
	# A building over the depot anchor and another where the Locker would go beside the bench.
	var g: Array = _grid([[3.0, 0.5, 10.0, 7.0], [-10.0, -3.0, -3.5, 1.0]])
	var a: Array = _anchors()
	var lay: Dictionary = await FarYard.pick_spots(a[0], a[1], a[2], [[Vector3(0, 0, 8.4), 0.5]], g[0], g[1], 12.0)
	_check_layout(lay, g[0], g[1], 12.0, (a[2] as Transform3D).origin)
	assert_true((lay["moved"] as PackedStringArray).has("depot"), "the depot left the building")
	assert_eq(lay["bench"], a[1], "the bench anchor was open: it stays")


func test_a_prefab_yard_with_no_room_in_the_core_says_so() -> void:
	var g: Array = _grid([[-12.5, -12.5, 12.5, 12.5]])
	var a: Array = _anchors()
	var lay: Dictionary = await FarYard.pick_spots(a[0], a[1], a[2], [], g[0], g[1], 12.0)
	assert_gt((lay["far"] as PackedStringArray).size(), 0, "a cramped core is reported, not hidden")
	for id: String in ["depot", "bench", "locker", "bot_bay", SLED_POST]:
		if not lay.has(id):
			fail_test("%s has no place" % id)
			continue
		var o: Vector3 = (lay[id] as Transform3D).origin
		if not (lay["far"] as PackedStringArray).has(id + "(no room)"):
			assert_true(_free_under(g[0], g[1], o, FarYard.spot_r(id)), "%s past the core still on open ground" % id)


func test_hop_uses_the_built_pad_height_and_never_steps_at_transition() -> void:
	var pad := 2.7
	var hover := 15.0
	var approach := 0.64
	var cruise := 45.0
	assert_almost_eq(HubHop.flight_height(0.0, true, approach, pad, hover, 10.0, cruise), pad, 0.001)
	assert_almost_eq(HubHop.flight_height(1.0, false, approach, pad, hover, 10.0, cruise), pad, 0.001)
	for outbound: bool in [true, false]:
		var turn := HubHop.RISE_K if outbound else approach
		for offset: float in [-0.001, 0.0, 0.001]:
			assert_almost_eq(HubHop.flight_height(turn + offset, outbound, approach, pad, hover, 10.0, cruise), hover, 0.01)
		assert_gte(HubHop.flight_height(0.45, outbound, approach, pad, hover, 53.0, cruise), 53.0)


func test_failed_climb_carries_the_bad_wing_and_heading_through_the_cut() -> void:
	var land := 0.68
	assert_true(HubHop.diversion_motion(HubHop.RISE_K, true, land).is_zero_approx())
	var top := HubHop.diversion_motion(0.55, true, land)
	var drop := HubHop.diversion_motion(0.65, true, land)
	assert_gt(top.x, 25.0)
	assert_lt(drop.x, top.x)
	assert_gt(drop.y, 0.2, "nose down after losing lift")
	assert_lt(drop.z, -0.25, "the weak right fan drops that wing")
	assert_true(HubHop.diversion_motion(1.0, true, land).is_equal_approx(HubHop.diversion_motion(0.0, false, land)))
	var hit := HubHop.diversion_motion(1.0, false, land)
	assert_true(hit.is_equal_approx(HubHop.CONTACT), "it meets the pad still out of true")
	assert_lt(hit.z, -0.15, "on the bad wing")
	for outbound: bool in [true, false]:
		var last := 0.0
		var peak := 0.0
		for i: int in range(151):
			var k := i / 150.0
			var pose := HubHop.diversion_motion(k, outbound, land)
			var angle := HubHop.diversion_view(k, outbound, land)
			peak = maxf(peak, angle)
			assert_lt(absf(last - angle), 0.04, "continuous camera turn")
			assert_gt(cos(pose.y), 0.90, "the nose still leads")
			last = angle
		assert_gt(peak, 0.5, "see the damaged side")
		assert_almost_eq(last, 0.0, 0.001, "return to centre at the cut and pad")


func test_repaired_shuttle_climbs_through_the_old_failure_and_flares_before_touchdown() -> void:
	var land := 0.68
	assert_true(HubHop.orbital_motion(HubHop.RISE_K, true, land).is_zero_approx())
	assert_true(HubHop.orbital_motion(1.0, false, land).is_zero_approx())
	var last_out := 0.0
	var last_in := HubHop.ORBIT_CLIMB_M
	for i: int in range(21):
		var k := i / 20.0
		var climb := HubHop.orbital_motion(k, true, land)
		var descent := HubHop.orbital_motion(k, false, land)
		assert_gte(climb.x, last_out)
		assert_lte(descent.x, last_in)
		assert_gt(cos(climb.y), 0.9, "the nose leads")
		last_out = climb.x
		last_in = descent.x
	assert_almost_eq(last_out, HubHop.orbital_motion(0.0, false, land).x, 0.001)
	assert_gt(last_out, HubHop.cruise_alt(), "well above a short hop")
	assert_lt(HubHop.orbital_motion(0.66, true, land).y, 0.0, "the repaired ship keeps climbing")
	assert_lt(HubHop.orbital_motion(land, false, land).y, 0.0, "flare")


func test_orbit_lights_the_earned_thrusters_where_the_gantry_climb_failed() -> void:
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = false
	var hop := HubHop.new()
	add_child_autofree(hop)
	var ship := ShipModel.new()
	hop.add_child(ship)
	hop.ship = ship
	ship.set_look(5, PackedStringArray(["thrusters", "fuel"]), ShipModel.COND_SOUND)
	assert_eq(ship._boosters.size(), 4, "Mk V and the pair fitted at Stack Works")
	assert_eq(ship._main_jets.size(), 1, "the other half of the main pair")
	hop._forward_burn(HubHop.FAN_FAIL - 0.01, true, 0.68, true)
	ship._process(0.016)
	assert_gt(ship.plume.power, 0.9)
	assert_eq(ship._main_jets[0].power, ship.plume.power)
	assert_false(hop._cues.has("mains"))
	for jet: RocketPlume in ship._boosters:
		assert_eq(jet.power, 0.0)
	hop._forward_burn(HubHop.FAN_FAIL + 0.045, true, 0.68, true)
	ship._process(0.016)
	assert_true(hop._cues.has("mains"))
	for jet: RocketPlume in ship._boosters:
		assert_almost_eq(jet.power, 0.5, 0.01)
	hop._forward_burn(0.62, true, 0.68, true)
	ship._process(0.016)
	for jet: RocketPlume in ship._boosters:
		assert_eq(jet.power, 1.0)
		assert_gt(jet.scale.y, 1.4)
	hop._skipped = true
	hop._touch_down(Transform3D.IDENTITY, true)
	ship._process(0.016)
	for jet: RocketPlume in ship._boosters:
		assert_eq(jet.power, 0.0, "a skipped departure can park again after a cancelled handoff")
		assert_true(jet.scale.is_equal_approx(Vector3.ONE))
	hop._skipped = false
	for mode: String in ["hop", "arrival", "reduced"]:
		Settings.reduced_motion = mode == "reduced"
		hop._forward_burn(0.41, mode != "arrival", 0.68, mode != "hop")
		ship._process(0.016)
		assert_gt(ship.plume.power, 0.0)
		for jet: RocketPlume in ship._boosters:
			assert_eq(jet.power, ship.plume.power, "%s keeps a single burn" % mode)
			assert_true(jet.scale.is_equal_approx(Vector3.ONE))
	Settings.reduced_motion = reduced


func test_the_crash_comes_in_low_hits_with_way_on_and_stops_on_the_exact_pad() -> void:
	var span := 260.0
	var leg_t := 4.2
	var speed := 2.0 * HubHop.SKID_M / HubHop.IMPACT_S
	assert_almost_eq(HubHop.crash_run(0.0, span, HubHop.SKID_M, leg_t), 0.0, 0.0001)
	var end := HubHop.crash_run(1.0, span, HubHop.SKID_M, leg_t)
	assert_almost_eq((1.0 - end) * span, HubHop.SKID_M, 0.01, "it hits short of its place")
	var before := HubHop.crash_run(0.99, span, HubHop.SKID_M, leg_t)
	assert_almost_eq((end - before) * span / (0.01 * leg_t), speed, 1.5, "no jolt between the flight and the slide")
	var last := -1.0
	for i: int in range(101):
		var e := HubHop.crash_run(i / 100.0, span, HubHop.SKID_M, leg_t)
		assert_gte(e, last, "never backwards")
		last = e
	var normal := HubHop.flight_height(0.8, false, 0.68, 3.0, 13.0, 10.0, 45.0)
	var low := HubHop.crash_height(0.8, 3.0, 3.0, 45.0)
	assert_lt(low, normal, "lower than an ordinary approach")
	assert_almost_eq(HubHop.crash_height(1.0, 3.0, 3.0, 45.0), 3.0, 0.001)
	var pad := Transform3D(SphereGrid.frame(Vector3(0.7, -0.2, 0.4)), Vector3(1240, -720, 730))
	var from := Transform3D(pad.basis * Basis(Vector3.UP, 0.4), pad.origin - pad.basis.z * HubHop.SKID_M)
	assert_true(HubHop.impact_pose(pad, 0.0, from).is_equal_approx(from))
	assert_true(HubHop.impact_pose(pad, 1.0, from).is_equal_approx(pad))
	var gone := 0.0
	for i: int in range(1, 21):
		var pose := HubHop.impact_pose(pad, i / 20.0, from)
		var along := (pose.origin - from.origin).dot(pad.basis.z)
		assert_gte(along, gone, "it only slides on")
		gone = along
		assert_between((pose.origin - pad.origin).dot(pad.basis.y), -0.001, 0.35, "on the ground or just off it")


func test_the_crash_glide_still_clears_the_roofs_on_its_way() -> void:
	var tops := PackedFloat32Array()
	tops.resize(66)
	for i: int in [40, 41, 42]:
		tops[i] = 9.0
	var need := HubHop.crash_heights(tops, 4.0, 0.0)
	assert_eq(need[0], 0.0, "open ground asks for nothing")
	assert_gte(need[41], 9.0 + HubHop.CRASH_CLEAR_M)
	assert_eq(need[65], 0.0, "and none of it is left at the pad")
	for i: int in range(65):
		var e := i / 65.0
		var k := 0.0
		while k < 1.0 and HubHop.crash_run(k, 260.0, HubHop.SKID_M, 4.2) < e:
			k += 0.002
		if tops[i] > 0.0:
			assert_gt(HubHop.crash_height(k, 0.0, need[i], 45.0), tops[i] + 1.0)


func test_the_failing_engine_coughs_but_never_strobes() -> void:
	var catches := 0
	var on := false
	var low := 1.0
	var high := 0.0
	for i: int in range(1200):
		var v := HubHop.sputter(i / 120.0)
		low = minf(low, v)
		high = maxf(high, v)
		if v > 0.3 and not on:
			catches += 1
		on = v > 0.3 if not on else v > 0.15
	assert_lt(low, 0.05, "it cuts out")
	assert_gt(high, 0.7, "and catches again")
	assert_between(catches, 6, 20, "ten seconds: at most two a second")


func test_the_wreck_leans_inside_its_own_frame() -> void:
	var ship := ShipModel.new()
	add_child_autofree(ship)
	ship.set_look(1, PackedStringArray(), ShipModel.COND_WRECK)
	assert_eq(ship.transform, Transform3D.IDENTITY, "the pad, the prompt and the save see no change")
	var lean := ship.get_node("Lean") as Node3D
	assert_lt(lean.basis.x.y, -0.05, "down on the bent right wing")
	assert_lt(lean.basis.z.y, -0.05, "nose down")
	assert_true((ship.find_child("Smoke", true, false) as CPUParticles3D).emitting)
	ship.set_look(1, PackedStringArray(), ShipModel.COND_PATCHED)
	assert_null(ship.get_node_or_null("Lean"), "it stands level again once it can fly")


func test_hop_keeps_a_valid_heading_across_globe() -> void:
	var up := Vector3(1, 3, 2).normalized()
	for dest: Vector3 in [up, -up, Vector3.BACK, Vector3.LEFT]:
		var axis := HubHop.flight_axis(up, dest)
		assert_true(axis.is_normalized())
		assert_almost_eq(axis.dot(up), 0.0, 0.0001)
		assert_true(up.rotated(axis, up.angle_to(dest)).distance_to(dest) < 0.001)


func test_failed_world_handoff_returns_lumi_and_the_ship_without_an_arrival() -> void:
	var hop := HubHop.new()
	var lumi := Patch.new()
	var cam := SphereCam.new()
	var sm := SiteManager.new()
	autofree(sm)
	add_child_autofree(hop)
	add_child_autofree(lumi)
	add_child_autofree(cam)
	lumi.set_physics_process(false)
	lumi.enable_sphere(cam.surface, cam)
	var grid := SphereGrid.new()
	grid.radius_m = cam.surface.radius
	var terrain := SphereTerrain.new(grid)
	sm.sites.append({"transform": Transform3D(Basis(), Vector3.UP * grid.radius_m)})
	var pad := sm.pad_xf(0)
	var zoom := cam.distance
	var shuttle := hop.park(pad)
	watch_signals(hop)
	hop.flying = true
	hop._board(pad, lumi, cam)
	assert_true(hop.is_processing(), "planet departures also enable the guarded skip")
	assert_false(lumi.can_process())
	hop._veil_now(1.0)
	lumi.global_position = pad.origin + pad.basis.y * 40.0
	hop.ship.global_position = lumi.global_position
	hop.ship.set_lift(1.0)
	cam.distance = HubHop.CLIMB_DIST
	hop.cancel_departure(sm, lumi, cam, terrain, 0)
	assert_signal_not_emitted(hop, "hopped")
	assert_false(hop.flying)
	assert_false(hop._holding_radio)
	assert_null(hop._skip_hint)
	assert_null(hop._veil)
	assert_null(hop._focus)
	assert_true(lumi.visible and lumi.can_process())
	assert_lt(lumi.global_position.distance_to(pad.origin), 12.0)
	assert_eq(cam.target, lumi)
	assert_almost_eq(cam.distance, zoom, 0.00001)
	assert_eq(hop.parked(), shuttle)
	assert_eq(shuttle.lift, 0.0)
	assert_eq(shuttle.global_transform, pad)


func test_streaming_title_cancels_short_loads_and_leaves_with_the_veil() -> void:
	var hop := HubHop.new()
	add_child_autofree(hop)
	var destination := HubPlan.hub_name("verdance", 7)
	hop._veil_now(1.0)
	hop._start_destination(destination)
	var delay := hop._destination_delay
	delay.custom_step(0.19)
	assert_null(hop._destination_title, "no flash on a fast load")
	hop._end_destination()
	assert_false(delay.is_valid(), "no late title over the approach")
	hop._start_destination(destination)
	hop._destination_delay.custom_step(0.21)
	var title := hop._destination_title
	assert_eq(title.text, destination)
	assert_eq(title.get_parent(), hop._veil)
	hop.clear_veil()
	assert_false(title.visible)
	assert_true(title.is_queued_for_deletion())
	assert_null(hop._destination_title)
	assert_null(hop._destination_delay)
	assert_null(hop._veil)


func test_a_night_hop_has_no_daylight_flash_in_either_direction() -> void:
	var sky := SkyDirector.new()
	add_child_autofree(sky)
	sky.sun = DirectionalLight3D.new()
	sky.add_child(sky.sun)
	sky.daylight = 1.0
	assert_true(HubHop.local_cover(sky, Vector3.BACK).is_equal_approx(HubHop.VEIL))
	assert_eq(HubHop.local_cover(sky, Vector3.FORWARD), HubHop.NIGHT_VEIL, "flying into night")
	sky.daylight = 0.0
	assert_eq(HubHop.local_cover(sky, Vector3.BACK), HubHop.NIGHT_VEIL, "leaving night")
	sky.daylight = 0.5
	var dusk := HubHop.local_cover(sky, Vector3.BACK).get_luminance()
	assert_between(dusk, HubHop.NIGHT_VEIL.get_luminance(), HubHop.VEIL.get_luminance())


func test_held_look_and_residual_mouse_input_cannot_turn_the_chase_away_from_the_ship() -> void:
	var target := SphereCam.ChaseFocus.new()
	var cam := SphereCam.new()
	add_child_autofree(target)
	add_child_autofree(cam)
	target.position = Vector3.UP * (cam.surface.radius + 60.0)
	cam.target = target
	cam._look_pending = Vector2(0.7, -0.1)
	cam.pitch = HubHop.APPROACH_PITCH
	cam.reset_frame(Vector3.FORWARD)
	var lens := InputEventAction.new()
	lens.action = "lens_view"
	lens.pressed = true
	cam._unhandled_input(lens)
	Input.action_press("look_right")
	for i: int in 8:
		target.position.y -= 2.0
		cam.update_camera(0.05)
	Input.action_release("look_right")
	assert_false(cam.lens_view)
	assert_eq(cam._look_pending, Vector2.ZERO)
	assert_true(cam.frame.z.is_equal_approx(Vector3.BACK))
	assert_almost_eq(cam.pitch, HubHop.APPROACH_PITCH, 0.0001)
	assert_lt(cam._focus.distance_to(target.position + Vector3.UP * 1.1), 0.7, "gear stays in frame during descent")
	var pilot := Node3D.new()
	add_child_autofree(pilot)
	pilot.position = target.position
	cam.target = pilot
	cam._unhandled_input(lens)
	assert_true(cam.lens_view, "camera controls are live on touchdown")


func test_held_walk_and_first_person_view_take_over_before_the_canopy_opens() -> void:
	var hop := HubHop.new()
	var lumi := Patch.new()
	var ship := ShipModel.new()
	var cam := SphereCam.new()
	add_child_autofree(hop)
	add_child_autofree(lumi)
	add_child_autofree(ship)
	add_child_autofree(cam)
	lumi.set_physics_process(false)
	lumi.position = Vector3(4.5, 0, 3.0)
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = false
	Input.action_press("move_forward")
	hop._climb_out(lumi, ship, cam)
	assert_null(hop._out_tw, "held movement goes straight to the ground pose")
	assert_true(lumi.input.get_world_move(0.0).is_equal_approx(Vector3.FORWARD))
	Input.action_release("move_forward")
	cam.lens_view = true
	hop._climb_out(lumi, ship, cam)
	assert_null(hop._out_tw, "the eye never rides the canopy")
	assert_eq(lumi.model.transform, Transform3D.IDENTITY)
	assert_eq(cam.follow_focus_offset, Vector3.ZERO)
	cam.lens_view = false
	hop._climb_out(lumi, ship, cam)
	Settings.reduced_motion = reduced
	assert_not_null(hop._out_tw, "ordinary landings still show the pilot climbing down")
	hop._end_climb_out()


func test_first_input_during_the_exit_acts_from_the_pad_even_before_moving() -> void:
	var hop := HubHop.new()
	var lumi := Patch.new()
	var ship := ShipModel.new()
	var cam := SphereCam.new()
	add_child_autofree(hop)
	add_child_autofree(lumi)
	add_child_autofree(ship)
	add_child_autofree(cam)
	lumi.set_physics_process(false)
	lumi.sphere_motor = SphereMotor.new(cam.surface)
	ship.position = Vector3.UP * cam.surface.radius
	lumi.position = ship.position + Vector3(4.5, 0, 3.0)
	cam.target = lumi
	var step := lumi.position
	var zoom := cam.distance
	var reduced := Settings.reduced_motion
	var hold := Settings.hold_to_scoop
	Settings.reduced_motion = false
	Settings.hold_to_scoop = true
	for action: String in ["move_forward", "scoop", "jump", "lens_view"]:
		hop._climb_out(lumi, ship, cam)
		cam.reset_frame(Vector3.FORWARD)
		hop._out_tw.custom_step(0.05)
		assert_gt(lumi.model.position.length(), 4.0)
		if action == "lens_view":
			var lens := InputEventAction.new()
			lens.action = action
			lens.pressed = true
			cam._unhandled_input(lens)
			cam.update_camera(0.016)  # the camera runs before the exit tween
		elif action == "jump":
			lumi.sphere_motor.hopping = true
		else:
			Input.action_press(action)
		hop._out_tw.custom_step(0.016)
		if action == "scoop":
			assert_true(lumi.input.scoop_held(), "the first press belongs to the tool")
		if action == "lens_view":
			assert_true(cam.lens_view)
			assert_true(cam.camera.global_position.is_equal_approx(lumi.to_global(lumi.model.lens_point)))
		if action in ["move_forward", "scoop"]:
			Input.action_release(action)
		lumi.sphere_motor.hopping = false
		assert_null(hop._out_tw, action)
		assert_eq(lumi.model.transform, Transform3D.IDENTITY, action)
		assert_eq(lumi.position, step, "the animation never moves the body")
		assert_eq(ship._canopy_k, 0.0)
		if action == "lens_view":
			assert_null(hop._walk_pan, "first person takes over immediately")
		else:
			assert_gt(cam.follow_focus_offset.length(), 2.0, "the camera keeps its last aim")
			assert_not_null(hop._walk_pan)
			if hop._walk_pan:
				hop._walk_pan.custom_step(0.25)
				assert_between(cam.follow_focus_offset.length(), 0.1, 3.5, "ease to the active pilot")
				hop._walk_pan.custom_step(0.35)
		assert_eq(cam.follow_focus_offset, Vector3.ZERO)
		assert_eq(cam.distance, zoom)
	Settings.reduced_motion = reduced
	Settings.hold_to_scoop = hold


func test_the_homeward_wing_fits_the_tightest_lens_as_it_turns_to_land() -> void:
	var target := SphereCam.ChaseFocus.new()
	var cam := SphereCam.new()
	add_child_autofree(target)
	add_child_autofree(cam)
	var tier := ShipTiers.MAX_LOOK
	var point: Array = ShipModel.points()["wing_big_tip"]
	var tip := Vector3(point[0], point[1], point[2])
	var aim := ShipModel.seat(tier) * HubHop.SEAT_FOCUS
	var pad := Vector3.UP * (cam.surface.radius + 10.0)
	# The near wingtip sweeps right under the camera as the pilot lines up.
	var forward := Vector3(aim.x - tip.x, 0, aim.z - tip.z).normalized()
	target.position = pad + aim + Vector3.UP * 2.0
	cam.target = target
	cam.distance = HubHop.LAND_DIST + HubHop.extra_arm(tier)
	cam.pitch = HubHop.APPROACH_PITCH
	cam.reset_frame(forward)
	target.position = pad + aim
	cam.update_camera(0.05)
	var in_view := cam.camera.to_local(pad + tip)
	var half_height := -in_view.z * tan(deg_to_rad(50.0 * 0.5))
	assert_lt(absf(in_view.y), half_height * 0.95, "clear of the lower edge at 50 degrees")
	assert_eq(HubHop.extra_arm(1), 0.0, "keep the close framing on the short shuttle")


func test_landing_streams_the_walk_out_even_after_a_skip_on_a_slow_frame() -> void:
	var grid := SphereGrid.for_hex_size(5)
	var terrain := SphereTerrain.new(grid, 4471)
	var streamer := SphereStreamer.new()
	add_child_autofree(streamer)
	streamer.setup(grid, terrain, SphereCells.new(grid.cell_count()), null, true)
	streamer.update_every = 0.0  # the next terrain poll can precede every job completion
	streamer.apply_per_frame = 1
	var dir := grid.centers[50]
	var pad := terrain.ground(dir)
	var chunk := grid.cell_chunk[50]
	streamer.set_centre("view", pad + dir * 180.0, SphereStreamer.VIEW, 0.0)
	streamer.settle(5000, true)
	assert_eq(streamer.loaded_lod(chunk), 0)
	assert_false(streamer.has_collision(chunk), "the camera can see the ground before the pilot can walk on it")
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = grid
	globe.streamer = streamer
	globe.field = SphereField.new(grid, terrain, streamer.cells)
	globe.field.density = 0.05
	globe._live = true
	streamer.near_changed.connect(globe._on_near_changed)
	var pilot := Node3D.new()
	add_child_autofree(pilot)
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	var approach := dir.rotated(SphereGrid.frame(dir).x, -260.0 / terrain.R)
	pilot.global_position = terrain.ground(approach) + approach * HubHop.cruise_alt()
	globe.track("lumi", pilot)
	globe.update_centres()
	var start := Engine.get_process_frames()
	await streamer.settle_landing(pad, 0)
	assert_gt(Engine.get_process_frames(), start, "the cover keeps drawing while a worker supplies the floor")
	var below := grid.cell_at(approach)
	assert_true(globe._fill_set.has(below), "terrain under the flying pilot still streams in slices")
	assert_eq(globe.field.materialized[below], 0, "overflight cannot force a whole ring into this frame")
	for c: int in grid.cells_within(pad, SphereStreamer.LANDING_CLEAR_M):
		assert_true(streamer.is_near(c))
		assert_eq(globe.field.materialized[c], 1, "the walk-out area is already populated for a skip")
	for c: int in grid.chunks_within(pad, SphereStreamer.LANDING_CLEAR_M):
		assert_true(streamer.has_collision(c), "skipping still waits for solid ground")
	pilot.global_position = pad
	pilot.process_mode = Node.PROCESS_MODE_INHERIT
	globe.update_centres()
	streamer.remove_centre(SphereStreamer.LANDING_CENTRE)
	await get_tree().process_frame
	assert_true(streamer.landing_cells().is_empty())
	assert_true(streamer.has_collision(chunk), "the pilot takes over the ring at touchdown")


func test_turning_during_canopy_opening_releases_the_seated_model() -> void:
	var hop := HubHop.new()
	var lumi := Patch.new()
	var ship := ShipModel.new()
	var cam := SphereCam.new()
	cam.target = lumi
	cam.distance = 4.0
	cam.input_enabled = false
	add_child_autofree(hop)
	add_child_autofree(lumi)
	add_child_autofree(ship)
	add_child_autofree(cam)
	lumi.set_physics_process(false)
	ship.position = Vector3.UP * cam.surface.radius
	lumi.position = ship.position + Vector3(4.5, 0, 3.0)
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = false
	hop._climb_out(lumi, ship, cam)
	cam.reset_frame(Vector3.FORWARD)
	Settings.reduced_motion = reduced
	hop._out_tw.custom_step(0.05)
	assert_gt(ship._canopy_k, 0.0, "the canopy has started opening")
	assert_gt(lumi.model.position.length(), 4.0, "Lumi is still seated")
	assert_eq(cam.target, lumi, "look and movement are live on touchdown")
	assert_eq(cam.distance, HubHop.LAND_DIST, "the canopy stays in shot at a close play zoom")
	assert_lt(cam._focus.distance_to(lumi.model.global_position + Vector3.UP * 0.8), 1.0, "the shot is still on the cockpit")
	lumi.rotate_y(0.35)
	hop._out_tw.custom_step(0.05)
	assert_null(hop._out_tw, "a turn alone ends the climb before the canopy is fully open")
	assert_eq(lumi.model.transform, Transform3D.IDENTITY)
	assert_eq(lumi.model.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(ship._canopy_k, 0.0)
	assert_eq(cam.distance, 4.0, "early movement restores the play zoom")
	assert_eq(cam.follow_focus_offset, Vector3.ZERO, "a turn hands the full frame back immediately")


func test_climb_out_eases_home_but_respects_manual_zoom_and_reduced_motion() -> void:
	var hop := HubHop.new()
	var lumi := Patch.new()
	var ship := ShipModel.new()
	var cam := SphereCam.new()
	add_child_autofree(hop)
	add_child_autofree(lumi)
	add_child_autofree(ship)
	autofree(cam)
	lumi.set_physics_process(false)
	lumi.position = Vector3(4.5, 0, 3.0)
	cam.distance = 5.0
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = false
	hop._climb_out(lumi, ship, cam)
	var start := cam.follow_focus_offset.length()
	hop._out_tw.custom_step(HubHop.CANOPY_OPEN_S + HubHop.BOARD_S * 0.6)
	assert_between(cam.distance, 5.1, HubHop.LAND_DIST - 0.1)
	assert_between(cam.follow_focus_offset.length(), 0.1, start - 0.1, "follow the pilot on the way out")
	cam.distance = 7.0
	hop._out_tw.custom_step(HubHop.BOARD_S)
	assert_eq(cam.distance, 7.0, "manual zoom takes over during the walk out")
	assert_eq(cam.follow_focus_offset, Vector3.ZERO)
	assert_null(hop._out_cam)
	assert_null(hop._out_tw)
	cam.distance = 18.0
	hop._climb_out(lumi, ship, cam)
	hop._out_tw.custom_step(HubHop.CANOPY_OPEN_S + HubHop.BOARD_S * 0.6)
	assert_eq(cam.distance, 18.0, "a wide view remains wide")
	assert_gt(cam.follow_focus_offset.length(), 0.1)
	hop._out_tw.custom_step(HubHop.BOARD_S)
	assert_eq(cam.follow_focus_offset, Vector3.ZERO, "an uninterrupted walk ends on the pilot")
	Settings.reduced_motion = true
	hop._climb_out(lumi, ship, cam)
	Settings.reduced_motion = reduced
	assert_null(hop._out_tw)
	assert_eq(cam.distance, 18.0)
	assert_eq(cam.follow_focus_offset, Vector3.ZERO, "reduced motion stays with the player")


func test_a_pause_then_skip_during_the_launch_probe_does_not_fire_the_engines() -> void:
	var hop := HubHop.new()
	add_child_autofree(hop)
	hop.ship = ShipModel.new()
	hop.add_child(hop.ship)
	var pilot := Node3D.new()
	hop.add_child(pilot)
	var terrain := SphereTerrain.new(SphereGrid.new())
	var previous: Variant = Audio._last_play.get("hop:roar")
	get_tree().physics_frame.connect(func() -> void:
		hop.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().process_frame
		hop._skipped = true
		hop.process_mode = Node.PROCESS_MODE_INHERIT, CONNECT_ONE_SHOT)
	await hop._leg(Vector3.UP, Vector3.RIGHT, 0.0, 0.01, true, terrain, pilot, terrain.ground(Vector3.UP))
	assert_true(hop._skipped)
	assert_eq(Audio._last_play.get("hop:roar"), previous)
	assert_eq(hop.progress, 0.0)


func test_skip_remains_live_while_the_sky_covers_destination_streaming() -> void:
	var hop := HubHop.new()
	add_child_autofree(hop)
	hop._show_skip_hint(true)
	hop._veil_now(1.0)
	hop._start_destination(HubPlan.hub_name("verdance", 7))
	Input.action_press("interact")
	hop._process(0.16)
	Input.action_release("interact")
	assert_false(hop._skipped, "the key confirming the trip cannot skip it")
	Input.action_press("interact")
	hop._process(1.0)
	Input.action_release("interact")
	assert_false(hop._skipped, "a second press inside the guard is ignored even on a slow frame")
	Input.action_press("interact")
	hop._process(0.01)
	Input.action_release("interact")
	assert_true(hop._skipped, "a press under the veil skips the approach")
	assert_null(hop._skip_hint)
	assert_false(hop.is_processing())
	assert_eq(hop._veil.color.a, 1.0, "the destination still has cover to build")


func test_hull_overheat_only_on_first_onward_trip_after_garden_row() -> void:
	assert_false(HubHop.first_diversion("verdance", 9, 7))
	HubPlan.state(9)["woken"] = true
	assert_true(HubHop.first_diversion("verdance", 9, 7))
	assert_true(HubHop.first_diversion("verdance", 0, 7), "returning home first preserves the story beat")
	assert_false(HubHop.first_diversion("verdance", 9, 0))
	assert_false(HubHop.first_diversion("ochre", 9, 7))
	HubPlan.state(7)["seen"] = true
	assert_false(HubHop.first_diversion("verdance", 9, 7))


func test_the_first_flight_rises_through_the_arc_and_stays_inside_the_mark() -> void:
	const Emblem := preload("res://ui/orbit_emblem.gd")
	var horizon := Emblem.shuttle_pose(0.0, false)
	assert_almost_eq(horizon.x - 17.0 * horizon.y, 5.0, 0.3, "nose level with the horizon")
	var nose := 6.0
	for t: float in [0.0, 0.42, 0.65, 0.85, 1.12, 1.28, 1.8]:
		var pose := Emblem.shuttle_pose(t, false)
		var y := pose.x - 17.0 * pose.y
		assert_lte(y, nose, "no dip between the three pairs of lights")
		nose = y
		assert_gte(y, -19.0)
		assert_lte(pose.x + 16.0 * pose.y, 19.0, "even the exhaust fits the 38px archive")
	assert_eq(Emblem.shuttle_pose(1.28, false), Vector2(0, 1))
	assert_eq(Emblem.shuttle_pose(0.0, true), Vector2(0, 1), "the archive and reduced motion hold the finished ship")


func test_the_six_town_lights_meet_as_the_leaf_opens() -> void:
	const Emblem := preload("res://ui/orbit_emblem.gd")
	var shoot := Emblem.leaf_scale(0.0, false)
	var closed := Emblem.leaf_scale(Emblem.LEAF_OPEN_S, false)
	assert_lt(shoot.y, closed.y, "the stem rises before the leaves open")
	assert_eq(shoot.x, closed.x)
	assert_between(Emblem.leaf_scale(1.05, false).x, 0.3, 0.8)
	assert_eq(Emblem.leaf_scale(Emblem.LEAF_FULL_S, false), Vector2.ONE)
	assert_eq(Emblem.leaf_scale(0.0, true), Vector2.ONE, "reduced motion shows the completed mark")


func test_verdance_renewal_shares_the_arrival_slot_even_between_yards() -> void:
	var town := HubPurpose.new()
	town.planet = "verdance"
	add_child_autofree(town)
	town._build_ui()
	town.site = -1
	town.show_renewal()
	await get_tree().process_frame
	var title := town.title_node()
	assert_not_null(title)
	assert_eq((title.get_child(1) as Label).text, Homeward.planet_name(0).to_upper())
	assert_eq((title.get_child(2) as Label).text, "100% restored")
	assert_eq(town.title_reason, "", "no unrelated landmark or errand on this card")
	assert_lt(title.size.x, town.get_viewport().get_visible_rect().size.x)
	town.dismiss_title()
	assert_null(town.title_node(), "a new launch removes it immediately")


func test_the_renewal_card_leaves_the_windows_visible_in_every_language() -> void:
	var town: HubPurpose = add_child_autofree(HubPurpose.new())
	town._build_ui()
	var director: HomewardDirector = autofree(HomewardDirector.new())
	var letter: Dictionary = Homeward.cfg().docs[Homeward.GREEN_LOG]
	var locale := TranslationServer.get_locale()
	for code: String in Settings.SYSTEM_LOCALES:
		TranslationServer.set_locale(code)
		CJKFallback.apply(code)
		town.show_renewal(director._codex_notice(letter))
		await get_tree().process_frame
		var card := town.title_node()
		assert_lte(card.size.x, HubPurpose.RENEWAL_W, code)
		assert_eq((card.get_child(2) as Label).text, tr("100% restored"), code)
		assert_string_contains((card.get_child(3) as Label).text, tr(str(letter.title)))
		for index: int in [1, 2, 3]:
			assert_eq((card.get_child(index) as Label).get_line_count(), 1, code)
		town.dismiss_title()
	TranslationServer.set_locale(locale)
	CJKFallback.apply(locale)
	town.show_renewal()
	var restored := town.title_node()
	var bounds := minf(HubPurpose.TITLE_MAX_W, (restored.get_parent() as Control).size.x * HubPurpose.TITLE_W_SHARE)
	(restored.get_child(2) as Label).text = "W".repeat(60)
	town.fit_title()
	assert_eq(restored.custom_minimum_size.x, bounds, "longer lines can use normal width and wrap")
	town.show_title(0)
	assert_eq(town.title_node().custom_minimum_size.x, bounds, "ordinary arrivals keep their room")


func test_the_crash_sounds_fit_the_flight() -> void:
	for sound: String in ["lift_off_fails", "engine_cough", "hull_scrape"]:
		assert_true(Audio.has_sound(sound), sound)
	var leg_t := HubHop.leg_s() + HubHop.fade_s()
	assert_almost_eq(HubHop.FAN_FAIL * leg_t, 1.63, 0.05, "lift_off_fails chokes at 1.63 s")
	assert_gt((Audio._sounds["hull_scrape"][0] as AudioStream).get_length(), HubHop.IMPACT_S, "the scrape outlasts the slide")
	var coughs := 0
	for i: int in range(1, 421):
		if HubHop.sputter((i - 1) / 100.0) < HubHop.COUGH_AT and HubHop.sputter(i / 100.0) >= HubHop.COUGH_AT:
			coughs += 1
	assert_between(coughs, 4, 8, "the engine coughs on the way in, without rattling")
