extends GutTest
## Crew assignments, saved cargo, and a real bale claimed between visual updates.

const HOME := 100
const AWAY := 3000

var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var flags: Dictionary
var currencies: Dictionary
var stats: Dictionary
var upgrades: Dictionary
var income: Array[Vector2]


class HaulYard extends Node3D:
	var launching := false
	var _cubes_root := Node3D.new()
	var depot := Depot.new()
	var fleet: SphereFleet


class CrewBay extends Node:
	var patch: Patch
	var fleet: SphereFleet
	var objectives: Objectives
	var orbit: SliceOrbit


class HireOrder extends Objectives:
	func bench_row() -> Array:
		return ["bots", "build_scoopie"]


class SavingCard extends Objectives:
	var task := {"id": "rocket_tier_3"}
	var bill: Dictionary

	func current() -> Dictionary:
		return task

	func step_price(_shown: Dictionary = {}) -> Dictionary:
		return bill


class PartnerCard extends Objectives:
	func _ready() -> void:
		pass  # Use one known story step. Keep normal frame and quote handling.

	func bay_point() -> Variant:
		return Vector3(8.0, 0.0, 4.0)


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)


func before_each() -> void:
	flags = GameState.flags
	currencies = GameState.currencies
	stats = GameState.stats
	upgrades = GameState.upgrades
	GameState.upgrades = {}
	income = GameState._income_log
	GameState._income_log = []
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.from_float(0.0)}
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])


func after_each() -> void:
	GameState.flags = flags
	GameState.currencies = currencies
	GameState.stats = stats
	GameState.upgrades = upgrades
	GameState._income_log = income


func test_repeating_default_mix_pairs_and_balances_haulers_at_each_base() -> void:
	var sites: Array = []
	crew.hubs = PackedInt32Array([HOME, AWAY, 5000, 8000])
	for h: int in crew.hubs:
		sites.append({"cell": h})
	var mix: Dictionary = BotFabricator.cfg()["default_mix"]
	var made: Dictionary = {}
	var allowed: Array[String] = ["scoopie", "haulbug"]
	for i: int in 48:
		var kind := BotFabricator.next_type(mix, made, allowed)
		BotFabricator.spawn_on_globe(crew, sites, kind, 0)
		made[kind] = int(made.get(kind, 0)) + 1
	assert_eq(made, {"scoopie": 36, "haulbug": 12})
	for h: int in crew.hubs:
		var haulers := 0
		for u: Dictionary in crew.hub_robots(h):
			if u["role"] == "haul":
				haulers += 1
		assert_eq(haulers, 3, "three haulers at base %d" % h)
		assert_eq(crew.hub_robots(h).size(), 12, "and nine cleaners")


func test_bay_reports_the_actual_destination_and_last_three_workers_after_reload() -> void:
	var fab: BotFabricator = add_child_autofree(BotFabricator.new())
	fab.set_process(false)
	var sites := [{"cell": HOME}, {"cell": 101}, {"cell": AWAY}]
	var available := [sites.front(), sites.back()]
	var report: Control = add_child_autofree(BenchBots.Deliveries.new(fab))
	assert_false(report.visible)
	crew.spawn("scoopie", 0, AWAY, AWAY)
	for kind: String in ["haulbug", "scoopie", "haulbug", "scoopie"]:
		assert_true(BotFabricator.spawn_on_globe(crew, available, kind, 0, fab._record_delivery.bind(sites)))
		fab.robot_made.emit(kind)
		var newest: Dictionary = BotFabricator.state("verdance").deliveries[0]
		assert_eq(newest.name, crew.robots().back().name)
		assert_eq(newest.type, kind)
		assert_eq(sites[newest.site].cell, crew.robots().back().hub)
		if crew.robots().size() == 2:
			assert_eq(newest.site, 2, "the destination indexes the full map, including sleeping bases")
	assert_true(report.visible)
	assert_eq(report.get_child_count(), 4, "one heading and three deliveries")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var saved: Array = BotFabricator.state("verdance").deliveries
	assert_eq(saved.size(), 3)
	assert_eq(saved[0].name, crew.robots().back().name)
	var restored: Control = add_child_autofree(BenchBots.Deliveries.new(fab))
	assert_eq(restored.get_child_count(), 4)
	await get_tree().process_frame  # Retire the replaced delivery rows.


func test_fabricator_skips_taken_names_without_changing_saved_workers_or_slots() -> void:
	var fab: BotFabricator = add_child_autofree(BotFabricator.new())
	fab.set_process(false)
	var sites := [{"cell": HOME}]
	# Garden Row already had Fuse-11 when the Fabricator sent the
	# driver in slot 11 to Landing Yard. Include an old duplicate too.
	var saved_names := {5: "Fuse-11", 6: "Fuse-12", 8: "Fuse-11"}
	for i: int in 11:
		crew.spawn("haulbug", 0, AWAY, AWAY, saved_names.get(i, "Crew-%d" % i))
	assert_true(BotFabricator.spawn_on_globe(crew, sites, "haulbug", 0, fab._record_delivery.bind(sites)))
	var slip: Dictionary = BotFabricator.state("verdance").deliveries[0]
	assert_eq(slip.name, "Fuse-13")
	assert_eq(slip.slot, 11)
	assert_eq(crew.spawn("scoopie", 0, HOME).name, "Grommet-12", "one serial per worker")
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	assert_eq(crew.units[5].name, "Fuse-11")
	assert_eq(crew.units[8].name, "Fuse-11", "Continue preserves old duplicates")
	assert_true(is_same(fab._delivery_worker(crew, slip), crew.units[11]))


func test_bay_hire_uses_a_free_name_across_yards_without_rerolling() -> void:
	Research.grant("salvage_logic")
	GameState.currencies = {"cubes": BigNum.from_float(1000.0), "parts": BigNum.from_float(100.0)}
	crew.max_near = 0
	var fleet := _fleet_at(HOME)
	seed(4471)
	var stem := Fleet.NAMES[randi() % Fleet.NAMES.size()]
	var serial := randi() % 100
	var following := randi()
	crew.spawn("haulbug", 0, AWAY, AWAY, "%s-%02d" % [stem, serial])
	watch_signals(EventBus)
	seed(4471)
	var hire := fleet.build("scoopie", crew.focus.global_position)
	assert_eq(randi(), following, "a name collision consumes no extra random draws")
	assert_not_null(hire)
	var expected := "%s-%02d" % [stem, serial + 1]
	assert_eq(crew.units[1].name, expected)
	assert_eq(hire.robot_name, expected)
	assert_signal_emitted_with_parameters(EventBus, "robot_built", [expected])
	await get_tree().process_frame  # The Bay frees its temporary receipt on the next frame.
	assert_false(is_instance_valid(hire))


func test_fabricated_hauler_joins_distant_scoopie_and_sells_its_bales() -> void:
	crew.spawn("scoopie", 0, AWAY, AWAY)
	BotFabricator.spawn_on_globe(crew, [{"cell": HOME}, {"cell": AWAY}], "haulbug", 0)
	assert_true(crew.hub_robots(HOME).is_empty())
	crew.run_far(180.0, 0.5)
	assert_gt(float(crew.hub_log[AWAY]["cubes"]), 0.0)


func test_haul_only_base_waits_for_a_cleaner_then_works_independently() -> void:
	crew.spawn("haulbug", 0, AWAY, AWAY)
	var junk := crew.cells.junk[AWAY]
	crew.run_far(30.0, 0.5)
	assert_eq(crew.cells.junk[AWAY], junk)
	assert_eq(crew.cashed, 0.0)
	BotFabricator.spawn_on_globe(crew, [{"cell": HOME}, {"cell": AWAY}], "scoopie", 0)
	assert_true(crew.hub_robots(HOME).is_empty())
	crew.run_far(180.0, 0.5)
	assert_gt(crew.cashed, 0.0)


func test_travel_readout_distinguishes_waiting_crew_from_working_cleaners() -> void:
	crew.cells.junk.fill(0.0)
	crew.spawn("scoopie", 0, AWAY, AWAY)
	crew.spawn("haulbug", 0, AWAY, AWAY)
	crew.run_far(2.0, 0.5)
	var summary := crew.hub_summary(AWAY)
	assert_eq(str(summary["text"]), tr("%d waiting") % 2)
	assert_eq(float(summary["active_hexes_per_hour"]), 0.0)
	assert_gt(float(summary["hexes_per_hour"]), 0.0, "the bay still knows the crew's capacity")
	crew.cells.set_junk(AWAY, 1.0)
	crew.run_far(2.0, 0.5)
	summary = crew.hub_summary(AWAY)
	assert_true(str(summary["text"]).contains(tr("%d working, %d waiting") % [1, 1]))
	assert_eq(float(summary["active_hexes_per_hour"]), float(summary["hexes_per_hour"]))


func test_first_unclaimed_bale_explains_an_unstaffed_yard_across_all_three_views() -> void:
	crew.hubs.append(5000)
	crew.spawn("scoopie", 0, 5000, 5000)
	crew.spawn("haulbug", 0, 5000, 5000)
	crew.spawn("scoopie", 0, AWAY, AWAY)
	crew.run_far(33.0, 0.5)
	assert_eq(crew.bales_waiting(AWAY), 1)
	assert_eq(crew.hub_summary(AWAY).delivery, "", "no advice before the plans arrive")
	Research.grant("haul_rig")
	var note := tr_n("%d bale · no Haul Bug", "%d bales · no Haul Bug", 1) % 1
	var summary := crew.hub_summary(AWAY)
	assert_true(str(summary.text).contains(note))
	assert_eq(summary.working, 1, "the cleaner still works")
	assert_gt(float(summary.active_hexes_per_hour), 0.0)
	assert_eq(crew.hub_summary(5000).delivery, "")
	var other := CommandOverlay.other_bases(crew, HOME)
	assert_true(str(other[1].text).contains(note), "the smaller crew needing attention comes first")
	assert_eq(other[1].col, BotBadge.AMBER)
	assert_false(str(other[2].text).contains(note))
	var fleet := _fleet_at(AWAY)
	assert_true(BenchBots.counter(fleet).contains(note.to_upper()))
	crew.max_near = 0
	crew.spawn("haulbug", 0, AWAY, AWAY)
	assert_eq(crew.hub_summary(AWAY).delivery, "", "no alarm with a local hauler")
	assert_false(BenchBots.counter(fleet).contains(note.to_upper()))
	crew.run_far(30.0, 0.5)
	assert_gt(float(crew.hub_log[AWAY].cubes), 0.0)


func test_a_multibot_actually_serving_the_yard_suppresses_missing_haul_advice() -> void:
	Research.grant("haul_rig")
	crew.cells.junk.fill(0.0)
	crew.spawn("multibot", 0, AWAY, AWAY, "Shift", "clean")
	for i: int in 3:
		crew.bales.append({"id": i, "cell": AWAY, "value": 8.0, "claimed": ""})
	crew.run_far(0.5, 0.5)
	assert_gt(crew.bales_waiting(AWAY), 0)
	assert_eq(crew.hub_summary(AWAY).delivery, "")


func test_a_three_digit_backlog_stays_beside_the_fly_button_at_720p(drivers: int = use_parameters([0, 2])) -> void:
	Research.grant("haul_rig")
	crew.spawn("scoopie", 0, AWAY, AWAY)
	for i: int in drivers:
		crew.spawn("haulbug", 0, AWAY, AWAY)
	for i: int in 112:
		crew.bales.append({"id": i, "cell": AWAY, "claimed": ""})
	var summary := crew.hub_summary(AWAY)
	assert_true(str(summary.delivery).contains("112"))
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	add_child_autofree(view)
	var yard: HubPurpose = autofree(HubPurpose.new())
	yard.so = autofree(SliceOrbit.new())
	yard.so.crews = autofree(OrbitCrews.new())
	yard.so.crews.crew = crew
	yard.sm = autofree(SiteManager.new())
	yard.sm.sites.resize(10)
	yard.sm.sites[9] = {"cell": AWAY}
	var picker := RocketPicker.new()
	view.add_child(picker)
	var row := {"site": 9, "name": "Garden Row", "km": 1.6, "state": tr("Awake: %s%% clean") % "43", "robots": yard.crew_line(9)}
	picker.entries_fn = func() -> Array: return [row]
	picker._root.visible = true
	picker._rebuild()
	await wait_physics_frames(3)
	var screen := view.get_visible_rect().grow(1.0)
	var fly := picker._first.get_global_rect()
	assert_true(screen.encloses(fly))
	var found := false
	for text: Label in picker._list.find_children("*", "Label", true, false):
		if not text.text.contains(summary.delivery):
			continue
		found = true
		assert_true(screen.encloses(text.get_global_rect()))
		assert_false(text.get_global_rect().intersects(fly))
		assert_lte(text.get_combined_minimum_size().x, text.size.x + 1.0)
	assert_true(found)
	var other: Dictionary = CommandOverlay.other_bases(crew, HOME)[1]
	if drivers > 0:
		assert_string_contains(other.text, "Haulers 2")
		assert_string_contains(other.text, "112 bales waiting")
	else:
		assert_string_contains(other.text, "no Haul Bug")
	var font := picker._root.get_theme_default_font()
	var width := font.get_string_size(other.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(other.size)).x
	assert_lt(width + 54.0, screen.size.x * 0.5, "the command card stays in the left half")


