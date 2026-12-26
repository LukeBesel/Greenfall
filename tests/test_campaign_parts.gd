extends GutTest
## Campaign wallets use real compressed files in an isolated profile folder.
## A restored balance must be independent of arrival order and of file dates.

const Parts := preload("res://systems/campaign_parts.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const KIT_PARTS: float = 400.0
const KIT_MONEY: float = 4000.0

var _state: Dictionary
var _previous: Array


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_campaign_parts_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_use(1)


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _use(profile: int) -> void:
	SaveManager.set_profile(profile)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())


func _add(parts: float) -> void:
	GameState.add_currency("parts", BigNum.from_float(parts))


## A flight as these tests mean it: the world landed on is one from before 26 Dec 2026, which got a
## landing kit and shares the profile's Parts. What a new landing does is tested at the end of this file.
func _fly(k: int, tree: SceneTree = null) -> bool:
	var first := Homeward.world_of(k) < 0 or not SaveManager.has_save(int(CradleMode.worlds()[Homeward.world_of(k)].get("slot", -1)))
	var went: bool = Homeward.travel_to_planet(k, tree)
	if went and first and Homeward.current_planet() == k:
		GameState.flags.erase(Parts.OWN)
		GameState.add_currency("cubes", BigNum.from_float(KIT_MONEY))
		GameState.add_currency("parts", BigNum.from_float(KIT_PARTS))
		Parts.restore()
	return went


func _check(whole: float, fraction := 0.0) -> void:
	assert_almost_eq(GameState.get_currency("parts").to_float(), whole, 0.00001)
	assert_almost_eq(float(GameState.flags.get("whole_carry", {}).get("parts", 0.0)), fraction, 0.00001)


func _legacy(parts: float, fraction := 0.0) -> Dictionary:
	return {"version": GameState.SAVE_VERSION, "currencies": {"parts": BigNum.from_float(parts).serialize()},
		"flags": {"whole_carry": {"parts": fraction}}}


func _fund_drive() -> void:
	Homeward.hud_override = Homeward.leave_pct(0)
	var cost: Dictionary = Homeward.next_drive()["cost"]
	GameState.add_currency("cubes", BigNum.from_float(float(cost.cubes) + 31.75))
	_add(float(cost.parts) + 9.25)
	assert_eq(Homeward.drive_blocker(), "")


func test_drive_payment_is_durable_before_launch_and_recovers_a_cut_between_writes() -> void:
	_fund_drive()
	assert_true(SaveManager.save_game(false, true))
	assert_true(Homeward.buy_drive())
	var path := CradleMode.profile_path()
	var pending := SaveManager.read_dict(path + SaveManager.BACKUP_EXT)
	var paid := SaveManager.read_world(SaveManager.slot_path())
	assert_eq(pending.get("pending_drive"), paid.flags.get("drive_payment"))
	assert_false(SaveManager.read_dict(path).has("pending_drive"))
	var previous := SaveManager.read_dict(SaveManager.slot_path() + SaveManager.BACKUP_EXT)
	assert_false(previous.flags.has("drive_payment"), "the player's normal backup remains intact")
	_use(2)
	assert_eq(Homeward.drive(), 0)
	_use(1)
	assert_eq(Homeward.drive(), 5)
	assert_eq(GameState.stats.drive_upgrades, 1.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 31.75, 0.00001)
	_check(9.0, 0.25)
	# Power loss after the world file, before the final profile file.
	assert_true(SaveManager.write_dict(path, pending))
	_use(1)
	assert_eq(Homeward.drive(), 5)
	assert_eq(GameState.stats.drive_upgrades, 1.0)
	_check(9.0, 0.25)
	# A staged order paired with an older save is not proof of payment.
	previous.stats.drive_tier = 5
	previous.flags.drive_payment = "unrelated"
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), previous))
	_use(1)
	assert_eq(Homeward.drive(), 0)
	assert_true(ProfilePicker.start_new_game())
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), paid))
	_use(1)
	assert_eq(Homeward.drive(), 0, "an imported world alone cannot award a drive after reset")


func test_failed_drive_writes_refund_exactly_and_never_grant_the_tier() -> void:
	_fund_drive()
	assert_true(SaveManager.save_game(false))
	var stats := GameState.stats.duplicate(true)
	var flags := GameState.flags.duplicate(true)
	var wallet := GameState.get_currency("cubes").to_float()
	var parts := GameState.get_currency("parts").to_float()
	var before := FileAccess.get_sha256(SaveManager.slot_path())
	for target: String in [CradleMode.profile_path(), SaveManager.slot_path()]:
		assert_eq(DirAccess.make_dir_absolute(target + ".tmp"), OK)
		assert_false(Homeward.buy_drive())
		assert_push_error("Could not open save for writing")
		assert_eq(DirAccess.remove_absolute(target + ".tmp"), OK)
		assert_eq(Homeward.drive(), 0)
		assert_eq(GameState.stats, stats)
		assert_eq(GameState.flags, flags)
		assert_eq(GameState.get_currency("cubes").to_float(), wallet)
		_check(parts, 0.25)
		assert_eq(FileAccess.get_sha256(SaveManager.slot_path()), before)
	_use(1)
	assert_eq(Homeward.drive(), 0)
	_check(parts, 0.25)
	assert_true(Homeward.buy_drive())
	_check(9.0, 0.25)


func test_paid_launch_to_a_listed_destination_keeps_one_kit_across_profiles() -> void:
	Homeward.make_planet_world(1)
	_fund_drive()
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.buy_drive())
	assert_true(_fly(1, null))
	var kit := KIT_PARTS
	_check(kit + 9.0, 0.25)
	assert_true(SaveManager.save_game(false, true))
	_use(2)
	assert_eq(Homeward.drive(), 0)
	_check(0.0)
	_use(1)
	assert_eq(Homeward.drive(), 5)
	_check(kit + 9.0, 0.25)
	assert_true(_fly(0, null))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 31.75, 0.00001)
	assert_eq(GameState.stats.drive_upgrades, 1.0)
	assert_true(_fly(1, null))
	_check(kit + 9.0, 0.25)


func test_title_picker_transfers_only_the_selected_profiles_saved_gear() -> void:
	GameState.flags.signal_tower = 1
	GameState.flags.rocket_tier = 3
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	GameState.upgrades = {"air_conditioner": 1, "tread_speed": 4, "bot_scoopie_speed": 3}
	GameState.flags.signal_tower = 3
	GameState.flags.rocket_tier = 4
	assert_true(SaveManager.save_game(false))
	var source := FileAccess.get_sha256(SaveManager.slot_path())
	_use(2)
	GameState.upgrades = {"air_conditioner": 2, "bot_scoopie_speed": 6}
	GameState.flags.signal_tower = 4
	GameState.flags.rocket_tier = 2
	# Picking a world at the title loads its profile before the chosen slot.
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	assert_eq(GameState.level_of("air_conditioner"), 1)
	assert_eq(SignalTower.tier(), 3)
	assert_eq(RocketTiers.tier(), 4, "the title reads the departing save, even after a profile change")
	assert_eq(GameState.flags.signal_tower, 1.0, "the local mast is still its own")
	assert_eq(GameState.level_of("tread_speed"), 4)
	assert_eq(GameState.level_of("bot_scoopie_speed"), 0, "a crew keeps its levels to its own planet")
	assert_eq(FileAccess.get_sha256(SaveManager.slot_path(1)), source)


