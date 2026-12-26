extends GutTest
## A working robot left at home must finish its cell, drive to the next one
## and respond to fleet upgrades while Lumi works at another base.

const HOME := 100
const AWAY := 3000

class ArrivalWorld:
	extends Node3D
	var field: SphereField
	var hex_levels := HexLevels.new()
	var garden := Garden.new()
	var patch: Patch

class SixBases extends SliceOrbit:
	var restored: Array[int] = []

	func on_hex_clean(hid: int, _quiet: bool = false, _report: Dictionary = {}, _by_lumi: bool = false) -> void:
		restored.append(hid)

class LandingTitle extends HubPurpose:
	func _ready() -> void:
		_build_ui()
		set_process(false)

	func _refresh() -> void:
		pass

var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var lumi: Node3D
var flags: Dictionary
var currencies: Dictionary
var stats: Dictionary
var upgrades: Dictionary
var income: Array[Vector2]
var _orbit: Dictionary
var _profile: Dictionary


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)


func before_each() -> void:
	_orbit = GameState.orbit
	_profile = CradleMode.profile
	flags = GameState.flags
	currencies = GameState.currencies
	stats = GameState.stats
	upgrades = GameState.upgrades
	income = GameState._income_log
	GameState._income_log = []
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState.currencies = {"cubes": BigNum.from_float(100000), "parts": BigNum.from_float(10000)}
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var cells := SphereCells.new(grid.cell_count())
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, SphereField.new(grid, terrain, cells, 7), surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	lumi = Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(grid.centers[HOME])
	crew.focus = lumi


func after_each() -> void:
	GameState.orbit = _orbit
	CradleMode.profile = _profile
	GameState.flags = flags
	GameState.currencies = currencies
	GameState.stats = stats
	GameState.upgrades = upgrades
	GameState._income_log = income


func test_lumi_finishing_a_robots_job_does_not_count_twice_or_lose_its_load() -> void:
	crew.max_near = 0
	var u := crew.spawn("scoopie", 0, HOME, HOME)
	crew.order(u, HOME)
	crew.run_far(3.0, 0.5)
	var held := float(u["hopper"])
	assert_gt(held, 0.0)
	SphereWork.write_cell(crew.cells, crew.field, HOME, 0.0)
	crew.run_far(0.5)
	assert_false(crew.is_claimed(HOME))
	assert_almost_eq(float(u["hopper"]), held, 0.001)
	assert_eq(int(u["log"]["cells"]), 0)
	assert_eq(int(crew._hub_log(HOME)["cells"]), 0)
	var next := int(u["job"])
	assert_gte(next, 0, "the robot starts another trip immediately")
	if next >= 0:
		SphereWork.write_cell(crew.cells, crew.field, next, 0.0)
		crew.run_far(0.5)
		assert_false(crew.is_claimed(next), "it abandons an empty target in transit too")
		assert_almost_eq(float(u["hopper"]), held, 0.001)
		assert_eq(int(u["log"]["cells"]), 0)


func test_the_last_pickup_counts_even_when_it_sends_the_robot_to_the_baler(pieces: bool = use_parameters([true, false])) -> void:
	var saved_world := GameState.world
	GameState.world = {}
	var stations := Stations.new()
	add_child_autofree(stations)
	GameState.world = saved_world
	stations.baler = AutoBaler.new()
	stations.baler.stations = stations
	stations.add_child(stations.baler)
	var u := crew.spawn("scoopie", 0, HOME, HOME)
	stations.baler.global_position = (u["bot"] as SphereBot).global_position
	crew.order(u, HOME)
	crew._arrive(u)
	if pieces:
		var field := crew.field
		field.materialize(HOME)
		for pid: int in field.hex_pieces[HOME]:
			if field.hex_left[HOME] - field.piece_vol[pid] <= field.hex_total[HOME] * SphereCells.CLEAN_LEFT:
				u["pid"] = pid
				u["reach_at"] = (u["bot"] as SphereBot).global_position
				break
			field.remove_piece(pid)
		assert_true(u.has("pid"), "one real scoop left before the cleanup threshold")
	else:
		crew.work_cell(HOME, SphereCells.CLEAN_LEFT + 0.01)
	u["hopper"] = crew._capacity(u) - 0.001
	watch_signals(crew)
	crew._work(u, 30.0)
	assert_eq(u["mode"], "to_baler")
	assert_false(crew.is_claimed(HOME))
	assert_eq(int(u["log"]["cells"]), 1)
	assert_eq(int(crew._hub_log(HOME)["cells"]), 1)
	assert_signal_emit_count(crew, "cell_cleaned", 1)