func test_paid_pickup_upgrade_reaches_every_base_for_one_purchase() -> void:
	var old := GameState.upgrades
	GameState.upgrades = {}
	GameState.currencies = {"cubes": BigNum.from_float(1000.0)}
	var first := crew.spawn("scoopie", 0, HOME, HOME)
	var second := crew.spawn("scoopie", 0, AWAY, AWAY)
	crew.spawn("haulbug", 0, AWAY, AWAY)
	var fleet := _fleet_at(AWAY)
	var item := _build_row(fleet, "bot_scoopie_scoop_rate")
	var before := CrewTalk.hexes_per_hour(first)
	assert_eq(item.desc, tr_n("Upgrades %d robot on this planet", "Upgrades %d robots on this planet", 2) % 2)
	assert_true(item.act.call())
	assert_eq(GameState.get_currency("cubes").to_float(), 1000.0 - float(item.price.cubes))
	assert_gt(CrewTalk.hexes_per_hour(first), before)
	assert_eq(CrewTalk.hexes_per_hour(first), CrewTalk.hexes_per_hour(second))
	var third := crew.spawn("scoopie", 0, HOME, HOME)
	assert_eq(CrewTalk.hexes_per_hour(first), CrewTalk.hexes_per_hour(third))
	GameState.upgrades = old


func test_fabricated_multibot_fills_the_missing_hauler_job() -> void:
	crew.spawn("scoopie", 0, AWAY, AWAY)
	BotFabricator.spawn_on_globe(crew, [{"cell": HOME}, {"cell": AWAY}], "multibot", 0)
	assert_eq(int(crew.units[1]["hub"]), AWAY)
	assert_eq(str(crew.units[1]["role"]), "haul")


func test_bot_bay_fills_the_last_cleaner_slot_before_assigning_haul() -> void:
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	for i: int in range(fleet.crew_cap() - 1):
		crew.spawn("scoopie", 0, HOME, HOME)
	var cleaner := fleet.spawn_kit("multibot", "Kit-1")
	var hauler := fleet.spawn_kit("multibot", "Kit-2")
	assert_eq(str(cleaner["role"]), "clean")
	assert_eq(str(hauler["role"]), "haul")


func _fleet_at(hub: int) -> SphereFleet:
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = crew.surface.ground(grid.centers[hub])
	crew.focus = lumi
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	return fleet


func _build_row(fleet: Fleet, row_id: String) -> Dictionary:
	for row: Dictionary in BenchBots.rows(fleet, func() -> Vector3: return crew.focus.global_position):
		if row["id"] == row_id:
			return row
	return {}


func test_far_bay_offers_a_cleaner_then_local_haul_only_after_unlock() -> void:
	Research.grant("salvage_logic")
	GameState.currencies = {"cubes": BigNum.from_float(10000), "parts": BigNum.from_float(1000)}
	var fleet := _fleet_at(AWAY)
	for k: int in fleet.crew_cap():
		crew.spawn("scoopie", 0, HOME, HOME)
	crew.spawn("haulbug", 0, HOME, HOME)
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_scoopie"])
	assert_true(BenchBots.counter(fleet).contains("%s 0/%d" % [tr("Cleaners").to_upper(), fleet.crew_cap()]))
	assert_false(BenchBots.counter(fleet).contains(tr("Haulers").to_upper()))
	var cleaner: Dictionary = _build_row(fleet, "build_scoopie")
	assert_true(cleaner["act"].call())
	assert_true(BenchBots.opening_row(fleet, []).is_empty(), "locked Haul Bug is never suggested")
	Research.grant("haul_rig")
	assert_eq(BenchBots.opening_row(fleet, ["bots", ""]), ["bots", "build_scoopie"], "second cleaner mission wins")
	assert_eq(BenchBots.mission_row(fleet, {"type": "robot", "key": "skimmer"}), ["bots", "build_skimmer"])
	assert_eq(BenchBots.mission_row(fleet, {"type": "tier", "key": "any"}), ["bots", "tier_scoopie"])
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_haulbug"])
	var haul: Dictionary = _build_row(fleet, "build_haulbug")
	assert_true(haul["act"].call())
	assert_true(BenchBots.opening_row(fleet, []).is_empty(), "a balanced bay keeps the player's selected row")
	assert_eq(fleet.crew_size("clean"), 1)
	assert_eq(fleet.crew_size("haul"), 1)
	assert_true(BenchBots.counter(fleet).contains("%s 1/%d" % [tr("Haulers").to_upper(), fleet.crew_cap()]))
	var hint := CrewTalk.pile_line(crew, AWAY)
	for i: int in CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER:
		crew.bales.append({"id": i, "cell": AWAY, "claimed": ""})
	assert_eq(_build_row(fleet, "build_haulbug").desc, hint)
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_haulbug"])
	var balance: BigNum = GameState.currencies["parts"]
	GameState.currencies["parts"] = BigNum.zero()
	assert_ne(_build_row(fleet, "build_haulbug").desc, hint, "no purchase advice if short of Parts")
	GameState.currencies["parts"] = balance
	crew.focus.global_position = crew.surface.ground(grid.centers[HOME])
	assert_ne(_build_row(fleet, "build_haulbug").desc, hint, "a different base has its own workload")
	crew.bales.clear()
	var full: Dictionary = _build_row(fleet, "build_scoopie")
	assert_eq(ListDetail.block_reason(full), fleet.build_block_reason("scoopie"), "the blocked row says crew full")
	assert_eq(fleet.crew_size("clean"), fleet.crew_cap())
	await get_tree().process_frame


func _staffed_bay() -> SphereFleet:
	crew.set_process(false)
	Research.grant("salvage_logic")
	Research.grant("haul_rig")
	GameState.flags["tier_haulbug"] = 2
	GameState.upgrades = {"bot_haulbug_speed": 1, "bot_haulbug_carry": 1}
	GameState.currencies = {"cubes": BigNum.from_float(500), "parts": BigNum.zero()}
	var yard := CrewBay.new()
	add_child_autofree(yard)
	yard.fleet = _fleet_at(AWAY)
	crew.world = yard
	crew.spawn("scoopie", 0, AWAY, AWAY)
	crew.spawn("haulbug", 2, AWAY, AWAY)
	crew.spawn("haulbug", 2, HOME, HOME)
	return yard.fleet


func _waiting(here: int, count: int) -> void:
	for i: int in count:
		crew.bales.append({"id": crew.bales.size() + 1, "cell": here, "claimed": ""})


func test_builder_routes_a_driver_to_a_real_backlog_after_pairing_the_new_yard() -> void:
	var sites := [{"cell": HOME}, {"cell": AWAY}]
	Research.grant("haul_rig")
	crew.spawn("scoopie", 0, AWAY, AWAY)
	for kind: String in ["scoopie", "scoopie", "haulbug"]:
		crew.spawn(kind, 0, HOME, HOME)
	_waiting(HOME, CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER)
	assert_true(CrewTalk.needs_hauler(crew, HOME))
	BotFabricator.spawn_on_globe(crew, sites, "haulbug", 0)
	assert_eq(crew.robots().back().hub, AWAY, "the lone cleaner gets a partner first")
	BotFabricator.spawn_on_globe(crew, sites, "haulbug", 0)
	assert_eq(crew.robots().back().hub, HOME, "unclaimed loads outweigh the smaller crew")
	_waiting(HOME, CrewTalk.PILE_PER_HAULER)
	crew.bales.back().claimed = "Tin"
	assert_false(CrewTalk.needs_hauler(crew, HOME))
	BotFabricator.spawn_on_globe(crew, sites, "haulbug", 0)
	assert_eq(crew.robots().back().hub, AWAY, "claimed bales do not pull another driver")


func test_dispatch_compares_reachable_backlogs_per_driver(kind: String = use_parameters(["haulbug", "multibot"])) -> void:
	var sites := [{"cell": HOME}, {"cell": AWAY}]
	Research.grant("haul_rig")
	for hub: int in [HOME, AWAY]:
		crew.spawn("scoopie", 0, hub, hub)
		crew.spawn("haulbug", 0, hub, hub)
	crew.spawn("multibot", 0, AWAY, AWAY, "", "haul")
	var pile := CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER
	_waiting(HOME, pile)
	_waiting(AWAY, 2 * pile + 1)
	var busy := {"hub": AWAY, "role": "haul"}
	var small := {"hub": HOME, "role": "haul"}
	assert_eq(BotFabricator.dispatch_target(crew, sites, kind), busy, "even half a bale more per driver breaks the tie")
	assert_eq(crew.bales_waiting(AWAY), 2 * pile + 1, "a preview does not claim work")
	crew.bales.back().claimed = "Tin"
	assert_eq(BotFabricator.dispatch_target(crew, sites, kind), small, "equal loads prefer the smaller team")
	crew.bales[-2].claimed = "Bolt"
	assert_true(CrewTalk.needs_hauler(crew, AWAY))
	assert_eq(BotFabricator.dispatch_target(crew, sites, kind), small, "more total bales but fewer per driver")
	_waiting(AWAY, 2)
	var target := BotFabricator.dispatch_target(crew, sites, kind)
	assert_eq(target, busy)
	assert_true(BotFabricator.spawn_on_globe(crew, sites, kind, 0))
	var worker: Dictionary = crew.units.back()
	assert_eq({"hub": worker.hub, "role": worker.role}, target)


func test_dispatch_breaks_first_driver_ties_without_counting_stranded_bales() -> void:
	_island_hub()
	for c: int in grid.cells_around(AWAY, 1):
		crew.cells.state[c] = 1
	var island := grid.cells_around(HOME, 8)[-1]
	crew.cells.state[island] = 1
	crew.cells.state[grid.neighbors(island)[0]] = 1
	var sites := [{"cell": HOME}, {"cell": AWAY}]
	for hub: int in [HOME, AWAY, AWAY]:
		crew.spawn("scoopie", 0, hub, hub)
	_waiting(island, 4)
	_waiting(HOME, 1)
	_waiting(AWAY, 2)
	assert_eq(crew.bales_waiting(HOME), 1)
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, AWAY)
	assert_eq(BotFabricator.dispatch_target(crew, sites, "multibot"), {"hub": AWAY, "role": "haul"})
	crew.planet_id = "ochre"  # [planet-features] the same look at each yard's work on every planet
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, AWAY)
	crew.planet_id = "test_planet"
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, HOME, "without planet data the smaller crew comes first")


func test_dispatch_keeps_real_work_ahead_of_idle_partners_and_preserves_site_order() -> void:
	var sites := [{"cell": HOME}, {"cell": AWAY}]
	crew.cells.junk.fill(0.0)
	for hub: int in [HOME, AWAY]:
		crew.spawn("scoopie", 0, hub, hub)
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, HOME)
	sites.reverse()
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, AWAY, "an idle tie keeps site order")
	crew.spawn("haulbug", 0, HOME, HOME)
	_waiting(HOME, 1)
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, HOME, "the other cleaner has no work")
	_waiting(AWAY, 1)
	assert_eq(BotFabricator.dispatch_target(crew, sites, "haulbug").hub, AWAY, "a working cleaner gets its first partner")