func test_paid_lumi_gear_survives_the_first_ochre_flight_and_return_to_an_older_slot() -> void:
	# The earned Verdance flight, including levels beyond the local starter kit.
	var paid := {"baler": 1, "lift_strength": 2, "compartment_size": 6, "multi_lock": 3,
		"scoop_speed": 5, "scoop_width": 3, "tread_speed": 2}
	GameState.add_currency("cubes", BigNum.from_float(100000))
	for id: String in paid:
		assert_eq(Economy.buy_upgrade(id, int(paid[id])), int(paid[id]), id)
	var purchased := int(GameState.stats.upgrades_bought)
	var balance := GameState.get_currency("cubes").to_float()
	GameState.upgrades["baler_speed"] = 2
	assert_true(SaveManager.save_game(false))
	assert_false(CradleMode.profile.has("travel_upgrades"), "a pre-travel world owns its gear locally")
	assert_true(_fly(1, null))
	for id: String in paid:
		assert_eq(GameState.level_of(id), int(paid[id]), id)
	assert_eq(Pace.lift_class(), Pace.SIZE_LARGE)
	assert_true(Pace.baler_unlocked())
	var cap := Economy.stat("capacity")
	assert_almost_eq(cap, 45.36, 0.0001, "carried Chest Size 6, Bigger Chest and Rich Salvage")
	assert_eq(Hotbar.chest_text(45.1, cap), "44 / 45", "there is still room for the next bite")
	var next := Economy.stat_with_upgrade_level("compartment_size", 7)
	assert_almost_eq(next, 50.76, 0.0001)
	assert_eq(Hotbar.chest_text(next, next), "51 / 51", "the next level rounds the other way")
	var pilot: Patch = autofree(Patch.new())
	pilot.compartment.fill = 45.1
	var quote := BenchLists._upgrade_item("compartment_size", "lumi", pilot)
	assert_eq(quote.table[1][1], "45.36", "rounding must not suggest that buying space also buys scrap")
	assert_eq(quote.table[2][1], "50.76")
	var loadout := {"metal": 22.0, "plastic": 20.0}
	var normal: BigNum = Economy.evaluate_cube(loadout, cap, 1.0).value
	var local: BigNum = Economy.evaluate_cube(loadout, cap).value
	assert_almost_eq(local.to_float(), normal.to_float() * 1.3, 0.0001, "Juno quotes Ochre's bale bonus")
	assert_eq(GameState.level_of("baler_speed"), 0, "yard hydraulics stay on Verdance")
	assert_eq(GameState.stats.upgrades_bought, 0, "no second purchase or reward")
	var glass := KIT_MONEY
	assert_eq(GameState.get_currency("cubes").to_float(), glass)
	var price := Economy.upgrade_cost("tread_speed", 2).to_float()
	assert_eq(Economy.buy_upgrade("tread_speed"), 1, "buy the next level with Glass")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), glass - price, 0.00001)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(0, null))
	assert_eq(GameState.level_of("tread_speed"), 3)
	assert_eq(GameState.level_of("baler_speed"), 2)
	assert_eq(int(GameState.stats.upgrades_bought), purchased)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), balance, 0.00001)
	# Continue on the same old Verdance save twice without rewriting it.
	for load_index: int in 2:
		_use(1)
		assert_eq(GameState.level_of("tread_speed"), 3)
		assert_eq(GameState.level_of("compartment_size"), 6)
		assert_eq(int(GameState.stats.upgrades_bought), purchased)
	assert_true(_fly(1, null))
	assert_eq(GameState.level_of("tread_speed"), 3)
	assert_eq(int(GameState.stats.upgrades_bought), 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), glass - price, 0.00001)
	_use(2)
	assert_false(Pace.baler_unlocked())
	assert_eq(Pace.lift_class(), Pace.SIZE_SMALL)
	assert_eq(GameState.level_of("compartment_size"), 0, "another pilot still starts small")


func test_auto_bale_flies_home_but_paid_projects_and_notes_stay_with_their_planet() -> void:
	var desk := Research.new()
	add_child(desk)
	GameState.add_currency("cubes", BigNum.from_float(50000.0))
	assert_eq(Economy.buy_upgrade("baler"), 1)
	assert_eq(Economy.buy_upgrade("compartment_size", 6), 6)
	GameState.world.hub_level = 3
	Research.grant("salvage_logic")
	Research.grant("scoop_beam")
	for id: String in ["wide_beam", "field_notebook", "conveyor", "auto_baler"]:
		assert_true(Research.start(id), id)
	GameState.stats.time_played = 12.0
	var remaining := Research.remaining()
	var balance := GameState.get_currency("cubes").to_float()
	GameState.inc_stat("robot_bales")
	assert_true(SaveManager.save_game(true, true))
	desk.free()
	assert_true(_fly(1, null))
	assert_true(Research.has("auto_baler"), "the local arrival kit includes the plans")
	assert_true(Research.active().is_empty())
	assert_true(Research.queue().is_empty())
	desk = Research.new()
	add_child(desk)
	GameState.stats.time_played = 1800.0
	desk._process(1.0)
	assert_eq(GameState.stats.get("notes_cubes", 0.0), 0.0)
	var glass := GameState.get_currency("cubes").to_float()
	var price := Economy.upgrade_cost("auto_compactor", 0).to_float()
	assert_eq(Economy.buy_upgrade("auto_compactor"), 1)
	assert_true(SaveManager.save_game())
	desk.free()
	CradleMode.worlds()[0].away_s = 1800.0
	assert_true(_fly(0, null))
	_use(1)  # Continue before the first note or robot work arrives.
	desk = Research.new()
	add_child(desk)
	assert_eq(Research.remaining(), remaining)
	assert_eq(Research.active_id(), "wide_beam")
	assert_eq(Research.queue(), ["field_notebook", "conveyor", "auto_baler"])
	assert_false(Research.has("auto_baler"), "the yard's machine plans are still local")
	assert_eq(Economy.stat("auto_compactor"), 1.0, "Lumi's installed press works here")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), balance, 0.00001)
	# A crew claim pays its own work. The local bale's note can neither
	# be included in the claim nor be spent at the desk until play resumes.
	var crews := _returning_crew(3)
	crews.crew.spawn("scoopie", 0, 100)
	crews.crew.spawn("haulbug", 0, 100)
	var local_rate := GameState.income_rate()
	var result := RemoteProgress.arrive(crews)
	var away := float(result.get("cubes", 0.0)) + float(result.get("waiting_value", 0.0))
	assert_gt(away, 0.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), balance + away, 0.00001)
	assert_eq(GameState.income_rate(), local_rate, "a local sale keeps its rate on return")
	assert_true(RemoteProgress.arrive(crews).is_empty())
	desk._process(1.0)
	var note := Research.reward("robot_bale") * Research.note_cubes()
	assert_almost_eq(GameState.get_currency("cubes").to_float(), balance + away + note, 0.00001)
	GameState.stats.time_played = 1000.0
	desk._process(1.0)
	assert_true(Research.has("auto_baler"))
	assert_eq(Research.finished_count(), 4)
	assert_true(SaveManager.save_game())
	desk.free()
	assert_true(_fly(1, null))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), glass - price, 0.00001)
	assert_true(_fly(0, null))
	desk = Research.new()
	add_child(desk)
	desk._process(1.0)
	desk.free()  # release before the fixture reloads research in after_each
	assert_eq(GameState.stats.notes_cubes, note)
	assert_eq(Research.finished_count(), 4)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), balance + away + note, 0.00001)


func _returning_crew(grid_level: int) -> OrbitCrews:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = SphereGrid.for_hex_size(grid_level, 10.0)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	var crews: OrbitCrews = autofree(OrbitCrews.new())
	crews.setup(globe)
	crews.crew = autofree(SphereCrew.new())
	var prior := SphereCrew.active
	crews.crew.visuals = false
	crews.crew.setup(globe.grid, globe.cells, null, SphereSurface.new(globe.grid.radius_m))
	SphereCrew.active = prior
	crews.crew.hub_cell = 100
	crews.crew.depot_cell = 100
	crews.crew.rings = 2
	return crews