func _wheel_yard(view: SubViewport = null) -> HubPurpose:
	GameState.orbit = {"hub_plan": {"1": {"woken": true}}}
	CradleMode.profile = {"current": 0, "worlds": [{"planet": "ochre"}]}
	var so: SliceOrbit = autofree(SliceOrbit.new() if view else SixBases.new())
	if view:
		so.w = autofree(Node3D.new())
	so.globe = autofree(OrbitPlanet.new())
	so.globe.grid = grid
	so.globe.cells = crew.cells
	so.globe.field = crew.field
	so.globe.terrain = terrain
	so.crews = autofree(OrbitCrews.new())
	so.crews.setup(so.globe)
	so.crews.crew = crew
	so.sites = autofree(OrbitSites.new())
	so.sites.so = so
	var sm := SiteManager.new()
	so.sites.add_child(sm)
	so.sites.sm = sm
	sm.cells = crew.cells
	sm.sites = [{"cell": HOME}, {"cell": AWAY}]
	sm.regions = [grid.cells_around(HOME, 2), grid.cells_around(AWAY, 2)]
	sm.levels = PackedInt32Array([1, 2])
	sm.built = PackedByteArray([1, 1])
	sm.nearest = 0
	var yard: HubPurpose = LandingTitle.new() if view else autofree(HubPurpose.new())
	yard.so = so
	yard.sites = so.sites
	yard.sm = sm
	yard.planet = "ochre"
	so.sites.purpose = yard
	if view:
		view.add_child(yard)
	crew.max_near = 0
	return yard


func test_orbit_return_consumes_the_yard_shift_before_the_landing_save(mode: String = use_parameters(["long", "short", "quiet"])) -> void:
	var yard := _wheel_yard()
	var oc := yard.so.crews
	yard.sites.arriving_from_orbit = true
	HubPlan.state(0)["seen"] = true
	# This yard was working long before Lumi boarded at another pad.
	var seconds := OrbitCrews.AWAY_S - 1.0 if mode == "short" else 5198.0
	crew._hub_log(HOME).merge({"cells": 163, "cubes": 1537242.29, "t": seconds}, true)
	crew._hub_log(AWAY)["cells"] = 9
	oc._away_quiet = 60.0 if mode == "quiet" else 0.0
	var cash := GameState.get_currency("cubes").to_float()
	var expected := (tr("Since your last visit to %s") % HubPlan.hub_name("ochre", 0)) + "  ·  " + CrewTalk.return_line(crew._hub_log(HOME))
	watch_signals(EventBus)
	yard._enter(0, true)
	var landing: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	assert_eq(float(landing.hub_log[str(HOME)].cells), 0.0, "the touchdown checkpoint has no unread shift")
	crew.from_dict(landing)
	oc._away_quiet = 0.0  # Continue starts with a new OrbitCrews
	oc._away_tick(1.0)
	if mode == "long":
		assert_signal_emit_count(EventBus, "toast", 1)
		assert_signal_emitted_with_parameters(EventBus, "toast", [expected, "crew_sale"])
	else:
		assert_signal_not_emitted(EventBus, "toast", "short visits and a planetary arrival report stay quiet")
	assert_eq(int(crew._hub_log(AWAY)["cells"]), 9, "a distant town keeps its own shift")
	assert_eq(GameState.get_currency("cubes").to_float(), cash, "the yard paid as it worked")


func test_report_badge_comes_from_the_paid_shift() -> void:
	var oc := _wheel_yard().so.crews
	var log := crew._hub_log(HOME)
	var results: Array[String] = []
	var receive := func(_message: String, kind: String) -> void:
		results.append(NotifyStack.icon_for("Cour d’atterrissage", kind))
	EventBus.toast.connect(receive)
	for work: Dictionary in [{"parts": 2}, {"kept": 1}, {"bonus": 13.0}, {"cells": 0}]:
		log.merge(work, true)
		log["t"] = OrbitCrews.AWAY_S
		oc.announce_return(HOME, "Landing Yard")
	EventBus.toast.disconnect(receive)
	assert_eq(results, ["part", "hex", Currencies.local_icon()])