func test_ochres_full_landing_bay_offers_one_affordable_level_for_the_existing_crew() -> void:
	var old := [PlanetCfg.current, GameState.world, GameState.orbit, Input.mouse_mode]
	PlanetCfg.current = "ochre"
	GameState.world = {"hub_level": 1}
	GameState.orbit = {}
	crew.set_process(false)
	crew.planet_id = "ochre"
	var fleet := _fleet_at(HOME)
	# A save from before 26 Dec 2026, with the landing crew of then.
	Homeward.apply_kit({"robots": ["scoopie", "scoopie", "haulbug", "scoopie"], "cubes": 4000, "parts": 400, "research_tier": 3})
	for type: String in GameState.flags["late_start_robots"]:
		crew.spawn(type, 0, HOME, HOME)
	var yard := CrewBay.new()
	add_child_autofree(yard)
	yard.fleet = fleet
	assert_has(Research.check_story(yard), "haul_rig", "the arriving driver brings its plans")
	const ID := "bot_scoopie_scoop_rate"
	GameState.flags["bench_tier"] = 2
	GameState.flags["arrival_crew_levels"] = {ID: 1}
	GameState.upgrades[ID] = 1
	assert_eq(fleet.crew_size("clean"), fleet.crew_cap())
	assert_eq(_build_row(fleet, "build_scoopie").state, "busy")
	var price := Economy.upgrade_cost(ID).to_float()
	var reserve := float(HubPlan.wake_cost("ochre").cubes) + float(FarYard.cost("ochre", "bench").cubes) \
			+ float(FarYard.cost("ochre", "bot_bay").cubes)
	GameState.currencies.cubes = BigNum.from_float(reserve + price - 1)
	assert_eq(BenchBots.opening_row(fleet, []), [], "keep the bench, the robot bay and the Wheel funded")
	GameState.currencies.cubes = BigNum.from_float(reserve + price)
	var order := ["bots", "build_sand_sifter"]
	assert_eq(BenchBots.opening_row(fleet, order), order)
	HubPlan.state(1).woken = true
	assert_eq(BenchBots.opening_row(fleet, []), [], "the first wake ends the landing suggestion")
	HubPlan.state(1).woken = false
	_waiting(HOME, CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER)
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_haulbug"], "deliveries come first")
	crew.bales.clear()
	var screen := UpgradesScreen.new()
	screen.solo = "bots"
	screen.fleet = fleet
	add_child_autofree(screen)
	screen.open_screen()
	var list := screen._panel as ListDetail
	assert_eq(list._sel, ID)
	var offer := list._find(ID)
	assert_eq(offer.table.back(), [tr("Levels from earlier crews"), "+1"])
	assert_eq(offer.price, {"cubes": price})
	assert_true(list.select_id("build_haulbug"))
	screen.close_screen()
	screen.open_screen()
	assert_eq(list._sel, "build_haulbug", "keep the pilot's own choice")
	var before := CrewRate.unit_rate("scoopie", 0)
	assert_true(offer.act.call())
	assert_gt(CrewRate.unit_rate("scoopie", 0), before)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), reserve, 0.000001)
	GameState.currencies.cubes = BigNum.from_float(5000.0)
	assert_eq(BenchBots.opening_row(fleet, []), [], "no second suggestion after a local purchase")
	screen.close_screen()
	await get_tree().process_frame
	PlanetCfg.current = old[0]
	GameState.world = old[1]
	GameState.orbit = old[2]
	Input.mouse_mode = old[3]


func _builder_yard() -> CrewBay:
	crew.set_process(false)
	var yard := CrewBay.new()
	add_child_autofree(yard)
	yard.fleet = _fleet_at(AWAY)
	yard.fleet.world = yard
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.globe = autofree(OrbitPlanet.new())
	yard.orbit.globe.spec = GlobeSpec.of("verdance")
	GameState.flags["bench_tier"] = 2
	GameState.flags["fabricator_unlocked"] = true
	Research.grant("salvage_logic")
	Research.grant("haul_rig")
	crew.spawn("scoopie", 0, AWAY, AWAY)
	GameState.currencies = {"cubes": BigNum.from_float(50000), "parts": BigNum.from_float(1000)}
	return yard


func test_new_fabricator_opens_once_at_an_existing_bay_after_the_mission() -> void:
	var mode := Input.mouse_mode
	var yard := _builder_yard()
	var bay := UpgradesScreen.new()
	bay.solo = "bots"
	bay.fleet = yard.fleet
	add_child_autofree(bay)
	bay.open_screen()
	var list := bay._panel as ListDetail
	assert_eq(list._sel, "build_haulbug")
	bay.close_screen()
	assert_true(BotFabricator.build(yard))
	var fab := BotFabricator.of(yard)
	var cubes := GameState.get_currency("cubes").to_float()
	var parts := GameState.get_currency("parts").to_float()
	var bench := UpgradesScreen.new()
	bench.fleet = yard.fleet
	add_child_autofree(bench)
	bench.open_screen()
	bench.close_screen()
	yard.orbit.globe.spec = GlobeSpec.of("ochre")
	bay.open_screen()
	assert_eq(list._sel, "build_haulbug", "a visit elsewhere leaves the introduction on Verdance")
	bay.close_screen()
	yard.orbit.globe.spec = GlobeSpec.of("verdance")
	yard.objectives = autofree(HireOrder.new())
	bay.open_screen()
	assert_eq(list._sel, "build_scoopie", "an explicit order takes priority")
	bay.close_screen()
	yard.objectives = null
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	bay.open_screen()
	assert_eq(list._sel, "fabricator")
	assert_true(list._d_custom is FabricatorPanel)
	assert_true(fab.paused())
	assert_true(fab.protected_funds())
	assert_eq(GameState.get_currency("cubes").to_float(), cubes)
	assert_eq(GameState.get_currency("parts").to_float(), parts)
	bay.close_screen()
	bay.open_screen()
	assert_eq(list._sel, "build_haulbug", "the next visit resumes ordinary local advice")
	bay.close_screen()
	await get_tree().process_frame
	Input.mouse_mode = mode


func test_starting_the_line_elsewhere_retires_the_fabricator_introduction() -> void:
	var yard := _builder_yard()
	assert_true(BotFabricator.build(yard))
	var fab := BotFabricator.of(yard)
	assert_same(BotFabricator.pending_intro(yard), fab)
	fab.set_paused(false)
	fab.set_paused(true)
	assert_null(BotFabricator.pending_intro(yard))


func test_ready_driver_can_be_the_second_robot_without_requiring_one(choose_driver: bool = use_parameters([true, false])) -> void:
	crew.set_process(false)
	var yard := CrewBay.new()
	add_child_autofree(yard)
	yard.fleet = _fleet_at(HOME)
	yard.fleet.world = yard
	var ob := PartnerCard.new()
	yard.objectives = ob
	ob.world = yard
	ob.revealed = true
	ob.chain = [{"id": "robot2", "type": "robot", "key": "any", "target": 2}]
	ob.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(ob)
	Research.grant("salvage_logic")
	GameState.flags["bench_tier"] = 2
	GameState.currencies = {"cubes": BigNum.from_float(425), "parts": BigNum.from_float(60)}
	crew.spawn("scoopie", 0, HOME, HOME)
	_waiting(HOME, 33)
	assert_eq(crew.bales_waiting(HOME, 6), 6)
	assert_eq(crew.bales_waiting(HOME), 33, "the advice threshold doesn't cap the live counter")
	assert_eq(ob.step_price(), _build_row(yard.fleet, "build_scoopie").price, "the cleaner comes first until plans arrive")
	Research.grant("haul_rig")
	await get_tree().process_frame
	var shown := ob.current()
	assert_eq(shown.key, "any")
	assert_eq(ob.step_target(shown).pos, ob.bay_point())
	assert_eq(ObjectiveCard.picture_of(shown), "haulbug")
	assert_true(ObjectiveCard.why_stays(ob, shown))
	assert_string_contains(Objectives.texts(shown)[1], "Haul Bug")
	assert_eq(BenchBots.opening_row(yard.fleet, ob.bench_row()), ["bots", "build_haulbug"])
	assert_eq(BenchBots.opening_row(yard.fleet, ["bots", ""]), ob.bench_row())
	assert_eq(ob.step_price(shown), _build_row(yard.fleet, "build_haulbug").price)
	assert_false(ob.chain.front().has("_partner"))
	yard.patch = autofree(Patch.new())
	yard.patch.carried.append(autofree(JunkCube.new()))
	var loaded := ob.current()
	assert_eq(ob.step_target(loaded).to, "depot")
	assert_eq(ob.step_price(loaded), ob.step_price(shown))
	assert_eq(ob.bench_row(), ["bots", "build_haulbug"])
	yard.patch.carried.clear()
	assert_eq(ob.step_target(ob.current()).pos, ob.bay_point())
	GameState.currencies = {"cubes": BigNum.from_float(603), "parts": BigNum.from_float(76)}
	await get_tree().process_frame
	assert_false(ob.current().has("_partner"), "sales can now cover both workers")
	assert_eq(ob.step_price(), _build_row(yard.fleet, "build_scoopie").price)
	GameState.currencies = {"cubes": BigNum.from_float(425), "parts": BigNum.from_float(60)}
	await get_tree().process_frame
	assert_eq(ob.current().get("_partner"), "haulbug")
	var row := _build_row(yard.fleet, "build_haulbug" if choose_driver else "build_scoopie")
	assert_true(row.act.call())
	assert_eq(ob.value_of(shown), 2.0)
	assert_eq(ob.value_of({"type": "robot", "key": "haulbug"}), 1.0 if choose_driver else 0.0)
	assert_eq(ob.value_of({"type": "robot", "key": "scoopie"}), 1.0 if choose_driver else 2.0)
	assert_true(ob.step_price().is_empty(), "an immediate purchase invalidates the same-frame suggestion")
	await get_tree().process_frame


func test_second_robot_keeps_the_cleaner_without_a_payable_local_backlog() -> void:
	Research.grant("salvage_logic")
	Research.grant("haul_rig")
	GameState.flags["bench_tier"] = 2
	var fleet := _fleet_at(HOME)
	crew.spawn("scoopie", 0, HOME, HOME)
	_waiting(HOME, CrewTalk.PILE_NO_HAULER)
	for price: Array in [[399, 60], [425, 39], [603, 76]]:
		GameState.currencies = {"cubes": BigNum.from_float(price[0]), "parts": BigNum.from_float(price[1])}
		assert_false(BenchBots.driver_as_partner(fleet), "the driver is short or both are funded")
	GameState.currencies = {"cubes": BigNum.from_float(425), "parts": BigNum.from_float(60)}
	assert_true(BenchBots.driver_as_partner(fleet))
	crew.bales[0].claimed = "Tin"
	assert_false(BenchBots.driver_as_partner(fleet))
	crew.bales[0].claimed = ""
	crew.focus.global_position = crew.surface.ground(grid.centers[AWAY])
	assert_false(BenchBots.driver_as_partner(fleet))


func test_busy_bay_distinguishes_one_bale_a_backlog_and_full_slots() -> void:
	var fleet := _staffed_bay()
	_waiting(HOME, 100)
	_waiting(AWAY, 2)
	crew.bales.back()["claimed"] = "Tin"
	assert_string_contains(BenchBots.counter(fleet), "1 BALE WAITING")
	assert_eq(BenchBots.opening_row(fleet, []), [], "the other yard's queue must not cause an upsell")
	var more := CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER - 1
	_waiting(AWAY, more)
	assert_string_contains(BenchBots.counter(fleet), "%d BALES WAITING" % (more + 1))
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "bot_haulbug_speed"], "an upgrade needs no Parts")
	var order := ["bots", "build_scoopie"]
	assert_eq(BenchBots.opening_row(fleet, order), order, "the mission keeps its requested purchase")
	for i: int in range(1, fleet.crew_cap()):
		crew.spawn("haulbug", 2, AWAY, AWAY)
		_waiting(AWAY, CrewTalk.PILE_PER_HAULER)
	assert_eq(fleet.join_crew("haulbug"), "")
	assert_false(CrewTalk.pile_line(crew, AWAY).contains("One more"))
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "bot_haulbug_speed"])
	GameState.upgrades["bot_haulbug_speed"] = Economy.upgrade_max("bot_haulbug_speed")
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "bot_haulbug_carry"])
	GameState.currencies["cubes"] = BigNum.from_float(499)
	assert_eq(BenchBots.opening_row(fleet, []), [], "no affordable improvement left")