func test_garden_row_gift_releases_only_the_overlapping_paid_project(running: bool = use_parameters([true, false])) -> void:
	GameState.world.hub_level = 3
	GameState.add_currency("cubes", BigNum.from_float(50000.0))
	Research.grant("soil_survey")
	if running:
		Research.grant("hardy_weeds")
	else:
		assert_true(Research.start("hardy_weeds"))
	for id: String in ["wild_mint", "pollinator_survey"]:
		assert_true(Research.start(id), id)
	var paid := GameState.get_currency("cubes").to_float()
	var gift: Dictionary = HubPlan.entry("verdance", 9).gift
	HubPlan.grant(gift)
	_check(float(gift.parts))
	assert_eq(GameState.production_earnings(), 50000.0)
	var refunded := paid + float(gift.cubes) + Research.cost("wild_mint").to_float()
	assert_almost_eq(GameState.get_currency("cubes").to_float(), refunded, 0.00001)
	assert_almost_eq(BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float(),
		50000.0 + float(gift.cubes), 0.00001, "only the actual Garden Row reward counts")
	assert_true(Research.has("wild_mint"))
	assert_false(Research.is_queued("wild_mint"))
	assert_eq(Research.active_id(), "pollinator_survey" if running else "hardy_weeds")
	assert_eq(Research.is_queued("pollinator_survey"), not running)
	assert_true(SaveManager.save_game(false))
	_use(1)
	Research.grant("wild_mint")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), refunded, 0.00001)
	Research.update(1000.0)
	assert_eq(Research.finished_count(), 1 if running else 2)
	assert_true(Research.has("pollinator_survey"))


func test_paid_warp_follows_the_return_to_a_parked_world_without_a_second_price() -> void:
	# Both worlds know Mk III. Buy Mk IV on Ochre and leave before another
	# scene can run HomewardDirector's start-up check on the selling planet.
	Homeward.state()["drive"] = 5
	Homeward.state()["rocket_tier"] = 3
	GameState.flags.rocket_tier = 3
	GameState.flags.rocket_ready_at = 50.0
	GameState.stats.rocket_tier = 3
	Research.grant("rocket_cargo")
	GameState.add_currency("cubes", BigNum.from_float(3000000))
	_add(20000.25)
	assert_true(SaveManager.save_game(false))
	var parked := FileAccess.get_sha256(SaveManager.slot_path())
	assert_true(_fly(1, null))
	Research.grant("rocket_cargo")
	GameState.add_currency("cubes", BigNum.from_float(2500000))
	var cash := GameState.get_currency("cubes").to_float()
	var parts := GameState.get_currency("parts").to_float()
	assert_true(RocketTiers.upgrade())
	assert_eq(RocketTiers.tier(), 4)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cash - 2500000.0, 0.00001)
	_check(parts - 10000.0, 0.25)
	assert_true(SaveManager.save_game(false, true))
	assert_true(_fly(0, null))
	assert_eq(RocketTiers.tier(), 4)
	assert_eq(RocketTiers.recharge_left(), 0.0)
	assert_eq(int(GameState.stats.rocket_tier), 3, "the purchase happened on Ochre")
	assert_eq(Homeward.drive(), 5)
	assert_false(RocketTiers.upgrade(), "enough for a second payment but the hull is already fitted")
	_check(parts - 10000.0, 0.25)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 3000000.0, 0.00001)
	assert_eq(FileAccess.get_sha256(SaveManager.slot_path()), parked)
	_use(2)
	assert_eq(RocketTiers.tier(), 1)
	_use(1)
	assert_eq(RocketTiers.tier(), 4)
	assert_true(_fly(1, null))
	assert_eq(RocketTiers.tier(), 4)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cash - 2500000.0, 0.00001)
	_check(parts - 10000.0, 0.25)


func test_parked_rocket_recovers_only_a_valid_campaign_installation_and_leaves_parts_alone() -> void:
	for k: int in [1, 2, 3, 4]:
		Homeward.make_planet_world(k)
	CradleMode._add_world()
	Homeward.state()["drive"] = 7
	Homeward.state()["rocket_tier"] = 3
	# Parts were already consolidated before this build. The highest
	# installation was left in a parked Anvil slot. Its Parts are stale.
	CradleMode.profile[Parts.KEY] = {"rev": 4, "amount": BigNum.from_float(9.0).serialize(),
		"carry": 0.25, "slots": [0, 1, 2, 3, 4]}
	assert_true(CradleMode.save_profile())
	for slot: int in [0, 1, 2, 3, 4, 5, 6]:
		var data := _legacy(830.0)
		data["flags"]["rocket_tier"] = [3, 2, 4.5, 99, 4, 4, 4][slot]
		var path := SaveManager.slot_path(slot)
		if slot == 4:
			path += SaveManager.BACKUP_EXT
		assert_true(SaveManager.write_dict(path, data))
	assert_true(SaveManager.load_game())
	assert_eq(RocketTiers.tier(), 3, "no isolated backup, bad tier, random world or unlisted slot")
	_check(9.0, 0.25)
	assert_true(CradleMode.save_profile())
	var anvil := SaveManager.slot_path(4)
	assert_eq(DirAccess.copy_absolute(anvil + SaveManager.BACKUP_EXT, anvil), OK)
	var original := FileAccess.get_sha256(anvil)
	_use(1)
	assert_eq(RocketTiers.tier(), 4)
	assert_eq(Homeward.drive(), 7)
	_check(9.0, 0.25)
	assert_eq(FileAccess.get_sha256(anvil), original)
	assert_true(CradleMode.save_profile())
	_use(1)
	assert_eq(RocketTiers.tier(), 4)
	_check(9.0, 0.25)
	SaveManager.slot = CradleMode.LEGACY_CHALLENGE_SLOT
	GameState.flags.rocket_tier = 2
	CradleMode.restore_locker()
	assert_eq(RocketTiers.tier(), 2)


func test_old_ochre_continue_recovers_only_fitted_campaign_gear_from_parked_slots() -> void:
	for k: int in [1, 2, 3, 4]:
		Homeward.make_planet_world(k)
	CradleMode._add_world()
	CradleMode.profile.current = 1
	CradleMode.apply_current()
	CradleMode.profile[Parts.KEY] = {"rev": 2, "amount": BigNum.from_float(27.0).serialize(),
		"carry": 0.25, "slots": [0, 1, 2, 3, 4]}
	for w: Dictionary in CradleMode.worlds():
		w.rocket_checked = true  # a build which already shared the ship and Parts
	var gear := [
		{"baler": 1, "compartment_size": 6, "scoop_speed": 5, "baler_speed": 2},
		{"compartment_size": 3, "scoop_speed": 7},
		{"baler": 1, "compartment_size": 8, "auto_compactor": 1, "bot_scoopie_speed": 1},
		{"compartment_size": 999, "magnet_arm": 1.5, "heater": "2"},
		{"air_conditioner": 2}, {"lift_strength": 2}, {"hover_jets": 1, "tread_speed": 6}]
	for s: int in gear.size():
		var d := _legacy(1000)
		d.upgrades = gear[s]
		var path := SaveManager.slot_path(s)
		assert_true(SaveManager.write_dict(path + SaveManager.BACKUP_EXT if s == 4 else path, d))
	var parked := FileAccess.get_sha256(SaveManager.slot_path(2))
	assert_true(CradleMode.save_profile())
	_use(1)
	assert_eq(Homeward.current_planet(), 1)
	assert_eq(GameState.upgrades, {"baler": 1, "compartment_size": 8, "scoop_speed": 7, "auto_compactor": 1})
	assert_eq(Economy.stat("auto_compactor"), 1.0)
	assert_true(GameState.flags.has_baler)
	assert_false(Research.has("auto_baler"), "no free local plans")
	assert_eq(GameState.stats.get("upgrades_bought", 0), 0)
	_check(27.0, 0.25)
	assert_eq(FileAccess.get_sha256(SaveManager.slot_path(2)), parked)
	assert_true(CradleMode.save_profile())
	# A normal second Continue must not rescan an already indexed planet.
	var stale := _legacy(5000.0)
	stale.upgrades = {"scoop_speed": 14}
	assert_true(SaveManager.write_dict(SaveManager.slot_path(2), stale))
	_use(2)
	assert_eq(GameState.level_of("auto_compactor"), 0)
	_use(1)
	assert_eq(GameState.level_of("auto_compactor"), 1)
	assert_eq(GameState.level_of("scoop_speed"), 7)
	_check(27.0, 0.25)