func test_a_local_flight_reports_the_saved_shift_once_at_touchdown(quick: bool = use_parameters([true, false])) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	add_child_autofree(view)
	var yard := _wheel_yard(view)
	var oc := yard.so.crews
	yard.sites.hop = autofree(HubHop.new())
	oc.local_hop = yard.sites.hop
	HubPlan.state(1)["seen"] = true
	crew.process_mode = Node.PROCESS_MODE_DISABLED
	var keepers := BaseKeepers.attach(yard.sites)
	var cash0 := GameState.get_currency("cubes").to_float()
	var parts0 := GameState.get_currency("parts").to_float()
	keepers._process(120.0)
	assert_eq(keepers.cleared, 5)
	var log := crew._hub_log(AWAY)
	assert_eq(int(log["kept"]), 5, "a working base without a hired robot keeps a log")
	assert_almost_eq(float(log["bonus"]), GameState.get_currency("cubes").to_float() - cash0, 0.001)
	assert_almost_eq(float(log["parts"]), GameState.get_currency("parts").to_float() - parts0, 0.001)
	log.merge({"cells": 7, "cubes": 1234567890.0, "bonus": 243.0, "parts": 12345, "t": 120.0 if quick else 300.0}, true)
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	var expected := "  ·  ".join([tr("%d cleared") % 12, Currencies.local_amount(1234568133.0, "", true), L10nFmt.amount("parts", 12345, true)])
	var notes: Array[String] = []
	var on_toast := func(message: String, _kind: String) -> void: notes.append(message)
	EventBus.toast.connect(on_toast)
	oc.local_hop.flying = true
	lumi.global_position = crew.surface.ground(grid.centers[AWAY])
	if not quick:
		oc._away_tick(1.0)
		assert_eq(CrewTalk.return_line(crew._hub_log(AWAY)), expected, "descent cannot consume the shift")
	var cash := GameState.get_currency("cubes").to_float()
	var parts := GameState.get_currency("parts").to_float()
	oc.local_hop.flying = false
	yard._on_hopped(1)
	oc._away_tick(1.0)
	oc._away_tick(1.0)
	EventBus.toast.disconnect(on_toast)
	assert_true(notes.is_empty(), "only the title speaks")
	assert_eq(yard.title_reason, expected)
	assert_eq(oc.take_return_report(AWAY), "")
	assert_eq(GameState.get_currency("cubes").to_float(), cash, "the report cannot pay again")
	assert_eq(GameState.get_currency("parts").to_float(), parts)
	await wait_physics_frames(3)
	var receipt := yard._title.get_child(-1) as Label
	assert_eq(receipt.text, expected)
	assert_eq(receipt.get_line_count(), 1)
	assert_true(view.get_visible_rect().encloses(receipt.get_global_rect()))


func test_a_worker_ordered_away_from_its_base_belongs_to_the_dispatching_yard() -> void:
	var yard := _wheel_yard()
	var u := crew.spawn("scoopie", 0, HOME, HOME)
	crew.order(u, AWAY)
	var report := yard.so.crews.work_log(AWAY)
	report["bonus"] = 20.25
	assert_eq(yard.so.crews.take_return_report(AWAY), "")
	assert_eq(yard.so.crews.take_return_report(HOME), Currencies.local_amount(20.25, "", true))


## Each base's whole summary (bales, rates, a line of text) was made every two seconds for its number
## of robots alone: 60,000 robots looked at in one frame on Anvil with a crew of 3,000.
func test_the_keepers_count_the_whole_crew_once() -> void:
	var yard := _wheel_yard()
	var keepers := BaseKeepers.attach(yard.so.sites)
	for i: int in 3:
		crew.spawn("scoopie", 0, AWAY, AWAY)
	crew.spawn("haulbug", 0, HOME, HOME)
	var at := keepers.robots_at()
	for i: int in yard.sm.sites.size():
		assert_eq(int(at.get(int(yard.sm.sites[i]["cell"]), 0)), int(yard.crew_summary(i)["robots"]), "base %d" % i)
	assert_eq(int(at[AWAY]), 3)


func test_rocket_shows_real_unstaffed_rate_only_during_a_local_absence() -> void:
	var yard := _wheel_yard()
	var keepers := BaseKeepers.attach(yard.so.sites)
	for world: String in ["ochre", "tidewell", "rime", "anvil"]:
		CradleMode.current_world()["planet"] = world
		assert_eq(yard.crew_line(1), tr("Cleans by itself · %.1f hexes/min") % (0.3 if world == "rime" else 2.5), world)  # Rime's bases leave the cleaning to its crew
	CradleMode.current_world()["planet"] = "verdance"
	assert_eq(yard.crew_line(1), tr("Cleans by itself · %.1f hexes/min") % 1.9)
	CradleMode.current_world()["planet"] = "ochre"
	keepers._process(120.0)
	assert_eq(keepers.cleared, 5)
	assert_eq(yard.clean_cells(1), 5)
	assert_eq(yard.clean_cells(0), 0)
	yard.site = 1
	assert_eq(yard.crew_line(1), "", "arrival precedes the nearest-yard update")
	yard.sm.nearest = 1
	keepers._process(120.0)
	assert_eq(keepers.cleared, 5, "no passive work beside Lumi or at home")
	yard.site = 0
	yard.sm.nearest = 0
	keepers._process(900.0)
	assert_eq(yard.crew_line(1), "", "no activity claim after the last block")