func test_model_and_fleet_rows_quote_real_road_speed_and_whole_bales() -> void:
	var fleet := _staffed_bay()
	var saved := GameState.upgrades.duplicate()
	var speed := _build_row(fleet, "bot_haulbug_speed")
	var fork := _build_row(fleet, "bot_haulbug_carry")
	var model := _build_row(fleet, "tier_haulbug")
	for row: Dictionary in [speed, fork, model]:
		assert_eq(row.table[1], [tr("Speed"), "6 m/s"])
	assert_eq(speed.table[2], [tr("Bales carried"), "12 → 13"])
	assert_string_contains(speed.desc, tr("More bales per trip at the same speed."))
	assert_eq(fork.table[2], [tr("Bales carried"), "12 → 14"])
	# [audit] LOAD_CAP: past 2x the fork, a new Mk only adds its own fork slots (was 12 → 20).
	assert_eq(model.table[2], [tr("Bales carried"), "12 → 14"])
	assert_eq(GameState.upgrades, saved)
	assert_eq(SphereRobotKinds.bale_limit("haulbug", 2), 12)
	var driver := {"name": "Nib", "type": "haulbug", "role": "haul", "tier": 2, "mode": "to_bale", "carry": [1, 1, 1]}
	assert_string_contains(CrewTalk.look_text(fleet.crew, driver), "3/12")
	assert_true(fork.act.call())
	assert_eq(SphereRobotKinds.bale_limit("haulbug", 2), 14)
	driver.mode = "to_depot"
	assert_string_contains(CrewTalk.look_text(fleet.crew, driver), "3/14")
	driver.carry.clear()
	driver.mode = "to_bale"
	assert_false(CrewTalk.look_text(fleet.crew, driver).contains("/14"))
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)


func test_capped_speed_with_no_whole_slot_never_gets_the_queue_recommendation() -> void:
	var fleet := _staffed_bay()
	GameState.flags["tier_haulbug"] = 0
	for u: Dictionary in crew.units:
		u.tier = 0
	# With Salvage Logic, the cheaper seventh motor level leaves
	# the same ten slots. A fourth fork level adds one.
	GameState.upgrades = {"bot_haulbug_speed": 6, "bot_haulbug_carry": 3}
	GameState.currencies["cubes"] = BigNum.from_float(5000)
	_waiting(AWAY, 125)
	var speed := _build_row(fleet, "bot_haulbug_speed")
	assert_eq(speed.table[1][1], "6 m/s")
	assert_eq(speed.table[2][1], "10")
	assert_lt(float(speed.price.cubes), Economy.upgrade_cost("bot_haulbug_carry").to_float())
	assert_string_contains(speed.desc, tr("No extra bale fits at this level."))
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "bot_haulbug_carry"])
	GameState.upgrades["bot_haulbug_carry"] = 5
	GameState.upgrades["bot_haulbug_speed"] = 15
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", "build_haulbug"], "only a hire can add capacity")
	assert_false(str(_build_row(fleet, "bot_haulbug_speed").table).contains("→"))


func test_cleaner_rows_match_the_real_tier_before_and_after_each_purchase(tier: int = use_parameters([0, 2, 3])) -> void:
	var fleet := _staffed_bay()
	GameState.flags["tier_scoopie"] = tier
	var worker: Dictionary = crew.hub_robots(AWAY)[0]
	worker.tier = tier
	GameState.currencies["cubes"] = BigNum.from_float(10000)
	var speed := _build_row(fleet, "bot_scoopie_speed")
	assert_true(speed.act.call())
	if tier == 0:
		assert_eq(speed.table[1], [tr("Travel speed"), "1.76 → 1.97 m/s"], "includes Salvage Logic")
	else:
		assert_eq(speed.table[1], [tr("Travel speed"), "3.40 m/s"])
	assert_eq(speed.table[2][0], tr("Top sweep speed"))
	assert_true(str(speed.table[2][1]).ends_with(BenchLists._num(SphereRobotKinds.stat_speed("scoopie", tier)) + " m/s"))
	for stat: String in ["scoop_rate", "capacity", "efficiency"]:
		var id := "bot_scoopie_" + stat
		var unit: String = Economy.upgrade_defs[id].unit
		var row := _build_row(fleet, id)
		for i: int in 2:
			if i == 1:
				assert_true(row.act.call())
			var value := Economy.robot_stat("scoopie", stat, tier)
			if stat == "scoop_rate":
				value = CrewRate.unit_rate("scoopie", tier)
			elif stat == "capacity":
				value = crew._capacity(worker)
			assert_eq(row.table[1 + i][1], BenchLists._num(value) + unit, id)
		GameState.upgrades[id] = Economy.upgrade_max(id)
		assert_false(str(_build_row(fleet, id).table).contains(tr("Next")))


func test_multibot_motor_quotes_both_jobs_even_while_assigned_to_haul() -> void:
	var fleet := _staffed_bay()
	Research.grant("multibot_blueprint")
	GameState.flags["tier_multibot"] = 2
	var worker := crew.spawn("multibot", 2, AWAY, AWAY, "Scout", "haul")
	var model := _build_row(fleet, "tier_multibot")
	assert_eq(model.table[1], [tr("Speed"), "3.40 m/s"])
	assert_eq(model.table[2], [tr("Bales carried"), "1"], "the new model helps with cleaning only")
	assert_eq(model.table[3][0], tr("Work speed"))
	GameState.flags["tier_multibot"] = 3
	worker.tier = 3
	var row := _build_row(fleet, "bot_multibot_speed")
	assert_eq(row.table[1], [tr("Travel speed"), "3.40 m/s"])
	assert_eq(row.table[2], [tr("Top sweep speed"), "6.40 → 7.17 m/s"])
	assert_eq(row.table[3], [tr("Bales carried"), "1 → 2"])
	assert_true(row.act.call())
	assert_eq(SphereRobotKinds.bale_limit("multibot", 3), 2)


func test_fairground_offers_cheap_remote_haul_only_during_the_long_save_for_stack_works() -> void:
	var old := [CradleMode.profile, GameState.orbit]
	CradleMode.profile = CradleMode.default_profile()
	GameState.orbit = {}
	var fleet := _staffed_bay()
	var yard := crew.world as CrewBay
	fleet.world = yard
	var card: SavingCard = autofree(SavingCard.new())
	yard.objectives = card
	crew.hubs = PackedInt32Array([HOME, 5000, AWAY])
	for site: int in [9, 7, 8, 2]:
		HubPlan.state(site)["woken"] = true
	GameState.flags.rocket_tier = 2
	GameState.upgrades = {}
	card.bill = RocketTiers.next_def().cost
	GameState.currencies = {"cubes": BigNum.from_float(28056), "parts": BigNum.from_float(1944)}
	var limit := CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER
	_waiting(HOME, limit)
	var id := "bot_haulbug_speed"
	var place := HubPlan.hub_name("verdance", 0)
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", id])
	assert_eq(BenchBots.opening_row(fleet, ["bots", "build_scoopie"]), ["bots", "build_scoopie"])
	assert_eq(BenchBots.opening_row(fleet, [], false), [], "keep the chosen row on a repeat visit")
	var row := _build_row(fleet, id)
	assert_string_contains(row.desc, place)
	assert_string_contains(row.desc, CrewTalk.waiting_line(limit))
	assert_eq(row.price, {"cubes": 100.0})
	assert_eq(card.current(), {"id": "rocket_tier_3"})
	crew.bales.back().claimed = "Tin"
	assert_eq(BenchBots.opening_row(fleet, []), [])
	assert_false(_build_row(fleet, id).desc.contains(place))
	crew.bales.back().claimed = ""
	GameState.currencies.cubes = BigNum.from_float(999)
	assert_eq(BenchBots.opening_row(fleet, []), [], "too much of current savings")
	GameState.currencies.cubes = BigNum.from_float(float(card.bill.cubes) * 0.9)
	assert_eq(BenchBots.opening_row(fleet, []), [], "finish saving for Mk III")
	card.task = {"id": "base_5"}
	card.bill = {"cubes": 150000, "parts": 60}
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", id])
	card.task["_launch_work"] = {"cue": "request"}
	assert_eq(BenchBots.opening_row(fleet, []), [])
	card.task.erase("_launch_work")
	HubPlan.state(4)["woken"] = true
	assert_eq(BenchBots.opening_row(fleet, []), [], "Stack Works is already awake")
	CradleMode.profile = old[0]
	GameState.orbit = old[1]


func test_remote_haul_offer_guards_rocket_bill_mission_and_unclaimed_reachable_work() -> void:
	var old := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	var fleet := _staffed_bay()
	var bill: Dictionary = Homeward.next_drive().cost
	var id := "bot_haulbug_speed"
	var price := Economy.upgrade_cost(id).to_float()
	GameState.currencies = {"cubes": BigNum.from_float(float(bill.cubes) + price - 1), "parts": BigNum.from_float(bill.parts)}
	var limit := CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER
	_waiting(HOME, limit)
	assert_eq(BenchBots.opening_row(fleet, []), [], "the drive needs the last cube")
	GameState.currencies["cubes"] = BigNum.from_float(float(bill.cubes) + price)
	crew.bales.back().claimed = "Tin"
	assert_eq(BenchBots.opening_row(fleet, []), [], "the driver has claimed the last bale")
	crew.bales.back().claimed = ""
	crew.bales.back().cell = AWAY
	assert_eq(BenchBots.opening_row(fleet, []), [], "separate yards do not share a pile")
	crew.bales.back().cell = HOME
	assert_eq(BenchBots.opening_row(fleet, ["bots", "tier_scoopie"]), ["bots", "tier_scoopie"])
	assert_eq(BenchBots.opening_row(fleet, []), ["bots", id])
	var ready := _build_row(fleet, id)
	assert_string_contains(ready.desc, HubPlan.hub_name("verdance", 0))
	assert_string_contains(ready.desc, CrewTalk.waiting_line(limit))
	assert_eq(ready.price.cubes, price)
	assert_true(ready.act.call())
	assert_true(Homeward.cost_ok(bill))
	assert_eq(BenchBots.opening_row(fleet, []), [])
	CradleMode.profile = old


func test_command_keeps_a_stranded_cleaner_ahead_of_a_busy_yard_and_shows_actual_cargo() -> void:
	_staffed_bay()
	var third := 8000
	crew.hubs.append(third)
	crew.spawn("scoopie", 0, third, third)
	_waiting(third, 1)
	_waiting(HOME, 134)
	var away := CommandOverlay.other_bases(crew, AWAY)
	assert_string_contains(away[1].text, "no Haul Bug")
	assert_string_contains(away[2].text, "134 bales waiting")
	var driver: Dictionary = crew.hub_robots(AWAY)[1]
	driver.carry = [{"value": 7}, {"value": 8}]
	var helper := crew.spawn("multibot", 0, AWAY, AWAY, "Shift", "clean")
	helper.carry = [{"value": 9}]
	helper.mode = "to_depot"
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.surface = crew.surface
	assert_string_contains(str(CommandOverlay.card_lines(cmd)), "Bales in transit 2")
	assert_string_contains(str(CommandOverlay.card_lines(cmd)), "Bales in transit 1", "a cleaner helping with deliveries")
	assert_eq(crew.bales_waiting(AWAY), 0, "loaded cargo isn't waiting at the scale")


func _bay_press(event: InputEvent) -> void:
	for down: bool in [true, false]:
		var edge := event.duplicate() as InputEvent
		edge.set("pressed", down)
		if edge is InputEventMouseButton:
			edge.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		get_viewport().push_input(edge, true)
		await wait_process_frames(2)