func test_profile_merges_personal_tools_by_best_level_and_respects_local_machines() -> void:
	var owned := {"lift_strength": 1, "compartment_size": 9}
	for u: Dictionary in Economy.read_json("res://data/upgrades.json").upgrades:
		var id: String = u.id
		var shared: bool = u.tab == "patch"
		var cap := Economy.upgrade_max(id)
		CradleMode._keep_travel_upgrades({id: cap + 7}, owned)
		assert_eq(owned.get(id, 0), cap if shared else 0, id)
		CradleMode._keep_travel_upgrades({id: 1}, owned)
		assert_eq(owned.get(id, 0), cap if shared else 0, "%s cannot regress or stack" % id)


func _launch_requests(tier := 0, all_cubes := false) -> Contracts:
	GameState.flags.requests_unlocked = true
	GameState.flags.bench_tier = 4
	GameState.flags.has_baler = true
	var board := autofree(Contracts.new()) as Contracts
	var orders := ["scoop", "perfect_bales", "pure_bales"] if all_cubes else ["scoop", "dig_parts", "perfect_bales"]
	for id: String in orders:
		Contracts.slots().append(Contracts.make_offer(Contracts.template(id), tier))
	Contracts.step(Contracts.state(), 0.0, board.live_value, board.new_offer)
	for slot: Dictionary in Contracts.slots():
		var amount := float(slot.n) if all_cubes or slot.tpl != "perfect_bales" else 1.0
		GameState.inc_stat(str(Contracts.template(slot.tpl).stat), amount)
	Contracts.step(Contracts.state(), 0.5, board.live_value, board.new_offer)
	return board


func _claim_three(tier: int, reload_after: int, expected: float) -> void:
	var board := _launch_requests(tier, true)
	var balance := GameState.get_currency("cubes").to_float()
	var earned := BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float()
	var paid := []
	for i: int in 3:
		if i == reload_after:
			assert_true(SaveManager.save_game(false, true))
			_use(1)
		var quote := WorldEvents.progress_cubes(float(Contracts.slots()[i].income_s))
		paid.append(board.claim(i))
		assert_eq(paid.back(), quote, "the amount shown on the board is paid")
		assert_eq(board.claim(i), 0.0)
	print("[income] awards %s, Continue after %d" % [paid, reload_after])
	assert_eq(paid, [expected, expected, expected], "no sales or cleanup between claims")
	assert_eq(Contracts.done_total(), 3)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), balance + 3.0 * expected, 0.00001)
	assert_almost_eq(BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float(), earned + 3.0 * expected, 0.00001)


func test_recent_sale_and_two_adjacent_claims_before_continue() -> void:
	GameState.add_currency("cubes", BigNum.from_float(5000.0))
	_claim_three(0, 2, 1000.0)  # the cap: one 5,000 sale used to quote 45,000
	GameState._clock += 60.1
	assert_eq(WorldEvents.progress_cubes(90.0), 40.0, "awards cannot increase the fallback price")
	GameState.add_currency("cubes", BigNum.from_float(500.0))
	assert_eq(WorldEvents.progress_cubes(90.0), 1000.0, "new production still increases the quote, up to the cap")


func test_steady_crew_income_and_two_adjacent_claims_after_continue() -> void:
	for i: int in 60:
		GameState._clock = float(i)
		GameState.add_currency("cubes", BigNum.from_float(50.0))
	GameState._clock = 60.0
	_claim_three(3, 1, 2000.0)  # capped: only 3,000 cubes were ever sold here
	assert_eq(GameState.income_rate(), 50.0)


func test_legacy_earnings_keep_their_floor_then_only_ordinary_income_raises_it() -> void:
	var saved := GameState.to_dict()
	saved.erase("income_ticks")
	saved.stats.cubes_earned_total = BigNum.from_float(1250000.0).serialize()
	GameState.from_dict(saved)
	var board := _launch_requests(0, true)
	assert_eq(board.claim(0), 5000.0)
	assert_eq(board.claim(1), 5000.0)
	GameState.add_currency("cubes", BigNum.from_float(250000.0))
	GameState._clock += 60.1
	assert_true(SaveManager.save_game(false))
	_use(1)
	assert_eq(board.claim(2), 6000.0)
	assert_almost_eq(BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float(), 1516000.0, 0.00001)


func test_an_hour_of_crew_work_is_not_a_single_sale_when_lumi_lands() -> void:
	# Six yards and the paid cleaner models from the first Mk V flight.
	# Two pairs each at home and Stack Works, one pair at each other base.
	_fund_drive()
	var earned := 10169912.53
	GameState.add_currency("cubes", BigNum.from_float(earned - GameState.production_earnings()))
	GameState.upgrades.bot_scoopie_efficiency = 1
	GameState.upgrades.bot_scoopie_scoop_rate = 2
	GameState._clock += 60.1
	var board := _launch_requests(3, true)
	var first := board.claim(0)
	assert_gt(first, 0.0)
	assert_true(Homeward.buy_drive())
	var wallet := GameState.get_currency("cubes").to_float()
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	RemoteProgress.add_away(CradleMode.worlds()[0], 3600.0)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(0, null))
	var crews := _returning_crew(5)
	crews.crew.rings = 8
	for axis: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
		var cell := crews.globe.grid.cell_at(axis)
		for pair: int in (2 if axis.y != 0.0 else 1):
			crews.crew.spawn("scoopie", 3, cell, cell)
			crews.crew.spawn("haulbug", 2, cell, cell)
	var result := RemoteProgress.arrive(crews)
	var away := float(result.cubes) + float(result.waiting_value)
	assert_eq(result.hubs.size(), 6)
	# [O021] x the landed planet's trade multiplier (this fixture has no sites: Hub.trade_mult)
	assert_almost_eq(away, 65383.7184 * float(result.trade_mult), 0.0001)
	assert_almost_eq(float(GameState.stats.remote_cubes), away, 0.00001)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), wallet + away, 0.00001)
	assert_almost_eq(GameState.production_earnings(), earned + away, 0.00001)
	assert_almost_eq(BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float(), earned + first + away, 0.00001)
	assert_true(SaveManager.save_game(false, true))
	_use(1)
	assert_true(RemoteProgress.arrive(crews).is_empty())
	assert_eq(GameState.income_rate(), 0.0)
	var quote := board.claim(1)
	print("[income] six yards paid %.2f after an hour, next request %.0f" % [away, quote])
	assert_eq(quote, roundf((earned + away) * 0.008))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), wallet + away + quote, 0.00001)


func test_full_minute_at_the_stack_works_scoop_quote() -> void:
	# The earned 1x trace showed a 561,285 wallet delta. Model the full
	# amount as a 180 s quote, holding production constant between clicks.
	# Ten million sold earlier here keeps the lifetime cap out of the way.
	GameState._clock = 0.0
	GameState.add_currency("cubes", BigNum.from_float(10000000.0))
	GameState._clock = 61.0
	GameState.add_currency("cubes", BigNum.from_float(187095.0))
	GameState._clock = 121.0
	_claim_three(3, 2, 561285.0)