## Ochre still ran at full speed past 30% clean when only its robots slowed: the bases clean too.
func test_a_later_planets_bases_slow_down_with_its_robots() -> void:
	var yard := _wheel_yard()
	var keepers := BaseKeepers.attach(yard.so.sites)
	CradleMode.current_world()["planet"] = "ochre"
	yard.sm.planet_id = "ochre"
	Homeward.state()["pct"]["ochre"] = 0.6
	var late := SphereCrew.late_pace_at("ochre", 0.6)
	assert_lt(late, 0.5)
	assert_eq(yard.crew_line(1), tr("Cleans by itself · %.1f hexes/min") % (2.5 * late), "the line says the real rate")
	keepers._process(240.0)
	assert_eq(keepers.cleared, int(10.0 * late))


func test_remote_rate_includes_busy_cleaners_and_keeps_a_missing_hauler_visible() -> void:
	var yard := _wheel_yard()
	var u := crew.spawn("scoopie", 0, AWAY, AWAY)
	crew.order(u, AWAY)
	var estimate := 2.8 + CrewTalk.hexes_per_hour(u) / 60.0
	assert_eq(yard.crew_line(1), tr("%s · about %.1f hexes/min total") % [CrewTalk.working_line(1, 0), estimate])
	Research.grant("haul_rig")
	crew.bales.append({"id": 1, "cell": AWAY, "claimed": ""})
	var warning := str(yard.crew_summary(1).delivery)
	assert_false(warning.is_empty())
	assert_true(yard.crew_line(1).contains(warning))
	crew.spawn("haulbug", 0, AWAY, AWAY)
	assert_eq(yard.crew_line(1), tr("%s · about %.1f hexes/min total") % [CrewTalk.working_line(1, 1), estimate + 0.3])
	HubPlan.state(1)["woken"] = false
	assert_eq(yard.crew_line(1), yard.crew_summary(1).text, "sleeping towns only have robot work")


func test_combined_rate_and_idle_count_fit_beside_fly_at_720p() -> void:
	var yard := _wheel_yard()
	crew.process_mode = Node.PROCESS_MODE_DISABLED
	for i: int in 10:
		crew.order(crew.spawn("scoopie", 0, AWAY, AWAY), yard.sm.regions[1][i])
		crew.spawn("haulbug", 0, AWAY, AWAY)
	var status := yard.crew_line(1)
	assert_true(status.contains(CrewTalk.working_line(10, 10)))
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	add_child_autofree(view)
	var picker := RocketPicker.new()
	view.add_child(picker)
	var row := {"site": 1, "name": "Wheel", "km": 1.6, "state": yard.status_text(1), "robots": status}
	picker.entries_fn = func() -> Array: return [row]
	picker._root.visible = true
	picker._rebuild()
	await wait_physics_frames(3)
	var fly := picker._first.get_global_rect()
	var found := false
	for label: Label in picker._list.find_children("*", "Label", true, false):
		if label.text.contains(status):
			found = true
			assert_true(picker._scroll.get_global_rect().grow(1.0).encloses(label.get_global_rect()))
			assert_false(label.get_global_rect().intersects(fly))
			assert_gte(label.get_visible_line_count(), label.get_line_count())
	assert_true(found)