func test_affordable_haul_suggestion_buys_once_by_keyboard_controller_or_mouse(remote: bool = use_parameters([false, true])) -> void:
	var mode := Input.mouse_mode
	var pad := Settings.last_input_pad
	var pointer := UIFeel.pointer_mode()
	var profile := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	var fleet := _staffed_bay()
	var reserve := 0.0
	if remote:
		var bill: Dictionary = Homeward.next_drive().cost
		reserve = float(bill.cubes)
		GameState.currencies["parts"] = BigNum.from_float(bill.parts)
	_waiting(HOME if remote else AWAY, 124)
	var screen := UpgradesScreen.new()
	screen.solo = "bots"
	screen.fleet = fleet
	add_child_autofree(screen)
	screen.layer = 129  # GUT's own output occupies layer 128 and catches mouse input.
	for input: String in ["keyboard", "controller", "mouse"]:
		GameState.currencies["cubes"] = BigNum.from_float(reserve + 500)
		GameState.upgrades["bot_haulbug_speed"] = 1
		screen.open_screen()
		await wait_process_frames(5)
		var menu := screen._panel as ListDetail
		assert_eq(menu._sel, "bot_haulbug_speed", input)
		assert_eq(get_viewport().gui_get_focus_owner(), menu.first_button(), input)
		if remote:
			assert_false(menu._counter.text.contains("124"), "the counter is strictly local")
			assert_string_contains(menu._d_desc.text, "124 bales waiting")
			assert_string_contains(menu._d_desc.text, HubPlan.hub_name("verdance", 0))
			assert_true(menu.detail_fits())
		else:
			assert_string_contains(menu._counter.text, "124 BALES WAITING")
		assert_eq(GameState.level_of("bot_haulbug_speed"), 1)
		menu._did_ms -= ListDetail.REACT_MS + 1
		if input == "keyboard":
			var key := InputEventKey.new()
			key.keycode = KEY_ENTER
			await _bay_press(key)
		elif input == "controller":
			var button := InputEventJoypadButton.new()
			button.button_index = JOY_BUTTON_A
			await _bay_press(button)
		else:
			var buy := menu._d_btn
			var move := InputEventMouseMotion.new()
			move.position = buy.get_global_transform_with_canvas() * (buy.size * 0.5)
			move.global_position = move.position
			get_viewport().push_input(move, true)
			await wait_process_frames(2)
			assert_eq(get_viewport().gui_get_hovered_control(), buy, "the price button is clear")
			var click := InputEventMouseButton.new()
			click.position = move.position
			click.global_position = move.position
			click.button_index = MOUSE_BUTTON_LEFT
			await _bay_press(click)
		assert_eq(GameState.level_of("bot_haulbug_speed"), 2, input)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), reserve + 340.0, 0.001, input)
		assert_eq(menu._sel, "bot_haulbug_speed", "no jump after buying")
		assert_eq(SphereRobotKinds.bale_limit("haulbug", 2), 13)
		screen.close_screen()
		await wait_process_frames(2)
	CradleMode.profile = profile
	Input.mouse_mode = mode
	Settings.last_input_pad = pad
	if UIFeel.get_feel():
		UIFeel.get_feel().pointer = pointer


func test_local_hiring_distinguishes_full_overflow_and_max_level() -> void:
	var old_world := GameState.world
	GameState.world = {"hub_level": 1}
	Research.grant("salvage_logic")
	Research.grant("haul_rig")
	var fleet := _fleet_at(HOME)
	var cap := fleet.crew_cap()
	for i: int in cap:
		crew.spawn("scoopie", 0, HOME, HOME)
	assert_string_contains(fleet.build_block_reason("scoopie"), "upgrade the base")
	BotFabricator.spawn_on_globe(crew, [{"cell": HOME}], "scoopie", 0)
	assert_eq(fleet.crew_size("clean"), cap + 1)
	assert_false(fleet.can_build("scoopie"))
	# [o065] Over the cap below the top level an upgrade still opens room, so the reason says so
	# (was "No room for more robots.", which told the player nothing would help).
	assert_eq(fleet.build_block_reason("scoopie"), "Crew full (%d/%d): upgrade the base" % [cap + 1, cap])
	assert_string_contains(BenchBots.counter(fleet), "CLEANERS %d (FULL)" % (cap + 1))
	assert_string_contains(BenchBots.counter(fleet), "HAULERS 0/%d" % cap)
	var row := _build_row(fleet, "build_scoopie")
	assert_eq(row.table[1][1], "%d (Full)" % (cap + 1))
	assert_eq(row.tag, "FULL")
	assert_eq(row.desc, fleet.build_block_reason("scoopie"))
	assert_eq(row.requires, "")
	assert_eq(row.action, "")
	GameState.world["hub_level"] = (Hub._hub_cfg()["levels"] as Array).size()
	for i: int in fleet.crew_cap() - fleet.crew_size("clean"):
		crew.spawn("scoopie", 0, HOME, HOME)
	assert_eq(fleet.crew_size("clean"), fleet.crew_cap())
	assert_eq(fleet.build_block_reason("scoopie"), "No room for more robots.")
	assert_eq(fleet.join_crew("haulbug"), "haul", "the other job still has room")
	GameState.world = old_world


func test_empty_command_view_uses_the_bay_of_the_base_being_viewed() -> void:
	var orbit: Dictionary = GameState.orbit
	GameState.orbit = {}
	_fleet_at(AWAY)
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.surface = crew.surface
	assert_eq(CommandOverlay.card_lines(cmd)[2]["text"], tr("Build the Bot Bay"))
	BotBay.mark_built("1")
	assert_eq(CommandOverlay.card_lines(cmd)[2]["text"], tr("Build a robot at the Bot Bay"))
	crew.focus.global_position = crew.surface.ground(grid.centers[HOME])
	assert_eq(CommandOverlay.card_lines(cmd)[2]["text"], tr("Build the Bot Bay"))
	GameState.orbit = orbit


func test_old_multibot_between_trips_keeps_hauling_after_continue() -> void:
	crew.spawn("multibot", 0, HOME, HOME)
	var saved := crew.to_dict()
	var r: Dictionary = saved["robots"][0]
	r.erase("role")
	r["log"]["hauled"] = 2.0
	saved["bales"] = [{"cell": HOME, "value": 8.0}]
	crew.from_dict(saved)
	assert_eq(str(crew.units[0]["role"]), "haul")
	crew.run_far(30.0, 0.5)
	assert_true(crew.bales.is_empty())
	assert_almost_eq(crew.cashed, 8.0 * Hub.trade_mult(), 0.001)
	crew.from_dict(crew.to_dict())
	crew.run_far(30.0, 0.5)
	assert_almost_eq(crew.cashed, 8.0 * Hub.trade_mult(), 0.001)


func test_explicit_cleaner_finishes_saved_delivery_once_then_cleans() -> void:
	var u := crew.spawn("multibot", 0, HOME, HOME)
	u["carry"] = [8.0]
	u["log"]["hauled"] = 2.0
	crew.from_dict(crew.to_dict())
	crew.run_far(30.0, 0.5)
	assert_eq(str(crew.units[0]["role"]), "clean")
	assert_true((crew.units[0]["carry"] as Array).is_empty())
	assert_almost_eq(crew.cashed, 8.0 * Hub.trade_mult(), 0.001)
	assert_gt(float(crew.units[0]["log"]["junk"]), 0.0)


func test_multibot_switched_to_haul_presses_its_last_sweep_once() -> void:
	var u := crew.spawn("multibot", 0, HOME, HOME)
	u["hopper"] = 3.0
	u["role"] = "haul"
	crew.from_dict(crew.to_dict())
	crew.run_far(30.0, 0.5)
	assert_eq(float(crew.units[0]["hopper"]), 0.0)
	assert_eq(float(crew.units[0]["log"]["hauled"]), 1.0)
	assert_eq(float(crew.units[0]["log"]["junk"]), 0.0)
	assert_gt(crew.cashed, 0.0)


func test_last_partial_skimmer_load_reaches_the_hauler() -> void:
	var skimmer := crew.spawn("skimmer", 0, HOME, HOME)
	skimmer["hopper"] = 3.0  # no more lake junk in this region
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.run_far(30.0, 0.5)
	assert_eq(float(skimmer["hopper"]), 0.0)
	assert_eq(float(skimmer["log"]["bales"]), 1.0)
	assert_true(crew.bales.is_empty())
	assert_gt(crew.cashed, 0.0)


func _island_hub() -> void:
	crew.cells.state.fill(5)
	crew.cells.junk.fill(0.0)
	crew.rings = 18
	for c: int in grid.cells_around(HOME, 1):
		crew.cells.state[c] = 1


func test_a_cleaner_passes_nearer_islands_then_bales_its_last_load_for_the_hauler() -> void:
	_island_hub()
	var mainland := grid.cells_around(HOME, 9)[-1]
	for c: int in SpherePath.astar_grid(grid, HOME, mainland, func(_c: int) -> bool: return true, 6000):
		crew.cells.state[c] = 1
	crew.cells.state[mainland] = 0
	crew.cells.junk[mainland] = 0.1
	var islands := 0
	for c: int in grid.cells_around(HOME, 5):
		if crew.cells.state[c] == 5 and grid.distance_m(c, HOME) > 48.0 and grid.distance_m(c, mainland) > 84.0:
			var inland := false
			for neighbor: int in grid.neighbors(c):
				if crew.cells.state[neighbor] == 1:
					inland = true
			if not inland:
				crew.cells.state[c] = 0
				crew.cells.junk[c] = 1.0
				islands += 1
	assert_gt(islands, 10)
	var u := crew.spawn("scoopie", 0, HOME, HOME)
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.run_far(0.5, 0.5)
	assert_eq(int(u["job"]), mainland)
	crew.run_far(240.0, 0.5)
	assert_eq(int(u["log"]["cells"]), 1)
	assert_eq(float(u["hopper"]), 0.0)
	assert_eq(crew.bales.size(), 0)
	assert_gt(crew.cashed, 0.0)
	assert_eq(CrewTalk.state(crew, u), CrewTalk.HELP)
	assert_eq(CrewTalk.line(crew, u), tr("Use Hover Jets to clean the islands."))
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.surface = crew.surface
	var lines := CommandOverlay.card_lines(cmd).map(func(row: Dictionary) -> String: return str(row["text"]))
	assert_eq(lines.count(CrewTalk.line(crew, u)), 1, "one useful reminder on the command card")


func test_islands_are_excluded_from_both_the_estimate_and_landing_but_skimmers_reach_water() -> void:
	_island_hub()
	var island := grid.cells_around(HOME, 4)[-1]
	var water := grid.cells_around(HOME, 3)[-1]
	crew.cells.state[island] = 0
	crew.cells.junk[island] = 1.0
	crew.cells.junk[water] = 1.0
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = grid
	globe.cells = crew.cells
	var orbit: OrbitCrews = autofree(OrbitCrews.new())
	orbit.setup(globe)
	orbit.crew = crew
	crew.spawn("scoopie", 0, HOME, HOME)
	var summary := orbit.region_summary(null)
	assert_almost_eq(float(summary["hubs"][str(HOME)][0]), 0.0, 0.001)
	assert_almost_eq(float(summary["hubs"][str(HOME)][1]), SphereWork.UNITS_PER_WATER_CELL, 0.01)
	assert_eq(orbit.catch_up(3600.0)["cells"], 0)
	crew.spawn("skimmer", 0, HOME, HOME)
	assert_eq(orbit.catch_up(3600.0)["cells"], 1)
	assert_false(crew.water_dirty(water))
	assert_true(crew.cells.is_dirty(island))
	assert_eq(orbit.catch_up(3600.0)["cells"], 0)