func test_verdance_growth_xp_crosses_a_level_once_after_two_interrupted_polls() -> void:
	# The opening crew's save had eight blooms before the first Haul Bug
	# sale. Put the next level two blooms away so its payout is observable.
	GameState.stats["plants_bloomed"] = 8.0
	var threshold := LumiLevel.total_to(6)
	var gap := 2 * LumiLevel.xp_for("bloomed")
	LumiLevel.apply_xp(LumiLevel.state(), threshold - gap)
	var level := LumiLevel.new()
	add_child(level)
	level._process(LumiLevel.POLL_S)
	assert_eq(LumiLevel.state().total, threshold - gap, "legacy blooms are already settled")
	GameState.inc_stat("plants_bloomed")
	assert_true(SaveManager.save_game(true, true))
	level.free()
	_use(1)
	level = LumiLevel.new()
	add_child(level)
	assert_eq(int(LumiLevel.state().total), threshold - gap, "a save cannot award XP")
	assert_true(SaveManager.save_game())
	level.free()
	_use(1)
	level = LumiLevel.new()
	add_child(level)
	GameState.inc_stat("plants_bloomed")  # during the first second after Continue
	level._process(LumiLevel.POLL_S)
	assert_eq(int(LumiLevel.state().total), threshold)
	assert_eq(LumiLevel.level(), 6)
	assert_eq(int(GameState.stats.get("lumi_levels", 0)), 1)
	var payout := GameState.get_currency("cubes").to_float()
	assert_gt(payout, 0.0)
	assert_true(SaveManager.save_game())
	level.free()
	_use(1)
	level = LumiLevel.new()
	add_child(level)
	level._process(LumiLevel.POLL_S)
	assert_eq(int(LumiLevel.state().total), threshold)
	assert_eq(GameState.get_currency("cubes").to_float(), payout)
	level.free()


func test_old_yard_cannot_replace_another_profiles_growth_xp() -> void:
	var yard := LumiLevel.new()
	add_child(yard)
	GameState.inc_stat("plants_bloomed")
	assert_true(SaveManager.save_game())
	_use(2)
	GameState.stats["plants_bloomed"] = 20.0
	yard._process(LumiLevel.POLL_S)
	assert_true(SaveManager.save_game())
	yard.free()
	_use(2)
	var level := LumiLevel.new()
	add_child(level)
	level._process(LumiLevel.POLL_S)
	assert_eq(int(LumiLevel.state().total), 0)
	level.free()
	_use(1)
	level = LumiLevel.new()
	add_child(level)
	level._process(LumiLevel.POLL_S)
	assert_eq(int(LumiLevel.state().total), LumiLevel.xp_for("bloomed"))
	level.free()


func test_signal_mast_gift_keeps_rain_and_request_prices_based_on_sales_after_continue() -> void:
	GameState._clock = 0.0
	GameState.add_crew_sale(BigNum.from_float(6000.0))
	GameState._clock += 50.0
	var rain: Dictionary = WorldEvents.def("rain_shower").reward
	var quote := WorldEvents.progress_cubes(float(rain.income_s))
	assert_eq(quote, 333.0)
	HubPlan.grant(HubPlan.entry("verdance", 8).gift)
	assert_eq(WorldEvents.progress_cubes(float(rain.income_s)), quote)
	assert_true(SaveManager.save_game(false))
	_use(1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 18000.0, 0.00001)
	assert_almost_eq(BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float(), 18000.0, 0.00001)
	assert_eq(GameState.production_earnings(), 6000.0)
	assert_eq(GameState.income_rate(), 120.0)
	assert_eq(GameState.crew_sale_rate(), 120.0)
	assert_eq(WorldEvents.progress_cubes(float(rain.income_s)), quote)
	GameState._clock += 10.1
	assert_eq(WorldEvents.progress_cubes(90.0), 40.0, "the sale expired and the gift did not raise the floor")


func test_event_and_level_awards_pay_once_without_feeding_the_next_quote() -> void:
	GameState.add_currency("cubes", BigNum.from_float(500.0))
	var quote := WorldEvents.progress_cubes(90.0)
	var events := autofree(WorldEvents.new()) as WorldEvents
	var level := autofree(LumiLevel.new()) as LumiLevel
	var event_pay := WorldEvents.progress_cubes(30.0)
	events._pay({"income_s": 30.0}, Vector3.UP, "event")
	var after := 500.0 + event_pay
	assert_almost_eq(GameState.get_currency("cubes").to_float(), after, 0.00001)
	assert_eq(WorldEvents.progress_cubes(90.0), quote)
	var plan := LumiLevel.reward_plan(2, WorldEvents.progress_cubes(float(LumiLevel.cfg().reward.cube_secs)), after, false)
	level._grant(2)
	after += float(plan.cubes)
	assert_true(SaveManager.save_game(false))
	_use(1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), after, 0.00001)
	assert_almost_eq(BigNum.from_serialized(GameState.stats.cubes_earned_total).to_float(), after, 0.00001)
	assert_eq(WorldEvents.progress_cubes(90.0), quote)


func test_a_ready_launch_request_keeps_its_live_quote_across_a_long_break() -> void:
	var board := _launch_requests()
	GameState._clock = 54031.4
	GameState.add_currency("cubes", BigNum.from_float(5000.0))
	var quote := WorldEvents.progress_cubes(90.0)
	assert_eq(quote, 1000.0)
	assert_true(SaveManager.save_game(false))
	var saved := SaveManager.read_dict(SaveManager.slot_path())
	saved.saved_unix = Time.get_unix_time_from_system() - 365.0 * 86400.0
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), saved))
	GameState._clock = 0.0  # a new process
	_use(1)
	assert_eq(GameState.get_currency("cubes").to_float(), 5000.0, "no earnings during a break")
	assert_eq(Contracts.slots()[0].state, "done")
	assert_eq(WorldEvents.progress_cubes(90.0), quote, "same live quote after Continue")
	assert_eq(board.claim(0), quote)
	assert_eq(board.claim(0), 0.0)


func test_claims_and_a_paid_drive_survive_overlapping_autosave_quit_and_return() -> void:
	var board := _launch_requests()
	GameState.add_currency("cubes", BigNum.from_float(5000.0))
	assert_true(SaveManager.save_game(false, true))
	var cubes := board.claim(0)
	var parts := board.claim(1)
	assert_eq(parts, 30.0)
	assert_eq(Contracts.done_total(), 2)
	assert_has(Contracts.owned(), "livery_neon")
	var wait := float(Contracts.slots()[0].wait)
	_fund_drive()
	assert_true(Homeward.buy_drive())
	var expected := 5000.0 + cubes + 31.75
	var rate := GameState.income_rate()
	assert_true(SaveManager.save_game(false))
	_use(1)
	assert_eq(Homeward.drive(), 5)
	assert_true(_fly(1, null))
	assert_eq(Contracts.done_total(), 0, "the board stays on Verdance")
	assert_true(Contracts.slots().is_empty())
	var kit := KIT_PARTS
	_check(parts + 9.0 + kit, 0.25)
	assert_true(SaveManager.save_game(false, true))
	_use(1)
	GameState._clock += 300.0
	assert_true(_fly(0, null))
	assert_eq(GameState.income_rate(), rate, "work on Ochre did not age Verdance's earnings")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), expected, 0.000001)
	assert_false(Homeward.buy_drive(), "no second debit")
	assert_almost_eq(float(Contracts.slots()[0].wait), wait, 0.000001)
	assert_eq(Contracts.slots()[2].state, "active")
	assert_eq(Contracts.count_of(Contracts.slots()[2], board.live_value(Contracts.slots()[2])), 1.0)
	assert_eq(board.claim(0), 0.0)
	assert_eq(board.claim(1), 0.0)
	assert_eq(Contracts.done_total(), 2)
	assert_eq(Contracts.owned().count("livery_neon"), 1)
	_check(parts + 9.0 + kit, 0.25)