func test_six_crews_keep_their_jobs_and_report_only_their_own_work_after_reload() -> void:
	var so := SixBases.new()
	autofree(so)
	so.globe = autofree(OrbitPlanet.new())
	so.globe.grid = grid
	so.globe.cells = crew.cells
	so.globe.field = crew.field
	so.globe.terrain = terrain
	so.sites = autofree(OrbitSites.new())
	so.sites.so = so
	so.crews = autofree(OrbitCrews.new())
	so.crews.setup(so.globe)
	so.crews.crew = crew
	var keepers: BaseKeepers = BaseKeepers.attach(so.sites)
	var sm := SiteManager.new()
	so.sites.add_child(sm)
	so.sites.sm = sm
	crew.max_near = 0
	crew.hubs.clear()
	var sites: Array[Dictionary] = []
	for axis: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var h := grid.cell_at(axis)
		sites.append({"cell": h})
		crew.hubs.append(h)
		crew.cells.flags[h] |= SphereCells.F_HUB
		crew.cells.set_state(h, 1)
		var c := grid.neighbors(h)[0]
		var u := crew.spawn("scoopie", 0, c, h)
		crew.order(u, c)
		crew.spawn("haulbug", 0, h, h)
	crew.hub_cell = crew.hubs[0]
	crew.depot_cell = crew.hub_cell
	lumi.global_position = crew.surface.ground(grid.centers[crew.hub_cell])
	sm.setup(so.globe, "verdance", sites)
	sm.built.fill(1)
	sm.nearest = 0
	var assigned := int(crew.hub_robots(crew.hubs[1])[0]["job"])
	var other := grid.neighbors(crew.hubs[1])[1]
	sm.regions[1] = PackedInt32Array([assigned, other])
	assert_eq(keepers._clear(1, 1), 1)
	assert_true(crew.cells.is_dirty(assigned), "the keeper leaves a claimed cell for the robot")
	assert_false(crew.cells.is_dirty(other))
	sm.regions[1] = grid.cells_around(crew.hubs[1], SiteManager.REGION_RINGS)
	crew.cell_cleaned.connect(so.on_hex_clean)
	var sales: Dictionary = {}
	crew.hub_bale_cashed.connect(func(h: int, value: float) -> void: sales[h] = float(sales.get(h, 0.0)) + value)
	for i: int in 150:
		crew.run_far(2.0, 0.5)
		keepers._process(2.0)
		so.crews._away_tick(2.0)
		if i == 74:
			var paid := crew.cashed
			crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
			assert_almost_eq(crew.cashed, paid, 0.001)
			assert_eq(int(crew._hub_log(crew.hubs[1])["t"]), 150)
	assert_eq(so.restored.size(), keepers.cleared + crew.cells_cleaned())
	var unique := {}
	for cell: int in so.restored:
		unique[cell] = true
	assert_eq(unique.size(), so.restored.size())
	var notes: Array[String] = []
	var on_toast := func(message: String, _kind: String) -> void: notes.append(message)
	EventBus.toast.connect(on_toast)
	for h: int in crew.hubs:
		assert_eq(crew.hub_robots(h).size(), 2)
		assert_gt(int(crew.hub_robots(h)[0]["log"]["cells"]), 0)
		assert_gt(float(sales.get(h, 0.0)), 0.0)
		if h == crew.hub_cell:
			continue
		var report := crew._hub_log(h)
		assert_almost_eq(float(report["cubes"]), float(sales.get(h, 0.0)), 0.001)
		assert_gt(int(report["kept"]), 0)
		var expected := CrewTalk.return_line(report)
		lumi.global_position = crew.surface.ground(grid.centers[h])
		so.crews._away_tick(1.0)
		so.crews._away_tick(1.0)
		assert_eq(notes, [expected], "one accurate note on return")
		notes.clear()
	EventBus.toast.disconnect(on_toast)


func test_leaving_mid_sweep_preserves_speed_and_clears_home_cells() -> void:
	var c := grid.neighbors(HOME)[0]
	crew.field.materialize(c)
	var u := crew.spawn("scoopie", 0, c, HOME)
	var bot: SphereBot = u["bot"]
	var cruising := bot.speed
	crew.order(u, c)
	for i: int in 600:
		bot.step(0.1)
		crew.tick(0.1)
		if u.has("spd0") and bot.speed < cruising - 0.05:
			break
	assert_lt(bot.speed, cruising - 0.05, "Lumi leaves during a slow sweep")
	lumi.global_position = crew.surface.ground(grid.centers[AWAY])
	crew.tick(0.3)
	assert_false(crew.is_near(u))
	assert_almost_eq(float(u["rec"]["speed"]), cruising, 0.001, "travel between cells uses the drive speed")
	for i: int in 1200:
		crew.tick(0.5)
		if crew.cells_cleaned() >= 2:
			break
	assert_false(crew.cells.is_dirty(c), "the visible job finishes in the background")
	assert_gte(crew.cells_cleaned(), 2, "the crew drives on to another job")
	assert_eq(int(crew.hub_log[HOME]["cells"]), crew.cells_cleaned())
	assert_true(crew.cells.is_dirty(AWAY), "the robot stayed with its base")
	lumi.global_position = crew.surface.ground(grid.centers[HOME])
	crew.tick(0.3)
	assert_true(crew.is_near(u))
	assert_eq(crew.field.hex_clean[c], 1, "the cleared hex stays clear on return")