func test_stranded_bales_do_not_prompt_an_unusable_hauler_purchase() -> void:
	_island_hub()
	Research.grant("haul_rig")
	crew.spawn("scoopie", 0, HOME, HOME)
	var island: int = grid.cells_around(HOME, 8)[-1]
	crew.cells.state[island] = 1
	# A single isolated hex is routed like a floating bale to the nearest shore.
	# Two adjacent land hexes form a separate road network.
	crew.cells.state[grid.neighbors(island)[0]] = 1
	assert_false(crew.can_haul(HOME, island))
	for i: int in CrewTalk.PILE_NO_HAULER:
		crew.bales.append({"id": i, "cell": island, "claimed": ""})
	assert_lt(grid.distance_m(HOME, island), crew.region_m())
	assert_eq(crew.bales_waiting(HOME), 0)
	assert_false(CrewTalk.needs_hauler(crew, HOME))
	assert_eq(crew.hub_summary(HOME).delivery, "")
	GameState.flags["bench_tier"] = 2
	GameState.currencies = {"cubes": BigNum.from_float(425), "parts": BigNum.from_float(60)}
	var fleet := _fleet_at(HOME)
	assert_true(fleet.can_build("haulbug"))
	assert_false(BenchBots.driver_as_partner(fleet), "an island full of bales isn't a local backlog")
	for bale: Dictionary in crew.bales:
		bale["cell"] = HOME
	assert_true(CrewTalk.needs_hauler(crew, HOME))
	assert_ne(crew.hub_summary(HOME).delivery, "")
	for bale: Dictionary in crew.bales:
		bale["claimed"] = "en route"
	assert_eq(crew.hub_summary(HOME).delivery, "")


func test_dredger_avoids_a_nearer_shore_cut_off_from_its_scale() -> void:
	_island_hub()
	var water: int = grid.cells_around(HOME, 8)[-1]
	var island: int = grid.neighbors(water)[0]
	for c: int in grid.neighbors(island):
		if c != water:
			crew.cells.state[c] = 1
	crew.cells.state[island] = 1
	var dredger := crew.spawn("dredger", 0, water, HOME)
	dredger["hopper"] = 8.0
	crew._drop_bale(dredger)
	var drop: int = int(crew.bales[0]["cell"])
	assert_true(crew.can_haul(HOME, drop), "the home scale must connect to this shore")
	assert_eq(int(crew.cells.state[drop]), 1)
	var hauler := crew.spawn("haulbug", 0, HOME, HOME)
	crew.run_far(35.0, 0.5)
	assert_eq(float(hauler["log"]["hauled"]), 1.0)
	assert_true(crew.bales.is_empty())
	assert_gt(crew.cashed, 0.0)


func test_deep_water_skimmer_finds_a_shore_beyond_twelve_rings() -> void:
	_island_hub()
	var water: int = grid.cells_around(HOME, 16)[-1]
	var skimmer := crew.spawn("skimmer", 0, water, HOME)
	skimmer["hopper"] = 9.0
	crew._drop_bale(skimmer)
	var drop: int = int(crew.bales[0]["cell"])
	assert_eq(int(crew.cells.state[drop]), 1)
	assert_true(crew.can_haul(HOME, drop))
	assert_false(crew.route(HOME, drop, "haul").is_empty())


func test_open_water_load_from_an_older_save_recovers_only_crew_bales() -> void:
	_island_hub()
	var water: int = grid.cells_around(HOME, 16)[-1]
	crew.hubs = PackedInt32Array([HOME])
	crew.spawn("haulbug", 0, HOME, HOME)
	var saved := crew.to_dict()
	saved["bales"] = [{"cell": water, "value": 8.0}, {"cell": water, "value": 42.0, "raw": 42.0}]
	crew.from_dict(saved)
	assert_true(crew.can_haul(HOME, int(crew.bales[0]["cell"])))
	assert_eq(int(crew.bales[1]["cell"]), water)
	crew.run_far(35.0, 0.5)
	assert_eq(crew.bales.size(), 1)
	assert_almost_eq(crew.cashed, 8.0 * Hub.trade_mult(), 0.001)
	crew.from_dict(crew.to_dict())
	crew.run_far(35.0, 0.5)
	assert_almost_eq(crew.cashed, 8.0 * Hub.trade_mult(), 0.001)


func test_remote_dredger_clears_visible_floaters_without_counting_land_twice() -> void:
	var water: int = grid.neighbors(HOME)[0]
	crew.cells.state[water] = 5
	crew.cells.junk[water] = 1.0
	var field := SphereField.new(grid, terrain, crew.cells, 7)
	assert_gt(field.materialize(water).size(), 0)
	var before: int = field.cleaned_count
	var hubs: Array = [{"cell": HOME, "robots": [{"type": "dredger"}, {"type": "haulbug"}]}]
	var result := SphereWork.catch_up(grid, crew.cells, field, hubs, 600.0, "tidewell")
	assert_eq(int(result["cells"]), 1)
	assert_eq(field.hex_clean[water], 1)
	assert_gt(float(result["cubes"]), 0.0)
	assert_eq(result["cleaned_land"], PackedInt32Array())
	assert_eq(field.cleaned_count, before, "clearing the sea cannot increase the land ledger")
	var reloaded := SphereField.new(grid, terrain, crew.cells, 7)
	assert_eq(field.cleaned_count, reloaded.cleaned_count)
	var again := SphereWork.catch_up(grid, crew.cells, reloaded, hubs, 600.0, "tidewell")
	assert_eq(float(again["cubes"]), 0.0, "nothing left to collect")


func test_cleaning_multibot_clears_its_last_bale_then_resumes_after_continue() -> void:
	crew.cells.junk.fill(0.0)
	var bot := crew.spawn("multibot", 0, HOME, HOME)
	bot["hopper"] = 6.0
	assert_true(crew._find_job(bot))
	assert_eq(str(bot["mode"]), "to_bale")
	assert_eq(str(bot["role"]), "clean")
	crew.from_dict(crew.to_dict())
	crew.run_far(25.0, 0.5)
	assert_true(crew.bales.is_empty())
	assert_almost_eq(crew.cashed, CrewRate.units_value([bot], 6.0) * Hub.trade_mult(), 0.001)
	bot = crew.units[0]
	assert_eq(float(bot["log"]["hauled"]), 1.0)
	assert_eq(str(bot["role"]), "clean")
	crew.cells.set_junk(HOME, 1.0)
	crew.run_far(20.0, 0.5)
	assert_gt(float(bot["log"]["junk"]), 0.0, "it resumes cleaning when the ground needs it")


func test_only_an_available_multibot_can_take_over_lumis_loose_bale_here() -> void:
	var view := SphereBales.new()
	crew.add_child(view)
	view.crew = crew
	var bot := crew.spawn("multibot", 0, HOME, HOME)
	assert_true(view._hauler_hubs().is_empty())
	crew.cells.junk.fill(0.0)
	assert_false(crew._find_job(bot))
	assert_false(view._hauler_hubs().is_empty())
	assert_true(view._a_hauler_can_fetch(grid.centers[HOME]))
	assert_false(view._a_hauler_can_fetch(grid.centers[AWAY]))
	crew.cells.set_junk(HOME, 1.0)
	assert_true(crew._find_job(bot))
	assert_false(view._a_hauler_can_fetch(grid.centers[HOME]))


func _left_behind_yard() -> HaulYard:
	var yard := HaulYard.new()
	add_child_autofree(yard)
	yard.add_child(yard._cubes_root)
	yard.depot.bare = true
	yard.add_child(yard.depot)
	var up := grid.centers[HOME]
	yard.depot.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, SphereMath.any_perpendicular(up)), crew.surface.ground(up))
	crew.world = yard
	crew.focus = Node3D.new()
	yard.add_child(crew.focus)
	crew.focus.global_position = crew.surface.ground(grid.centers[AWAY])
	crew.rings = SphereWork.REGION_RINGS  # Verdance's working radius on a smaller test grid
	crew.max_near = 0
	crew.bale_view = SphereBales.new()
	crew.add_child(crew.bale_view)
	crew.bale_view.crew = crew
	return yard


func _garden_block() -> int:
	# The earned walk pressed nine bales 178–193 m from the yard before hiring here.
	for c: int in grid.cells_around(AWAY, 14):
		if grid.distance_m(c, AWAY) > 178.0 and grid.distance_m(c, AWAY) < 193.0 and not crew.can_haul(HOME, c):
			return c
	fail_test("no test block outside the home crew's range")
	return AWAY


func _park_bale(yard: HaulYard, block: int) -> JunkCube:
	var cube := JunkCube.create(BigNum.from_float(40.0), SphereBales.bale_info(12.0))
	yard._cubes_root.add_child(cube)
	cube.global_position = crew.surface.ground(grid.centers[block])
	cube._park(true)
	return cube


func _first_load_yard() -> HaulYard:
	var yard := _left_behind_yard()
	yard.fleet = _fleet_at(HOME)
	yard.fleet.world = yard
	Research.grant("salvage_logic")
	GameState.flags["bench_tier"] = 2
	GameState.currencies = {"cubes": BigNum.from_float(425), "parts": BigNum.from_float(60)}
	crew.spawn("scoopie", 0, HOME, HOME)
	return yard


func _loose_at_home(yard: HaulYard) -> JunkCube:
	var bale := _park_bale(yard, HOME)
	bale.global_position = yard.depot.global_transform * Vector3(10, 0.3, 0)
	return bale


func test_first_driver_quote_counts_lumis_pile_without_taking_it(records: int = use_parameters([0, 5])) -> void:
	var yard := _first_load_yard()
	_waiting(HOME, records)
	crew._bale_seq = records
	for i: int in range(6 - records):
		_loose_at_home(yard)
	assert_eq(crew.hub_summary(HOME).delivery, "", "no driver advice before the plans")
	Research.grant("haul_rig")
	var note := tr_n("%d bale · no Haul Bug", "%d bales · no Haul Bug", 6) % 6
	assert_true(BenchBots.driver_as_partner(yard.fleet))
	assert_eq(crew.hub_summary(HOME).delivery, note)
	assert_true(crew.hub_summary(HOME).needs_hauler)
	assert_string_contains(BenchBots.counter(yard.fleet), note.to_upper())
	assert_eq(crew.bales_waiting(HOME), records, "the crew ledger stays separate")
	assert_eq(crew.bale_view.adopt_loose(30.0), 0)
	assert_true(crew.bale_view._rest.is_empty())
	assert_eq(yard._cubes_root.get_child_count(), 6 - records)
	assert_eq(GameState.get_currency("cubes").to_float(), 425.0)
	var last := yard._cubes_root.get_child(0) as JunkCube
	last.carried = true
	assert_false(BenchBots.driver_as_partner(yard.fleet), "Lumi took one before the next sync")
	assert_eq(crew.hub_summary(HOME).bales_waiting, 5)
	last.carried = false
	assert_true(BenchBots.driver_as_partner(yard.fleet))
	crew.spawn("haulbug", 0, HOME, HOME)
	assert_eq(crew.hub_summary(HOME).delivery, "", "drop the warning immediately")
	assert_eq(crew.hub_summary(HOME).bales_waiting, records, "the driver waits for real pickup rights")
	assert_eq(crew.bale_view.adopt_loose(SphereBales.ADOPT_REST_S), 6 - records)
	assert_eq(crew.bales_waiting(HOME), 6, "no double counting after adoption")


func test_first_driver_preview_ignores_unavailable_bales_and_can_earn_the_plans() -> void:
	var yard := _first_load_yard()
	crew.spawn("scoopie", 0, HOME, HOME)
	GameState.stats.hexes_cleaned = 4
	for i: int in 5:
		_loose_at_home(yard)
	_park_bale(yard, HOME) # on the scale
	_park_bale(yard, _garden_block()) # another yard
	_loose_at_home(yard).claimed = true
	_loose_at_home(yard).carried = true
	_loose_at_home(yard).set_meta("reserved", true)
	_loose_at_home(yard).queue_free()
	var rolling := _loose_at_home(yard)
	rolling.freeze = false
	rolling.linear_velocity = Vector3.RIGHT
	assert_eq(crew.first_driver_waiting(HOME), 5)
	assert_false(Research.story_ready("haul_rig", yard))
	rolling.linear_velocity = Vector3.ZERO
	crew.bale_view.sync()
	assert_true(Research.story_ready("haul_rig", yard))
	assert_eq(crew.first_driver_waiting(HOME), 6)
	assert_eq(crew.first_driver_waiting(AWAY), 0)
	assert_true(crew.bales.is_empty())
	assert_true(crew.bale_view._rest.is_empty())