func test_crew_sale_rate_is_local_and_an_old_save_waits_for_a_real_sale() -> void:
	GameState.add_currency("cubes", BigNum.from_float(150.0))
	GameState.add_crew_sale(BigNum.from_float(30.0))
	GameState.add_crew_sale(BigNum.from_float(20.0))
	GameState.refund_currency("cubes", BigNum.from_float(50.0))
	assert_eq(GameState.crew_sale_rate(), 5.0)
	assert_eq(GameState.income_rate(), 20.0)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	assert_eq(GameState.crew_sale_rate(), 0.0)
	GameState._clock += 80.0
	assert_true(_fly(0, null))
	assert_eq(GameState.crew_sale_rate(), 5.0, "the history waits with Verdance")
	assert_eq(GameState.get_currency("cubes").to_float(), 250.0)
	var saved := GameState.to_dict()
	assert_eq(saved.crew_sale_ticks, [0, 50.0])
	GameState._clock += 60.1
	assert_eq(GameState.crew_sale_rate(), 0.0)
	saved.erase("crew_sale_ticks")
	GameState.from_dict(saved)
	assert_eq(GameState.crew_sale_rate(), 0.0)
	assert_eq(GameState.income_rate(), 20.0)
	saved.crew_sale_ticks = [1, 50.0]
	GameState.from_dict(saved)
	assert_eq(GameState.crew_sale_rate(), 0.0, "no production on this tick")
	assert_eq(GameState.income_rate(), 20.0)
	saved.crew_sale_ticks = [0, 501.0]
	GameState.from_dict(saved)
	assert_eq(GameState.crew_sale_rate(), 0.0)
	assert_eq(GameState.get_currency("cubes").to_float(), 250.0)


func test_anvil_farm_saves_one_quote_sample_per_tick_and_expires_in_play_only() -> void:
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(4, null))
	# Overload the 60-second window. The large sale and the smaller
	# credits share each tick and must neither drift nor grow the file.
	var credits := 0
	for i: int in 701:
		GameState._clock = 72000.0 + float(i) / GameState.SIM_HZ
		GameState.add_currency("cubes", BigNum.from_float(16777216.0))
		for j: int in 15:
			GameState.add_currency("cubes", BigNum.from_float(1.0))
		credits += 16
	var before := GameState.income_rate()
	assert_almost_eq(before, 601.0 * 16777231.0 / 60.0, 0.00001)
	var amount := WorldEvents.progress_cubes(180.0)
	var wallet := GameState.get_currency("cubes").to_float()
	assert_lte(GameState._income_log.size(), 2 * 601)
	assert_true(SaveManager.save_game(false, true))
	SaveManager.finish_write()
	var ticks: Array = SaveManager.read_dict(SaveManager.slot_path()).income_ticks
	assert_eq(ticks.size(), 2 * 601)
	var bytes := JSON.stringify(ticks).length()
	assert_lt(bytes, 18000)
	print("[income] Anvil %d credits, %d saved ticks, %d JSON bytes, quote %.0f" % [credits, ticks.size() / 2, bytes, amount])
	GameState._clock = 0.0
	_use(1)
	assert_eq(WorldEvents.progress_cubes(180.0), amount)
	assert_eq(GameState.income_rate(), before)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), wallet, 0.0001)
	GameState._clock += 0.1
	assert_almost_eq(GameState.income_rate(), 600.0 * 16777231.0 / 60.0, 0.00001)
	GameState._clock += 60.0
	assert_eq(GameState.income_rate(), 0.0)


func test_old_or_invalid_quote_history_does_not_credit_a_balance_or_poison_the_rate() -> void:
	GameState.add_currency("cubes", BigNum.from_float(5000.0))
	var data := GameState.to_dict()
	data.erase("income_ticks")
	for candidate: Variant in [null, "wrong", [1], [601, 50], [0, 5001], [0, 50, 10, 50], [20, -1], [0, "oops"]]:
		if candidate != null:
			data.income_ticks = candidate
		GameState.from_dict(data)
		assert_eq(GameState.get_currency("cubes").to_float(), 5000.0)
		assert_eq(GameState.income_rate(), 0.0)
		assert_eq(WorldEvents.progress_cubes(90.0), 40.0)
	for amount: Variant in ["wrong", ["bad", 2], [-1.0, 2], [9.0, 6]]:
		data.stats.cubes_produced_total = amount
		GameState.from_dict(data)
		assert_eq(WorldEvents.progress_cubes(90.0), 40.0)
		assert_eq(GameState.get_currency("cubes").to_float(), 5000.0)


func test_five_planet_receipts_keep_the_last_fraction_and_local_purchase_boundaries() -> void:
	# A deliberately large shared wallet. The last speck of Parts must
	# survive a background write even alongside a much larger principal.
	var parts := 75000000.0
	_add(parts)
	_add(0.99999)
	var wallets := []
	for k: int in 5:
		if k > 0:
			assert_true(_fly(k, null))
			parts += KIT_PARTS
		assert_eq(Homeward.current_planet(), k)
		assert_almost_eq(float(GameState.flags.whole_carry.parts), 0.99999, 0.00000000001)
		_add(0.00001)
		parts += 1.0
		_check(parts)
		var price: float = [100.0, 1000000.0, 1200000.0, 75000000.0, 304176489.0][k]
		var short := 0.00001
		GameState.currencies.cubes = BigNum.from_float(price - short)
		assert_true(SaveManager.save_game())
		_use(1)
		var cost := {"cubes": price, "parts": 300 + k}
		assert_false(GameState.spend_all(cost), "one fraction short on planet %d" % k)
		assert_eq(Currencies.missing("cubes", price), 1.0)
		_check(parts)
		GameState.add_currency("cubes", BigNum.from_float(short))
		assert_true(GameState.spend_all(cost), "the exact price on planet %d" % k)
		parts -= float(cost.parts)
		_check(parts)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 0.0000001)
		# A local partial payment stays here, with no effect on the other worlds.
		var local := 9.99999 + 10.0 * k
		GameState.add_currency("cubes", BigNum.from_float(local))
		wallets.append(local)
		_add(0.99999)
		assert_true(SaveManager.save_game(false, true))
		_use(1)
		assert_almost_eq(float(GameState.flags.whole_carry.parts), 0.99999, 0.00000000001)
	for k: int in [3, 2, 1, 0]:
		assert_true(_fly(k, null))
		assert_almost_eq(GameState.get_currency("cubes").to_float(), float(wallets[k]), 0.0000001)
		assert_almost_eq(GameState.get_currency("parts").to_float(), parts, 0.000001)
		assert_almost_eq(float(GameState.flags.whole_carry.parts), 0.99999, 0.00000000001)
		_add(0.00001)
		parts += 1.0
		_check(parts)
		_add(0.99999)
		assert_true(SaveManager.save_game())
	_use(1)
	_add(0.00001)
	_check(parts + 1.0)


func test_first_flight_and_round_trip_share_parts_only_and_never_repeat_a_kit() -> void:
	GameState.add_currency("cubes", BigNum.from_float(137.75))
	_add(23.75)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	var kit := KIT_PARTS
	_check(23.0 + kit, 0.75)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), KIT_MONEY, 0.00001)
	assert_true(GameState.spend("parts", BigNum.from_float(23.0 + kit)))
	_add(0.5)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(0, null))
	_check(1.0, 0.25)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 137.75, 0.00001)
	assert_almost_eq(BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float(), 137.75, 0.00001)
	assert_true(GameState.spend("parts", BigNum.from_float(1.0)))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.select_world(1))
	assert_true(SaveManager.load_game())
	_check(0.0, 0.25)
	assert_almost_eq(float(ProfileSlots.summary(1)["parts"]), 0.0, 0.00001)
	assert_true(SaveManager.load_game())
	_check(0.0, 0.25)