func test_remote_fleet_upgrade_reaches_unattended_drive() -> void:
	lumi.global_position = crew.surface.ground(grid.centers[AWAY])
	var u := crew.spawn("scoopie", 0, HOME, HOME)
	assert_false(crew.is_near(u))
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	assert_true(fleet.upgrade_tier("scoopie"))
	assert_eq(int(u["tier"]), 1)
	assert_almost_eq(float(u["rec"]["speed"]), SphereRobotKinds.speed("scoopie", 1), 0.001)


func test_paid_speed_upgrade_reaches_a_sweep_and_a_robot_working_elsewhere() -> void:
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	var local := crew.spawn("scoopie", 0, HOME, HOME)
	var far := crew.spawn("scoopie", 0, AWAY, AWAY)
	var hauler := crew.spawn("haulbug", 0, AWAY, AWAY)
	var bot: SphereBot = local["bot"]
	var before: float = bot.speed
	var haul_before: float = float(hauler["rec"]["speed"])
	local["spd0"] = before
	bot.speed = 0.6
	assert_eq(Economy.buy_upgrade("bot_scoopie_speed"), 1)
	var faster: float = SphereRobotKinds.speed("scoopie", 0)
	assert_gt(faster, before)
	assert_almost_eq(float(far["rec"]["speed"]), faster, 0.001)
	assert_almost_eq(float(hauler["rec"]["speed"]), haul_before, 0.001)
	assert_almost_eq(bot.speed, 0.6, 0.001, "the current pickup still moves slowly")
	assert_almost_eq(float(local["spd0"]), faster, 0.001, "new cruising speed after the sweep")
	crew._think(local, 0.1)
	assert_almost_eq(bot.speed, faster, 0.001)
	Research._complete("swarm_sync")
	assert_gt(bot.speed, faster)
	assert_almost_eq(float(far["rec"]["speed"]), bot.speed, 0.001)
	assert_gt(float(hauler["rec"]["speed"]), haul_before)


class CountedLevels extends HexLevels:
	var rebuilds := 0

	func _recalc_bonus() -> void:
		rebuilds += 1
		super()


func _loaded_garden(levels: HexLevels = null) -> ArrivalWorld:
	var world := ArrivalWorld.new()
	autofree(world)
	if levels != null:
		world.hex_levels.free()
		world.hex_levels = levels
	world.field = crew.field
	world.add_child(world.hex_levels)
	world.hex_levels.world = world
	world.hex_levels.sparse = true
	world.hex_levels.celebrate = false
	world.hex_levels.setup()
	world.add_child(world.garden)
	world.garden.world = world
	return world


func test_continue_pays_a_large_shift_once_without_recounting_the_garden_per_block() -> void:
	GameState.orbit = {"hexes_paid": {}}
	var prior := _loaded_garden().hex_levels
	for c: int in range(HOME, HOME + 202):
		SphereWork.write_cell(crew.cells, crew.field, c, 0.0)
		GameState.orbit.hexes_paid[str(c)] = true
	# Two mature blocks, then two hundred clean since the last sample.
	prior.levels[HOME] = 4
	prior.levels[HOME + 1] = 5
	GameState.orbit.hex_levels = prior.persist()
	var wallet := GameState.get_currency("cubes").to_float()
	var levels := CountedLevels.new()
	_loaded_garden(levels)
	assert_eq(levels.rebuilds, 1)
	assert_eq(GameState.get_currency("cubes").to_float(), wallet)
	var steady := levels.bonus("cubes_per_min")
	var wildlife := levels.bonus("wildlife_cubes_per_min")
	assert_gt(steady, 0.0)
	var sample := float(levels.cfg.sample_s)
	var expected := wallet + 200.0 * float(levels.level_def(1).reward.cubes)
	var events := []
	var collect := func(hid: int, rank: int) -> void: events.append([hid, rank])
	EventBus.hex_level_changed.connect(collect)
	levels.step(sample)
	assert_eq(events.size(), 200)
	assert_eq(levels.rebuilds, 1, "the sampler must not walk the entire garden after every new block")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), expected, 0.0001)
	GameState.orbit.hex_levels = levels.persist()
	var resume := _loaded_garden().hex_levels
	resume.step(sample)
	EventBus.hex_level_changed.disconnect(collect)
	assert_eq(events.size(), 200)
	assert_eq(resume.count_at_least(1), 202)
	assert_eq(resume.bonus("cubes_per_min"), steady)
	assert_eq(resume.bonus("wildlife_cubes_per_min"), wildlife)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), expected, 0.0001)
	resume._pay_stipend(60.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), expected + steady + wildlife, 0.0001)