func test_garden_row_previews_lumis_pile_even_with_a_driver_at_home() -> void:
	var yard := _left_behind_yard()
	var fleet := _fleet_at(AWAY)
	Research.grant("haul_rig")
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.spawn("scoopie", 0, AWAY, AWAY)
	var block := _garden_block()
	for i: int in 9:
		_park_bale(yard, block)
	var reserved := _park_bale(yard, block)
	reserved.set_meta("reserved", true)
	var note := tr_n("%d bale · no Haul Bug", "%d bales · no Haul Bug", 9) % 9
	assert_eq(crew.hub_summary(AWAY).delivery, note)
	assert_string_contains(BenchBots.counter(fleet), note.to_upper())
	assert_eq(crew.hub_summary(HOME).bales_waiting, 0)
	assert_true(crew.bales.is_empty())
	assert_true(crew.bale_view._rest.is_empty())
	assert_eq(yard._cubes_root.get_child_count(), 10)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	crew.spawn("haulbug", 0, AWAY, AWAY)
	assert_eq(crew.hub_summary(AWAY).delivery, "")
	assert_eq(crew.bale_view.adopt_loose(SphereBales.ADOPT_REST_S), 9)
	assert_eq(crew.hub_summary(AWAY).bales_waiting, 9, "count each adopted bale once")
	assert_eq(reserved.get_parent(), yard._cubes_root)


func test_a_multibot_between_sweeps_can_already_collect_the_loose_pile() -> void:
	var yard := _left_behind_yard()
	Research.grant("haul_rig")
	var worker := crew.spawn("multibot", 0, AWAY, AWAY, "Shift", "clean")
	var block := _garden_block()
	for i: int in 6:
		_park_bale(yard, block)
	worker.mode = "work"
	assert_eq(crew.first_driver_waiting(AWAY), 6, "the active cleaner cannot take the pile")
	worker.mode = "idle"
	worker.idle = "zone clean"
	assert_false(crew.hub_summary(AWAY).missing_driver, "no hire needed while the Multibot is free")
	assert_eq(crew.bale_view.adopt_loose(SphereBales.ADOPT_REST_S), 6)


func test_garden_rows_first_block_is_still_collected_after_returning_to_the_bay_and_flying_on() -> void:
	var yard := _left_behind_yard()
	var view := crew.bale_view
	var block := _garden_block()
	assert_true(crew.can_haul(AWAY, block))
	crew.spawn("haulbug", 0, HOME, HOME)
	for i: int in 9:
		_park_bale(yard, block)
	assert_eq(view.adopt_loose(10.0), 0, "a Haul Bug in another yard cannot take the pile")
	crew.spawn("haulbug", 0, AWAY, AWAY)
	assert_eq(view.adopt_loose(SphereBales.ADOPT_REST_S), 9, "the new hire can fetch a load outside the drawing radius")
	view.sync()
	assert_true(view._cubes.is_empty(), "distant bales stay as records")
	assert_eq(crew.bales.size(), 9)
	assert_eq(crew.cashed, 0.0)
	crew.focus.global_position = yard.depot.global_position
	crew.from_dict(crew.to_dict())
	crew.run_far(600.0, 0.5)
	assert_true(crew.bales.is_empty())
	assert_almost_eq(float(crew.hub_log[AWAY].cubes), 360.0 * yard.depot.sell_factor(), 0.001)
	assert_almost_eq(crew.cashed, float(crew.hub_log[AWAY].cubes), 0.001, "one sale per bale, all by the local crew")
	assert_eq(view.adopt_loose(30.0), 0)


func test_the_first_local_handoff_finishes_before_the_trip_across_town() -> void:
	var yard := _left_behind_yard()
	var cube := _park_bale(yard, _garden_block())
	crew.cells.junk.fill(0.0)
	crew.cells.set_junk(grid.neighbors(AWAY)[0], 1.0)
	crew.spawn("scoopie", 0, AWAY, AWAY)
	crew.run_far(3.5, 0.5)
	crew.spawn("haulbug", 0, AWAY, AWAY)
	for i: int in 180:
		crew.bale_view.adopt_loose(0.5)
		crew.run_far(0.5, 0.5)
		if crew.cashed > 0.0:
			break
	assert_gt(crew.cashed, 0.0, "the new pair sold a nearby bale in the first 90 seconds")
	assert_eq(cube.get_parent(), yard._cubes_root)
	assert_eq(crew.bale_view.adopt_loose(SphereBales.ADOPT_REST_S), 1, "now the older load can travel too")


func test_distant_pickups_respect_walls_even_after_the_nearby_buildings_unload() -> void:
	var yard := _left_behind_yard()
	crew.focus.global_position = crew.surface.ground(-grid.centers[HOME])
	var block := grid.neighbors(HOME)[0]
	_park_bale(yard, block)
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.set_obstacles("ruin", [[grid.centers[block], 4.0]])
	crew._refresh_swarm_obstacles(3.0)
	assert_true(crew.swarm.obstacles.is_empty())
	assert_eq(crew.bale_view.adopt_loose(30.0), 0)
	crew.set_obstacles("ruin", [[grid.centers[grid.neighbors(HOME)[1]], 4.0]])
	assert_eq(crew.bale_view.adopt_loose(3.0), 1, "a new opening is usable without returning")


func test_a_distant_hauler_leaves_a_rolling_bale_a_reserved_bale_and_the_scale_alone() -> void:
	var yard := _left_behind_yard()
	var view := crew.bale_view
	crew.spawn("haulbug", 0, HOME, HOME)
	var cubes: Array[JunkCube] = []
	for i: int in 3:
		var c := JunkCube.create(BigNum.from_float(15.0), SphereBales.bale_info(12.0))
		yard._cubes_root.add_child(c)
		c.global_position = yard.depot.global_transform * Vector3(i * 9.0, 0.3, 0.0)
		cubes.append(c)
	cubes[1].linear_velocity = Vector3.RIGHT
	cubes[2].set_meta("reserved", true)
	assert_eq(view.adopt_loose(30.0), 0)
	cubes[1].linear_velocity = Vector3.ZERO
	assert_eq(view.adopt_loose(1.0), 0, "rest time starts after the bale stops moving")
	assert_eq(view.adopt_loose(2.0), 1)
	assert_true(cubes[0].get_parent() == yard._cubes_root and cubes[2].get_parent() == yard._cubes_root)
	assert_eq(crew.cashed, 0.0, "the crew still has to make the trip")


func test_lumi_can_take_over_a_distant_pickup_without_wasting_the_trip(loaded: bool = use_parameters([false, true])) -> void:
	var yard := _left_behind_yard()
	var view := crew.bale_view
	var far := _park_bale(yard, _garden_block())
	crew.focus.global_position = far.global_position
	var id := view.adopt(far)
	var driver := crew.spawn("haulbug", 0, AWAY, AWAY)
	if loaded:
		view.adopt(_park_bale(yard, AWAY))
	crew.run_far(5.0, 0.5)
	assert_eq(driver.bale, id)
	assert_eq(driver.carry.size(), int(loaded))
	far.set_carried(true)
	view.sync()
	assert_eq(driver.carry.size(), int(loaded), "keep the bale already on the fork")
	if not loaded:
		view.adopt(_park_bale(yard, AWAY))
	crew.run_far(20.0, 0.5)
	assert_eq(driver.log.hauled, 1.0, "a load at the Bay is sold before the old route would reach Lumi")
	assert_almost_eq(crew.cashed, 40.0 * yard.depot.sell_factor(), 0.001)
	assert_true(far.carried and not far.is_queued_for_deletion())
	assert_true(crew.bales.is_empty())


func test_first_haul_bug_collects_thirteen_loose_bales_including_the_last_partial_load() -> void:
	var yard := HaulYard.new()
	add_child_autofree(yard)
	yard.add_child(yard._cubes_root)
	yard.depot.bare = true
	yard.add_child(yard.depot)
	crew.world = yard
	crew.cells.junk.fill(0.0)  # isolate the pile Lumi made from new work
	crew.focus = Node3D.new()
	yard.add_child(crew.focus)
	var up := grid.centers[HOME]
	var basis := SphereMath.basis_from_up_fwd(up, SphereMath.any_perpendicular(up))
	yard.depot.global_transform = Transform3D(basis, crew.surface.ground(up))
	crew.focus.global_position = yard.depot.global_position
	var view := SphereBales.new()
	crew.add_child(view)
	view.crew = crew
	crew.bale_view = view
	crew.spawn("scoopie", 0, HOME, HOME)
	var total := 0.0
	for i: int in 13:
		var value := 13.0 + i
		total += value
		var cube := JunkCube.create(BigNum.from_float(value), SphereBales.bale_info(12.0))
		yard._cubes_root.add_child(cube)
		cube.freeze = true
		cube.global_position = yard.depot.global_transform * Vector3(9 + i % 5, 0.3, i / 5)
	assert_eq(view.adopt_loose(30.0), 0, "a cleaner cannot sell the player's bales")
	var hauler := crew.spawn("haulbug", 0, HOME, HOME)
	assert_eq(view.adopt_loose(SphereBales.ADOPT_REST_S), 13)
	var loads: Array[int] = []
	crew.hub_bale_cashed.connect(func(_hub: int, _earned: float) -> void: loads.append(int(hauler["log"]["hauled"])))
	for tick: int in 1800:
		for u: Dictionary in crew.units:
			(u["bot"] as SphereBot).step(0.1)
		crew.tick(0.1)
		if loads.size() >= 3:
			break
	assert_eq(loads, [6, 12, 13])
	assert_true(crew.bales.is_empty())
	assert_true(hauler["carry"].is_empty())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), total * yard.depot.sell_factor(), 0.001)
	assert_eq(int(GameState.stats.get("cubes_cashed", 0)), 0, "an automatic sale cannot count as a manual sale")


func test_a_player_bale_keeps_its_grade_material_and_recycling_yield_on_continue(perfect: bool = use_parameters([true, false])) -> void:
	crew.focus = Node3D.new()
	crew.add_child(crew.focus)
	crew.focus.global_position = crew.surface.ground(grid.centers[HOME])
	var view := SphereBales.new()
	crew.add_child(view)
	view.crew = crew
	crew.bale_view = view
	var info := {"perfect": perfect, "lumpy": not perfect, "pure": perfect, "dominant": "metal",
		"volume": 18.0, "fill": 1.0 if perfect else 1.06,
		"colors": [Color("#a9aca5"), Color("#5f7a5e"), Color("#8c7a5c")]}
	var cube := JunkCube.create(BigNum.from_float(18.75), info)
	crew.add_child(cube)
	cube.global_position = crew.focus.global_position
	var loose := JunkCube.from_dict(cube.to_dict())
	crew.add_child(loose)
	view.adopt(cube)
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(snapshot)
	view.sync()
	assert_eq(crew.bales.size(), 1)
	var loaded := view.cube_of(crew.bales[0]["id"])
	assert_not_null(loaded)
	if not loaded:
		return
	assert_eq(loaded.info, loose.info)
	assert_eq(loaded.size, loose.size, "overfull bales keep their shape")
	assert_eq(loaded._mat.get_shader_parameter("perfect"), loose._mat.get_shader_parameter("perfect"))
	assert_eq(loaded.value.to_float(), loose.value.to_float())
	var recycler: Recycler = autofree(Recycler.new())
	var expected := recycler.recycle(loose)
	var actual := recycler.recycle(loaded)
	assert_eq(actual["parts"], expected["parts"])
	assert_eq(actual["kg"], expected["kg"])
	assert_eq(actual["cubes"].to_float(), expected["cubes"].to_float())
	assert_true(crew.to_dict()["bales"].is_empty(), "recycling owns the cube before the next visual sync")


func test_an_older_unpaid_bale_keeps_its_known_volume_without_guessing_a_grade() -> void:
	var old := {"cell": HOME, "raw": 62.0, "value": 19.375, "units": 18.0}
	crew.from_dict({"bales": [old]})
	var saved: Dictionary = crew.to_dict()["bales"][0]
	assert_eq(saved["raw"], old["raw"])
	assert_eq(saved["value"], old["value"])
	assert_eq(saved["info"]["volume"], 18.0)
	assert_eq(saved["info"]["dominant"], "")
	assert_false(saved["info"]["perfect"])
	assert_eq(crew.cashed, 0.0)