func test_ochre_lands_on_an_empty_yard_and_old_saves_keep_their_bench() -> void:
	GameState.use_orbit_world({})
	Camp.migrate()
	assert_false(Camp.bench_ok(), "Verdance still begins with a broken bench")
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	assert_false(Camp.bench_ok(), "nothing stands on landing: Lumi builds the workbench")
	assert_false(Camp.bin_ok(), "nor the trash bin")
	assert_true(Camp.bench_missing(), "a marked spot, not a broken bench")
	var kit := KIT_PARTS
	var glass := KIT_MONEY
	GameState.use_orbit_world({})
	Camp.migrate()
	assert_true(Camp.bench_missing(), "the live globe yard is empty too")
	assert_false(Camp.bin_ok())
	Camp.set_bench_ok(true)
	Camp.migrate()
	assert_true(Camp.bench_ok(), "a built bench stays built")
	assert_eq(GameState.stats.get("bench_repaired", 0), 0)
	assert_eq(BenchTiers.tier(), 1)
	assert_true(GameState.spend("parts", BigNum.from_float(1.0)))
	# A save from when the arrival kit held a working bench: its landing yard keeps it.
	(GameState.flat_world["camp"] as Dictionary)["bench"] = true
	var old := {"bench": false, "migrated": true, "migrated2": true, "built": {"lamps": true}}
	GameState.orbit = {"hub_worlds": {"0": {"camp": old}, "1": {"camp": {"bench": false}}}}
	GameState.flags.erase("late_start_robots")
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(0, null))
	assert_true(_fly(1, null))
	GameState.use_orbit_world(GameState.orbit["hub_worlds"]["0"])
	Camp.migrate()
	assert_true(Camp.bench_ok(), "repair the old landing yard on re-entry")
	assert_false(GameState.orbit["hub_worlds"]["1"]["camp"]["bench"], "no other yard was repaired")
	assert_eq(YardBuilds.state()["built"], {"lamps": true}, "preserve the local purchases")
	assert_false(GameState.flags.has("late_start_robots"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), glass, 0.00001)
	_check(kit - 1.0)


func test_old_slots_contribute_once_even_after_spending_and_reverting() -> void:
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(2)
	CradleMode._add_world()
	assert_true(CradleMode.save_profile())
	var old := _legacy(8.0, 0.5)
	old["version"] = 3
	old["parts"] = [{"type": 0, "rarity": 1}]
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), _legacy(12.0, 0.75)))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), old))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), {"currencies": []}))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(2) + ".tmp", _legacy(10.0, 0.25)))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(3), _legacy(700.0)))
	assert_true(SaveManager.load_game())
	_check(56.0, 0.5)
	assert_true(GameState.spend("parts", BigNum.from_float(56.0)))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), old))
	assert_true(CradleMode.select_world(1))
	assert_true(SaveManager.load_game())
	_check(0.0, 0.5)
	assert_true(GameState.parts.is_empty())
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.select_world(2))
	assert_true(SaveManager.load_game())
	_check(0.0, 0.5)
	_add(0.5)
	_check(1.0)
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(2), _legacy(10.0, 0.25)))
	_use(1)
	_check(1.0)
	assert_true(CradleMode.select_world(3))
	assert_true(SaveManager.load_game())
	_check(700.0)
	_add(100.0)
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	_check(1.0)


func test_legacy_migration_waits_for_the_last_fraction_before_paying_one_part() -> void:
	Homeward.make_planet_world(1)
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), _legacy(10.0, 0.9999999)))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), _legacy(23.0)))
	assert_true(SaveManager.load_game())
	_check(33.0, 0.9999999)
	assert_true(SaveManager.save_game())
	_use(1)
	assert_almost_eq(float(GameState.flags.whole_carry.parts), 0.9999999, 0.00000000001)
	_add(0.0000001)
	_check(34.0)
	assert_true(SaveManager.save_game())
	assert_true(_fly(1, null))
	_check(34.0)


func test_a_late_legacy_world_joins_once_and_a_lone_backup_is_ignored() -> void:
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(2)
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), _legacy(9.0, 0.25)))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), _legacy(2.0, 0.5)))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(2) + SaveManager.BACKUP_EXT, _legacy(900.0)))
	assert_true(SaveManager.load_game())
	_check(11.0, 0.75)
	assert_true(SaveManager.save_game(false))
	# The last old world becomes available after the first migration.
	assert_true(SaveManager.write_dict(SaveManager.slot_path(2), _legacy(4.0, 0.5)))
	_use(1)
	_check(16.0, 0.25)
	assert_true(GameState.spend("parts", BigNum.from_float(16.0)))
	assert_true(SaveManager.save_game(false))
	_use(1)
	_check(0.0, 0.25)


func test_cut_before_and_after_first_checkpoint_can_neither_lose_nor_repeat_parts() -> void:
	_add(37.25)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	CradleMode.reload_for_profile()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_eq(SaveManager.slot, 0)
	assert_true(SaveManager.load_game())
	_check(37.0, 0.25)
	assert_true(CradleMode.select_world(1))
	_check(0.0)  # the landing that never reached the disk happens anew
	var before := CradleMode.to_dict()
	_add(5.0)
	assert_true(SaveManager.save_game(false))
	# Simulate interruption after publishing the world file only.
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), before))
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	_check(37.0, 0.25)
	assert_true(CradleMode.select_world(1))
	assert_true(SaveManager.load_game())
	_check(5.0)
	# Losing that world's file costs its own Parts and nobody else's.
	SaveManager.delete_save(1)
	assert_true(CradleMode.select_world(1))
	_check(0.0)
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	_check(37.0, 0.25)


func test_background_write_uses_the_snapshot_and_finishes_before_switch_and_reset() -> void:
	_add(41.5)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	assert_true(GameState.spend("parts", GameState.get_currency("parts")))
	assert_true(SaveManager.save_game(false, true))
	_add(77.0)
	_use(2)
	_check(0.0)
	assert_false(CradleMode.profile.has(Parts.KEY))
	_add(3.0)
	assert_true(SaveManager.save_game(false))
	_use(1)
	_check(0.0, 0.5)
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	_check(0.0, 0.5)
	_add(13.0)
	assert_true(SaveManager.save_game(false, true))
	assert_true(CradleMode.reset_all())
	CradleMode.reload_for_profile()
	assert_false(CradleMode.profile.has(Parts.KEY))
	assert_false(SaveManager.has_save(0))
	assert_false(SaveManager.has_save(1))
	_use(2)
	_check(3.0)


func test_reset_write_failure_keeps_the_previous_worlds_and_success_replaces_the_backup() -> void:
	CradleMode.profile["name"] = "Sunrise"
	_add(14.5)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	assert_true(SaveManager.save_game(false))
	var path := CradleMode.profile_path()
	var before := SaveManager.read_dict(path)
	var backup := SaveManager.read_dict(path + SaveManager.BACKUP_EXT)
	# A directory blocks opening just this test profile's temporary file.
	assert_eq(DirAccess.make_dir_absolute(path + ".tmp"), OK)
	assert_false(ProfilePicker.start_new_game())
	assert_push_error("Could not open save for writing")
	assert_eq(DirAccess.remove_absolute(path + ".tmp"), OK)
	assert_eq(SaveManager.read_dict(path), before)
	assert_eq(SaveManager.read_dict(path + SaveManager.BACKUP_EXT), backup)
	assert_true(SaveManager.has_save(0) and SaveManager.has_save(1))
	assert_eq(SaveManager.slot, 1)
	_check(14.0 + KIT_PARTS, 0.5)
	assert_true(ProfilePicker.start_new_game())
	var fresh := SaveManager.read_dict(path)
	assert_eq(SaveManager.read_dict(path + SaveManager.BACKUP_EXT), fresh)
	assert_eq(fresh["name"], "Sunrise")
	assert_false(fresh.has(Parts.KEY))
	assert_eq(fresh["worlds"].size(), 1)
	assert_false(SaveManager.has_save(0) or SaveManager.has_save(1))
	_check(0.0)


func test_interrupted_reset_never_reuses_previous_files_as_new_planets() -> void:
	_add(73.0)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	assert_true(SaveManager.save_game(false))
	# Stop after the first verified reset checkpoint, before deleting slots.
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), CradleMode._fresh_profile()))
	CradleMode.reload_for_profile()
	assert_true(SaveManager.has_save(0) and SaveManager.has_save(1))
	assert_true(CradleMode.read_continue_save().is_empty())
	assert_false(CradleMode.profile.has(Parts.KEY))
	assert_true(SaveManager.slot > 1)
	var next := Homeward.make_planet_world(1)
	assert_true(int(next["slot"]) > 1 and int(next["slot"]) != SaveManager.slot)
	assert_false(SaveManager.has_save(int(next["slot"])))