func test_stacked_promotions_include_each_new_bonus_before_the_event_and_keep_caps() -> void:
	var levels := _loaded_garden().hex_levels
	var sampled := []
	var read := func(_hid: int, _rank: int) -> void: sampled.append(levels.bonus("grow_pct"))
	EventBus.hex_level_changed.connect(read)
	levels._level_up(HOME, 0, 3)
	levels._level_up(HOME, 3, 5)
	EventBus.hex_level_changed.disconnect(read)
	assert_almost_eq(float(sampled[0]), 0.005, 0.00001)
	assert_almost_eq(float(sampled[1]), 0.015, 0.00001)
	for c: int in range(HOME + 1, HOME + 100):
		levels._level_up(c, 0, 5)
	var saved := levels._bonus.duplicate()
	assert_eq(levels.bonus("grow_pct"), 1.0)
	assert_eq(levels.bonus("cubes_per_min"), float(levels.cfg.auto_bonus_caps.cubes_per_min))
	levels._recalc_bonus()
	assert_eq(levels._bonus, saved, "a full recount on Continue gives the same capped totals")


func test_continue_between_cleaning_and_the_next_sample_credits_the_level_once() -> void:
	GameState.orbit = {"hexes_paid": {str(HOME): true}}
	var levels := _loaded_garden().hex_levels
	SphereWork.write_cell(crew.cells, crew.field, HOME, 0.0)
	levels.track(HOME)
	GameState.orbit["hex_levels"] = levels.persist()
	var before := GameState.get_currency("cubes").to_float()
	var sample := float(levels.cfg["sample_s"])
	var amount := float(levels.level_def(1)["reward"]["cubes"])
	levels = _loaded_garden().hex_levels
	assert_eq(levels.levels, {HOME: 0}, "the clean block is back on the sampler")
	levels.step(sample * 0.5)
	assert_eq(GameState.get_currency("cubes").to_float(), before, "Continue does not pay")
	levels.step(sample * 0.5)
	assert_eq(levels.level_of(HOME), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), before + amount, 0.001)
	GameState.orbit["hex_levels"] = levels.persist()
	levels = _loaded_garden().hex_levels
	levels.step(sample * 2.0)
	assert_eq(int(GameState.stats["hex_lvl_1"]), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), before + amount, 0.001)


func test_recovery_skips_dirty_unpaid_water_hub_and_already_credited_cells() -> void:
	GameState.orbit = {}
	for h: int in [HOME, HOME + 1, HOME + 2, HOME + 3, HOME + 4]:
		SphereWork.write_cell(crew.cells, crew.field, h, 0.0)
	crew.field.hex_water[HOME] = 1
	crew.field.hex_hub[HOME + 1] = 1
	crew.cells.set_level(HOME + 4, 1)
	var levels := _loaded_garden().hex_levels
	GameState.orbit = {
		"hexes_paid": {str(HOME): true, str(HOME + 1): true, str(HOME + 2): false,
			str(HOME + 4): true, str(AWAY): true, "-1": true, "oops": true, str(grid.cell_count()): true},
		"hex_levels": levels.persist()
	}
	var before := GameState.get_currency("cubes").to_float()
	levels = _loaded_garden().hex_levels
	assert_eq(levels.levels, {HOME + 4: 1})
	levels.step(2.0)
	assert_eq(GameState.get_currency("cubes").to_float(), before)
	GameState.orbit["hexes_paid"][str(HOME + 3)] = true
	GameState.orbit["hex_levels"] = {"levels": Marshalls.raw_to_base64(PackedByteArray([0, 0]))}
	levels = _loaded_garden().hex_levels
	assert_true(levels.levels.is_empty(), "an unrelated level grid cannot mint new rewards")
	levels.step(2.0)
	assert_eq(GameState.get_currency("cubes").to_float(), before)