func test_haul_bug_lifts_lumis_bale_then_sells_once_after_a_mid_trip_reload() -> void:
	var yard := HaulYard.new()
	add_child_autofree(yard)
	yard.add_child(yard._cubes_root)
	yard.depot.bare = true
	yard.depot.value_bonus = 0.25
	yard.add_child(yard.depot)
	var up := grid.centers[AWAY]
	yard.depot.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, SphereMath.any_perpendicular(up)), crew.surface.ground(up))
	crew.world = yard
	crew.focus = Node3D.new()
	yard.add_child(crew.focus)
	crew.focus.global_position = crew.surface.ground(up)
	var view := SphereBales.new()
	crew.add_child(view)
	view.crew = crew
	crew.bale_view = view
	var hauler := crew.spawn("haulbug", 0, AWAY, AWAY)
	var bot: SphereBot = hauler["bot"]
	var cube := JunkCube.create(BigNum.from_float(20.0), SphereBales.bale_info(10.0))
	yard._cubes_root.add_child(cube)
	cube.freeze = true
	cube.global_position = crew.surface.ground(grid.centers[grid.neighbors(AWAY)[0]])
	assert_eq(view.adopt_loose(SphereBales.ADOPT_REST_S), 1)
	for i: int in 300:
		bot.step(0.1)
		crew.tick(0.1)
		if not hauler["carry"].is_empty():
			break
	assert_true(cube.is_queued_for_deletion(), "the hauler takes the original physical cube")
	assert_not_null(bot.get_node_or_null("Cargo"), "the strapped bale appears on the Haul Bug")
	assert_true(crew.bales.is_empty())
	assert_eq(hauler["carry"].size(), 1)
	assert_eq(crew.cashed, 0.0, "pickup alone does not pay")
	yard.launching = true
	for i: int in 80:
		bot.step(0.1)
		crew.tick(0.1)
	assert_eq(crew.cashed, 0.0, "no receipts after the pad checkpoint")
	assert_eq(hauler["carry"].size(), 1)
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	yard.launching = false
	crew.focus.global_position = crew.surface.ground(grid.centers[HOME])
	crew.from_dict(crew.to_dict())
	var previous := Loader.active
	Loader.active = true
	for i in 80:
		crew.tick(0.1)
	Loader.active = previous
	assert_eq(crew.cashed, 0.0, "Continue must show the yard before the first sale")
	assert_eq(crew.units[0].carry.size(), 1, "keep the saved load on the forks")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
	for i in 60:
		crew.tick(0.5)
	var expected: float = 20.0 * yard.depot.sell_factor()
	assert_almost_eq(float(crew.hub_log.get(AWAY, {}).get("cubes", 0.0)), expected, 0.001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), expected, 0.001)
	crew.from_dict(crew.to_dict())
	crew.run_far(30.0, 0.5)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), expected, 0.001)
	await get_tree().process_frame


func test_lumi_takes_a_bale_after_dispatch_but_before_the_next_visual_sync() -> void:
	var view := SphereBales.new()
	crew.add_child(view)
	view.crew = crew
	crew.bale_view = view
	var hauler := crew.spawn("haulbug", 0, HOME, HOME)
	var cube := JunkCube.create(BigNum.from_float(17.0), SphereBales.bale_info(10.0))
	crew.add_child(cube)
	cube.global_position = crew.surface.ground(grid.centers[HOME])
	view.adopt(cube)
	assert_true(crew._find_haul(hauler, HOME))
	cube.carried = true
	assert_true((crew.to_dict()["bales"] as Array).is_empty(), "only Lumi can save this bale")
	crew.run_far(20.0, 0.5)
	assert_true(crew.bales.is_empty())
	assert_false(cube.is_queued_for_deletion())
	assert_eq(crew.cashed, 0.0, "the crew cannot cash Lumi's bale too")


func _request_line() -> BotFabricator:
	var yard := _builder_yard()
	var fab: BotFabricator = add_child_autofree(BotFabricator.new())
	fab.set_process(false)
	fab.world = yard
	fab.cap = 10
	fab.only_types = ["scoopie", "haulbug"]
	var sites := [{"cell": HOME}, {"cell": AWAY}]
	fab.count_fn = func() -> int: return crew.units.size()
	fab.spawn_fn = func(kind: String, tier: int) -> bool:
		return BotFabricator.spawn_on_globe(crew, sites, kind, tier, fab._record_delivery.bind(sites))
	BotFabricator.state("verdance").built = true
	fab.set_mix({"scoopie": 1})
	GameState.currencies = {"cubes": BigNum.from_float(1e7), "parts": BigNum.from_float(1e6)}
	return fab


func test_requested_driver_shows_the_same_live_load_from_another_yard_after_continue() -> void:
	var fab := _request_line()
	assert_true(fab.prioritize("haulbug"))
	fab.tick(fab.build_seconds())
	var slip := fab.latest_request()
	var driver := crew.units[int(slip.slot)]
	driver.mode = "to_bale"
	driver.carry = [7.0, 8.0, 9.0]
	var report: BenchBots.Deliveries = add_child_autofree(BenchBots.Deliveries.new(fab))
	var row := report.get_child(1) as BenchBots.Delivery
	var initial := tr("Fetching a bale.") + "  ·  3/6"
	assert_eq(row.activity.text, initial)
	assert_string_contains(CrewTalk.look_text(crew, driver), initial)
	crew.focus.global_position = crew.surface.ground(grid.centers[HOME])
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	GameState.upgrades.bot_haulbug_carry = 1
	driver = crew.units[int(slip.slot)]
	driver.mode = "to_depot"
	report._process(0.51)
	assert_eq(row.activity.text, tr("Carrying bales home.") + "  ·  3/7")
	assert_eq(fab.delivery_line(fab.latest_request()), row.activity.text)
	assert_eq(crew.cashed, 0.0, "the load is still on the fork")
	driver.carry.clear()
	driver.mode = "to_bale"
	report._process(0.51)
	assert_eq(row.activity.text, tr("Fetching a bale."))


func test_latest_request_survives_continue_and_rotating_deliveries_until_replaced() -> void:
	var fab := _request_line()
	var seconds := fab.build_seconds()
	assert_true(fab.prioritize("haulbug"))
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	fab.tick(seconds * 0.5)
	assert_true(fab.prioritize("scoopie"))
	assert_true(fab.cancel_priority())
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	var deliver := fab.spawn_fn
	fab.spawn_fn = func(_kind: String, _tier: int) -> bool: return false
	fab.tick(seconds)
	assert_true(fab.latest_request().is_empty(), "a paid order can still be waiting for delivery")
	fab.spawn_fn = deliver
	fab.tick(0.1)
	var first := fab.latest_request()
	assert_eq(first, BotFabricator.state("verdance").deliveries[0])
	assert_eq(first.type, "haulbug")
	for i: int in 3:
		fab.tick(seconds)
	GameState.flags.fabricator = JSON.parse_string(JSON.stringify(GameState.flags.fabricator))
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	var logbook: Array = BotFabricator.state("verdance").deliveries
	assert_eq(logbook.size(), 3)
	for slip: Dictionary in logbook:
		assert_eq(slip.type, "scoopie")
	var saved := fab.latest_request()
	assert_eq(int(saved.slot), int(first.slot))
	assert_eq(saved.name, first.name)
	assert_false(fab.delivery_line(saved).is_empty())
	assert_true(fab.prioritize("haulbug"))
	fab.tick(seconds * 0.5)
	assert_eq(fab.latest_request(), saved, "keep the last delivery until the next one arrives")
	fab.tick(seconds)
	assert_ne(int(fab.latest_request().slot), int(first.slot))
	assert_eq(fab.latest_request(), logbook[0])
	var worker := crew.units[int(logbook[0].slot)]
	var home := int(worker.hub)
	crew.transfer(worker, HOME if home == AWAY else AWAY)
	assert_true(fab.latest_request().is_empty())
	crew.transfer(worker, home)
	assert_true(fab.latest_request().is_empty(), "a return flight cannot revive the original assignment")


func test_latest_request_retires_only_when_its_worker_rides_the_shuttle() -> void:
	var orbit := GameState.orbit
	GameState.orbit = {}
	var fab := _request_line()
	assert_true(fab.prioritize("haulbug"))
	fab.tick(fab.build_seconds())
	var slip := fab.latest_request()
	var passengers := [0, int(slip.slot)]
	fab.shuttle_fn = func() -> Dictionary:
		var u := crew.units[int(passengers.pop_front())]
		var from_site := int(u.hub == AWAY)
		crew.transfer(u, HOME if from_site else AWAY)
		return {"slot": u.slot, "name": u.name, "type": u.type, "hub": u.hub, "from": from_site, "site": 1 - from_site}
	for entry: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(entry.site)).woken = true
	assert_true(fab.toggle_shuttle())
	fab.tick(1.0)
	assert_eq(fab.latest_request(), slip)
	fab.tick(float(BotFabricator.settings("verdance").shuttle_s))
	assert_true(passengers.is_empty())
	assert_false(BotFabricator.state("verdance").has("latest_request"))
	assert_true(fab.latest_request().is_empty())
	assert_eq(BotFabricator.state("verdance").deliveries.size(), 3)
	GameState.orbit = orbit


func test_bay_follows_the_delivered_worker_through_continue_and_stops_on_transfer() -> void:
	crew.set_process(false)
	var yard := CrewBay.new()
	add_child_autofree(yard)
	yard.fleet = _fleet_at(HOME)
	var fab: BotFabricator = add_child_autofree(BotFabricator.new())
	fab.set_process(false)
	fab.world = yard
	var sibling := crew.spawn("scoopie", 0, AWAY, AWAY, "Tin-9")
	var worker := crew.spawn("scoopie", 0, AWAY, AWAY, "Tin-9")
	sibling.mode = "go"
	worker.mode = "work"
	fab._record_delivery(worker, [{"cell": HOME}, {"cell": AWAY}])
	var report: BenchBots.Deliveries = add_child_autofree(BenchBots.Deliveries.new(fab))
	var row := report.get_child(1) as BenchBots.Delivery
	assert_eq(row.activity.text, tr("Cleaning this hex."))
	worker.mode = "to_baler"
	report._process(0.51)
	assert_eq(row.activity.text, tr("Tipping trash into the baler."))
	var slip: Dictionary = JSON.parse_string(JSON.stringify(BotFabricator.state("verdance").deliveries[0]))
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	crew.units[0].mode = "work"
	crew.units[1].mode = "go"
	assert_eq(fab.delivery_line(slip), tr("On my way to work."))
	assert_eq(fab.delivery_line({"name": "Tin-9", "type": "scoopie", "site": 1}), "", "older saves have no reliable roster slot")
	var label := row.destination.text
	crew.transfer(crew.units[1], HOME)
	report._process(0.51)
	assert_false(row.activity.visible)
	assert_eq(row.destination.text, label, "the receipt preserves its original delivery")


func test_several_boats_share_spaced_rows_around_a_curved_bank() -> void:
	_island_hub()
	var water := grid.cells_around(HOME, 3)[-1]
	var boats := [crew.spawn("skimmer", 0, water, HOME), crew.spawn("dredger", 0, water, HOME)]
	var used := {}
	for i: int in 12:
		var boat: Dictionary = boats[i % 2]
		boat["hopper"] = 5.0
		crew._drop_bale(boat)
		var box: Dictionary = crew.bales.back()
		var cell := int(box.cell)
		used[cell] = true
		if i < 5:
			assert_eq(cell, int(crew.bales[0].cell), "fill one line before moving to the next bend")
		assert_ne(cell, HOME, "keep the dry centre open")
		assert_ne(int(crew.cells.state[cell]), 5)
		assert_true(crew.can_haul(HOME, cell))
		assert_true(crew.hauler_can_reach(box.dir))
		for j: int in i:
			var gap := (box.dir as Vector3).distance_to(crew.bales[j].dir) * crew.surface.radius
			assert_gte(gap, SphereCrew.SHORE_GAP_M - 0.01)
	assert_gte(used.size(), 3, "follow the curve instead of stacking")
	var first: Vector3 = crew.bales[0].dir
	crew.bales.remove_at(0)
	boats[1]["hopper"] = 5.0
	crew._drop_bale(boats[1])
	assert_true(first.is_equal_approx(crew.bales.back().dir), "reuse the empty slot")
	crew.spawn("haulbug", 0, HOME, HOME)
	crew.run_far(180.0, 0.5)
	assert_true(crew.bales.is_empty(), "all twelve loads reach the scale")