func test_reserved_slot_is_never_allocated_even_without_a_save() -> void:
	for slot in range(1, 7):
		assert_eq(CradleMode._add_world().slot, slot)
	assert_eq(CradleMode._next_slot(), 10)
	assert_eq(CradleMode._add_world(9).slot, 10, "an explicit request must also skip the retired slot")


func test_retired_slot_cannot_be_imported_on_continue_or_erased_on_reset() -> void:
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(2)
	assert_true(CradleMode.save_profile())
	var raw := CradleMode.to_dict()
	var stray := {"slot": 9, "planet": "anvil", "index": 3}
	raw.worlds.insert(1, stray)
	raw.current = 2  # Ochre, with its first landing interrupted
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), raw))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), _legacy(12.0, 0.25)))
	var path := SaveManager.slot_path(9)
	var retired := _legacy(970.0)
	retired.saved_unix = 999.0  # newer than Verdance
	retired.flags.rocket_tier = 4
	retired.upgrades = {"scoop_speed": 6}
	assert_true(SaveManager.write_dict(path, _legacy(800.0)))
	assert_true(SaveManager.write_dict(path, retired))
	var original := FileAccess.get_sha256(path)
	var backup := FileAccess.get_sha256(path + SaveManager.BACKUP_EXT)
	CradleMode.reload_for_profile()
	assert_eq(CradleMode.worlds().size(), 3)
	assert_eq(Homeward.current_planet(), 1)
	assert_eq(SaveManager.slot, 1, "keep the intended world when dropping a preceding entry")
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_eq(SaveManager.slot, 0, "Continue uses the real checkpoint")
	assert_true(SaveManager.load_game())
	_check(12.0, 0.25)
	assert_eq(GameState.level_of("scoop_speed"), 0)
	assert_eq(RocketTiers.tier(), 1)
	assert_eq(Parts.receipt(CradleMode.profile).slots, [0])
	raw.current = 1
	assert_eq(CradleMode.from_dict(raw).current, 0, "a retired selection falls back to Verdance")
	CradleMode.worlds().append(stray)
	assert_false(CradleMode.select_world(3))
	assert_false(CradleMode.switch_world(3))
	assert_false(Parts.campaign(stray))
	assert_true(CradleMode.reset_all())
	assert_eq(FileAccess.get_sha256(path), original)
	assert_eq(FileAccess.get_sha256(path + SaveManager.BACKUP_EXT), backup)


class World extends Node3D:
	var launching := false


func test_launch_credits_the_saved_cells_and_ignores_the_departing_scene() -> void:
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = autofree(SliceOrbit.new())
	var world: World = autofree(World.new())
	sites.so.w = world
	var director := HomewardDirector.new()
	director.name = "HomewardDirector"
	director.world = world
	world.add_child(director)
	var sm: SiteManager = autofree(SiteManager.new())
	sites.sm = sm
	sm.cells = SphereCells.new(8726)
	sm.built = PackedByteArray([1])
	for c: int in 8726:
		sm._region_of[c] = 0
		if c < 1321:
			sm.cells.set_junk(c, 0.0)
	var survey := sm.planet_counts()
	assert_eq(survey, Vector2i(1321, 8726))
	GameState.orbit = {"planet_id": "verdance", "crew_regions": {"pct": [survey.x, survey.y]}}
	assert_true(sites._begin_launch())
	var saved: Array = SaveManager.read_save(SaveManager.slot_path())["orbit"]["crew_regions"]["pct"]
	var paid := float(saved[0]) / float(saved[1])
	assert_eq(Homeward.stored_pct(0), paid, "board before the next periodic survey")
	for c: int in range(1321, 1324):
		sm.cells.set_junk(c, 0.0)
	Homeward.hud_override = sm.planet_fraction()  # the test globe is not the tree's current scene
	assert_eq(sm.planet_counts(), Vector2i(1324, 8726))
	director._process(HomewardDirector.CHECK_S)
	assert_eq(Homeward.stored_pct(0), paid, "the old scene cannot move the saved survey during ascent")
	world.launching = false
	Homeward.mark_beat(StoryArc.exit_beat(0))
	director._process(HomewardDirector.CHECK_S)
	assert_eq(Homeward.stored_pct(0), sm.planet_fraction(), "normal surveys resume after a cancelled departure")


func test_a_refused_departure_checkpoint_stays_on_the_pad() -> void:
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = autofree(SliceOrbit.new())
	sites.so.w = autofree(World.new())
	sites.sm = autofree(SiteManager.new())
	sites.hop = autofree(HubHop.new())
	assert_true(Homeward.first_launch_allowed(1))
	Loader.active = true
	assert_false(await sites.launch_planet(Homeward.PLANET_BASE - 1))
	assert_false(await sites.launch_home())
	assert_false(sites.so.w.get("launching"))
	assert_false(sites.hop.flying)
	assert_false(SaveManager.has_save(0))
	assert_eq(CradleMode.current_index(), 0)


# --- A planet landed on since 26 Dec 2026 starts from nothing ------------------------------------------

func test_a_new_planet_starts_from_nothing_and_every_purse_stays_where_it_is() -> void:
	GameState.add_currency("cubes", BigNum.from_float(5000000.0))
	_add(900.25)
	assert_true(SaveManager.save_game(false))
	var here := {0: 900.0}
	for k: int in range(1, 5):
		assert_true(Homeward.travel_to_planet(k, null))
		assert_eq(GameState.get_currency("cubes").to_float(), 0.0, "no money on planet %d" % k)
		assert_eq(GameState.get_currency("parts").to_float(), 0.0, "no Parts on planet %d" % k)
		assert_false(GameState.flags.has("late_start_robots"), "no robots on planet %d" % k)
		for id: String in GameState.flags:
			assert_false(id.begins_with("tier_") and float(GameState.flags[id]) > 0.0, "robots start at their first Mark on planet %d" % k)
		_add(10.0 * k)
		here[k] = 10.0 * k
		assert_true(SaveManager.save_game(false, k == 2))
		_use(1)
		assert_almost_eq(GameState.get_currency("parts").to_float(), float(here[k]), 0.001, "Continue on planet %d" % k)
	for k: int in [0, 3, 1, 4, 2, 0]:
		assert_true(Homeward.travel_to_planet(k, null))
		assert_almost_eq(GameState.get_currency("parts").to_float(), float(here[k]), 0.001, "its own Parts on planet %d" % k)
		assert_almost_eq(float(ProfileSlots.summary(1)["parts"]), float(here[k]), 0.001, "and on the title's card")
		assert_true(GameState.spend("parts", BigNum.from_float(1.0)))
		here[k] = float(here[k]) - 1.0
		assert_true(SaveManager.save_game(false))


func test_old_planets_keep_their_shared_purse_beside_a_new_one() -> void:
	_add(100.0)
	assert_true(SaveManager.save_game(false))
	assert_true(_fly(1, null))
	_add(50.0)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(2, null))
	assert_eq(GameState.get_currency("parts").to_float(), 0.0)
	_add(7.0)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_almost_eq(GameState.get_currency("parts").to_float(), 150.0 + KIT_PARTS, 0.001, "Verdance and Ochre still share")
	# The profile is lost: the newest world, one with its own Parts, still knows the shared amount.
	var before := CradleMode.to_dict()
	(before as Dictionary).erase(Parts.KEY)
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), before))
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(1))
	assert_true(SaveManager.load_game())
	assert_almost_eq(GameState.get_currency("parts").to_float(), 150.0 + KIT_PARTS, 0.001)
	assert_true(CradleMode.select_world(2))
	assert_true(SaveManager.load_game())
	assert_almost_eq(GameState.get_currency("parts").to_float(), 7.0, 0.001)