func test_a_shift_includes_the_delayed_clean_reward_only_if_still_unread(read: bool = use_parameters([true, false])) -> void:
	var so := _wheel_yard(autofree(SubViewport.new())).so
	so.w = _loaded_garden()
	EventBus.hex_level_changed.connect(so._on_hex_level)
	var report := crew._hub_log(AWAY)
	SphereWork.write_cell(crew.cells, crew.field, HOME, 0.0)
	var before := GameState.get_currency("cubes").to_float()
	so.on_hex_clean(HOME, true, report)
	var immediate := GameState.get_currency("cubes").to_float()
	assert_almost_eq(float(report["bonus"]), immediate - before, 0.001)
	assert_true(report.has("pending_clean"), "a dispatched worker credits its own yard")
	GameState.orbit["hex_levels"] = (so.w.get("hex_levels") as HexLevels).persist()
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	so.w = _loaded_garden()
	report = crew._hub_log(AWAY)
	if read:
		assert_ne(so.crews.take_return_report(AWAY), "")
	var levels := so.w.get("hex_levels") as HexLevels
	levels.step(2.0)
	var after := GameState.get_currency("cubes").to_float()
	assert_almost_eq(after - immediate, float(levels.level_def(1)["reward"]["cubes"]), 0.001)
	assert_false(report.has("pending_clean"))
	assert_eq(so.crews.take_return_report(HOME), "")
	if not read:
		assert_almost_eq(float(report["bonus"]), after - before, 0.001)
		assert_ne(so.crews.take_return_report(AWAY), "")
	assert_eq(so.crews.take_return_report(AWAY), "")
	assert_eq(GameState.get_currency("cubes").to_float(), after)


func test_landing_registers_only_complete_land_for_regrowth_without_a_second_reward() -> void:
	var world := _loaded_garden()
	var globe := OrbitPlanet.new()
	world.add_child(globe)
	globe.grid = grid
	globe.cells = crew.cells
	globe.field = crew.field
	var orbit := OrbitCrews.new()
	world.add_child(orbit)
	orbit.setup(globe)
	orbit.crew = crew
	lumi.global_position = crew.surface.ground(grid.centers[AWAY])
	crew.spawn("scoopie", 0, HOME, HOME)
	var before := GameState.get_currency("cubes").to_float()
	var seconds := 1.5 * SphereWork.UNITS_PER_CELL / CrewRate.unit_rate("scoopie", 0)
	var result := orbit.catch_up(seconds)
	assert_eq(result["cells"], 1, "one whole hex and half the next")
	assert_eq(result["cleaned_land"], PackedInt32Array([HOME]), "the completed land ID reaches the garden")
	assert_eq(world.hex_levels.level_of(HOME), 1)
	assert_eq(crew.cells.level[HOME], 1)
	var saved := Marshalls.base64_to_raw(world.hex_levels.persist()["levels"])
	assert_eq(saved[HOME], 1, "a save before the next garden tick keeps the clean cell")
	world.garden._auto_step(3.0)
	assert_true(world.garden.auto_rate.has(HOME), "the garden now checks the robot's hex")
	assert_eq(world.garden.auto_rate.size(), 1, "a half-cleaned hex cannot start growing")
	world.hex_levels.step(1.0)
	assert_eq(GameState.get_currency("cubes").to_float(), before, "the arrival payout is separate")


func test_locker_perk_refreshes_parked_and_sweeping_robots_immediately() -> void:
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	YardBuilds.mark_built("locker")
	GameState.flags["tier_scoopie"] = 1  # a Mk I is too rusty to paint: its design and the bonus wait
	var local := crew.spawn("scoopie", 1, HOME, HOME)
	var far := crew.spawn("scoopie", 1, AWAY, AWAY)
	var bot: SphereBot = local["bot"]
	var cruising := bot.speed
	local["spd0"] = cruising
	bot.speed = 0.6
	assert_true(RobotDesign.set_theme(fleet,"scoopie","aurora"))
	assert_almost_eq(float(far.rec.speed),cruising*1.02,0.001)
	assert_almost_eq(float(local.spd0),cruising*1.02,0.001)
	assert_almost_eq(bot.speed,0.6,0.001)
	Designs.set_looks_only(true)
	assert_almost_eq(float(far.rec.speed),cruising,0.001)
	assert_almost_eq(float(local.spd0),cruising,0.001)


## Every Continue used to clean a block or more, and pay for it, before the loading screen was gone.
func test_woken_bases_clean_and_earn_nothing_behind_a_loading_screen() -> void:
	GameState.orbit = {}
	var keepers := BaseKeepers.new()
	var levels := HexLevels.new()
	var was: bool = Loader.active
	Loader.active = true
	keepers._process(1.0)
	levels._process(0.25)
	assert_eq(keepers._t, 0.0, "a base waits for the world to show")
	assert_eq(levels._tick, 0.0, "so does the garden pay")
	Loader.active = false
	keepers._process(1.0)
	levels._process(0.25)
	assert_eq(keepers._t, 1.0, "then it works as before")
	assert_eq(levels._tick, 0.25)
	Loader.active = was
	keepers.free()
	levels.free()
