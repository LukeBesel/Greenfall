extends GutTest
## [worlds2] Save profiles (autoload/SaveManager.gd profile folders, systems/profile_slots.gd,
## ui/profile_picker.gd): migrating pre-profile saves into profile 1, profiles kept apart (worlds,
## Heirlooms, slots), summaries, rename and delete, and per-profile Steam Cloud names.

const SCRATCH: String = "user://test_profiles_scratch"
const TITLE := preload("res://ui/main_menu.gd")

var _keep: Array


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile.duplicate(true), CradleMode.persist,
		CradleMode.path_override, GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world, GameState.districts,
		GameState.currencies.duplicate(), Economy.planet.get("name", "Verdance"), GameState.reload_in_memory]
	SaveManager.dev_dir = "profiles_test"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	ProfileSlots.dev_summaries = {}


func after_each() -> void:
	_wipe(SaveManager.root_dir())
	_wipe(SCRATCH)
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	GameState.flags = _keep[6]
	GameState.stats = _keep[7]
	GameState.world = _keep[8]
	GameState.districts = _keep[9]
	GameState.currencies = _keep[10]
	Economy.planet["name"] = _keep[11]
	GameState.reload_in_memory = _keep[12]
	Later.pretend = Later.NO
	Later.asked.clear()
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _save(path: String, d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	assert_true(SaveManager.write_dict(path, d))


# --- Migration -------------------------------------------------------------------------------

func test_old_saves_move_into_profile_one() -> void:
	_save(SCRATCH.path_join("slot_0.save"), {"saved_unix": 5.0, "flags": {"m": "verdance"}})
	_save(SCRATCH.path_join("slot_1.save"), {"saved_unix": 6.0})
	_save(SCRATCH.path_join("profile.save"), {"starseeds": 12.0, "worlds": [{"index": 0, "seed": 4471, "slot": 0}]})
	assert_eq(SaveManager.migrate_to_profiles(SCRATCH), 3)
	for nm: String in ["slot_0.save", "slot_1.save", "profile.save"]:
		assert_false(FileAccess.file_exists(SCRATCH.path_join(nm)), "%s left the root" % nm)
		assert_true(FileAccess.file_exists(SCRATCH.path_join("p1").path_join(nm)), "%s is in p1" % nm)
	assert_eq(str(SaveManager.read_dict(SCRATCH.path_join("p1/slot_0.save"))["flags"]["m"]), "verdance", "contents intact")
	assert_eq(SaveManager.migrate_to_profiles(SCRATCH), 0, "runs once")


func test_migration_never_overwrites_profile_one() -> void:
	_save(SCRATCH.path_join("p1/slot_0.save"), {"flags": {"m": "new"}})
	_save(SCRATCH.path_join("slot_0.save"), {"flags": {"m": "old"}})
	assert_eq(SaveManager.migrate_to_profiles(SCRATCH), 0)
	assert_eq(str(SaveManager.read_dict(SCRATCH.path_join("p1/slot_0.save"))["flags"]["m"]), "new")
	assert_eq(SaveManager.migrate_to_profiles(SCRATCH + "_missing"), 0)


func test_migrated_profile_loads_as_profile_one() -> void:
	var root: String = SaveManager.root_dir()
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.profile["starseeds"] = 33.0
	_save(root.path_join("profile.save"), CradleMode.to_dict())
	_save(root.path_join("slot_0.save"), GameState.to_dict())
	SaveManager.migrate_to_profiles(root)
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	assert_almost_eq(CradleMode.starseeds(), 33.0, 0.001)
	assert_true(SaveManager.has_save(0))
	assert_eq(SaveManager.slot_path(0), root.path_join("p1/slot_0.save"))


# --- Isolation --------------------------------------------------------------------------------

func test_profiles_keep_their_own_worlds_and_heirlooms() -> void:
	CradleMode.profile["starseeds"] = 50.0
	(CradleMode.profile["heirlooms"] as Dictionary)["deep_hopper"] = 2
	CradleMode._add_world()
	assert_true(CradleMode.save_profile())
	GameState.flags["marker"] = "p1"
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict()))
	# Profile 2 starts empty: just Verdance, no Heirlooms, no save.
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	assert_eq(CradleMode.worlds().size(), 1)
	assert_eq(CradleMode.heirloom_total(), 0)
	assert_eq(CradleMode.starseeds(), 0.0)
	assert_false(SaveManager.has_save(0), "profile 2 does not see profile 1's slot")
	CradleMode.profile["starseeds"] = 3.0
	CradleMode.save_profile()
	GameState.flags["marker"] = "p2"
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	# Back to profile 1: as it was.
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	assert_eq(CradleMode.worlds().size(), 2)
	assert_eq(CradleMode.heirloom_level("deep_hopper"), 2)
	assert_almost_eq(CradleMode.starseeds(), 50.0, 0.001)
	assert_true(SaveManager.load_game())
	assert_eq(str(GameState.flags["marker"]), "p1")
	assert_eq(SaveManager.read_profile_choice(), 1, "the choice is remembered")
	SaveManager.set_profile(2)
	assert_eq(SaveManager.read_profile_choice(), 2)


func test_new_game_in_one_profile_leaves_the_others() -> void:
	CradleMode.profile["name"] = "Mira"
	CradleMode.profile["starseeds"] = 9.0
	CradleMode.save_profile()
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	CradleMode.profile["starseeds"] = 4.0
	CradleMode.save_profile()
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	ProfilePicker.start_new_game()
	assert_eq(CradleMode.starseeds(), 0.0)
	assert_false(SaveManager.has_save(0))
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	assert_almost_eq(CradleMode.starseeds(), 9.0, 0.001)
	assert_eq(str(CradleMode.profile.get("name")), "Mira")


func test_delete_profile_erases_only_that_one() -> void:
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	CradleMode.save_profile()
	SaveManager.set_profile(3)
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	SaveManager.delete_profile(3)
	assert_false(SaveManager.has_save(0))
	assert_true(ProfileSlots.summary(3)["empty"])
	SaveManager.set_profile(1)
	assert_true(SaveManager.has_save(0))
	assert_false(ProfileSlots.summary(1)["empty"])


func test_ochre_and_verdance_keep_their_own_yards_on_an_immediate_round_trip() -> void:
	var before := GameState.to_dict()
	var old_hud := Homeward.hud_override
	Homeward.hud_override = 0.0
	Homeward.state()["drive"] = 5
	Homeward.state()["pct"]["verdance"] = 0.15
	CradleMode.apply_current()
	GameState.flags["verdance_repair_route"] = true
	GameState.flags["rocket_tier"] = 3
	GameState.orbit = {"schema": 2, "planet_id": "verdance", "rocket_owned": true, "rocket_site": 4}
	for i: int in [9, 7, 8, 2, 4]:
		HubPlan.state(i)["woken"] = true
	_save(SaveManager.slot_path(0), GameState.to_dict())
	assert_eq(SystemMap.launch_blocker(null, 1), "")
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(OrbitSites.prepare_arrival())
	assert_eq(Homeward.current_planet(), 1)
	assert_eq(HubPlan.restored_main("ochre"), 1, "a new world starts with its own yard")
	var kit := GameState.get_currency("cubes").to_float()
	_save(SaveManager.slot_path(1), GameState.to_dict())
	assert_false(Homeward.leave_ready(1))
	assert_eq(SystemMap.launch_blocker(null, 0), "")
	assert_true(Homeward.travel_to_planet(0, null))
	assert_true(OrbitSites.prepare_arrival())
	assert_eq(Homeward.current_planet(), 0)
	assert_eq(HubPlan.restored_main("verdance"), 6)
	assert_eq(GameState.orbit["rocket_site"], 0)
	assert_eq(SystemMap.launch_blocker(null, 1), "")
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(OrbitSites.prepare_arrival())
	assert_eq(CradleMode.worlds().size(), 2, "both destinations reuse their original slots")
	assert_eq(GameState.get_currency("cubes").to_float(), kit, "the return grants no second landing kit")
	GameState.from_dict(before)
	Homeward.hud_override = old_hud
	Research.reload()


func test_unreadable_destination_cannot_steal_the_departure_slot() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	CradleMode.apply_current()
	# An interrupted write exists but cannot be loaded as a world.
	_save(SaveManager.slot_path(0) + ".tmp", {})
	assert_true(SaveManager.has_save(0))
	assert_false(Homeward.travel_to_planet(0, null))
	assert_eq(CradleMode.current_index(), 1)
	assert_eq(SaveManager.slot, 1)
	assert_eq(Economy.planet["name"], "Ochre")
	assert_eq(int(SaveManager.read_save(CradleMode.profile_path())["current"]), 1)
	assert_false(GameState.flags.has("arrived_from_rocket"))
	assert_false(GameState.stats.has("planet_flights"))


func test_interrupted_first_landing_continues_from_latest_saved_planet() -> void:
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(2)
	CradleMode.profile["current"] = 2
	CradleMode.profile["starseeds"] = 17.0
	assert_true(CradleMode.save_profile())
	_save(SaveManager.slot_path(0), {"saved_unix": 10.0})
	_save(SaveManager.slot_path(1), {"saved_unix": 20.0, "orbit": {"planet_id": "ochre", "rocket_owned": true}})
	_save(SaveManager.profile_dir(2).path_join("slot_0.save"), {"saved_unix": 99.0})
	CradleMode.reload_for_profile()
	assert_false(SaveManager.has_save(), "Tidewell never reached its first save")
	var saved := CradleMode.read_continue_save()
	assert_eq(saved.get("orbit", {}), {"planet_id": "ochre", "rocket_owned": true})
	assert_eq(CradleMode.current_index(), 1)
	assert_eq(SaveManager.slot, 1)
	assert_eq(CradleMode.worlds().size(), 3)
	assert_eq(CradleMode.starseeds(), 17.0)
	assert_eq(int(SaveManager.read_save(CradleMode.profile_path())["current"]), 2, "the title did not rewrite the profile")
	assert_true(SaveManager.has_save(0) and SaveManager.has_save(1))


func test_a_temporary_checkpoint_counts_as_played_and_current_slot_has_priority() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	CradleMode.apply_current()
	assert_true(CradleMode.read_continue_save().is_empty())
	assert_false(TITLE._played(1))
	_save(SaveManager.slot_path(0) + ".tmp", {"saved_unix": 20.0})
	assert_true(TITLE._played(1), "a crash during the rename never frees this profile for New profile")
	assert_eq(float(CradleMode.read_continue_save()["saved_unix"]), 20.0)
	assert_eq(SaveManager.slot, 0)
	_save(SaveManager.slot_path(1), {"saved_unix": 10.0})
	CradleMode.profile["current"] = 1
	CradleMode.apply_current()
	assert_eq(float(CradleMode.read_continue_save()["saved_unix"]), 10.0, "a valid selected planet always wins")
	assert_eq(SaveManager.slot, 1)


func test_retrying_an_unsaved_planet_from_the_picker_brings_the_ship() -> void:
	var before := GameState.to_dict()
	Homeward.make_planet_world(1)
	CradleMode.apply_current()
	_save(SaveManager.slot_path(0), {"flags": {"achievements": {"first": true}}})
	assert_true(CradleMode.select_world(1))
	assert_true(GameState.reload_in_memory)
	assert_true(bool(GameState.flags.get("arrived_from_rocket", false)))
	assert_eq(int(GameState.flags.get("home_arrived_planet", -1)), 1)
	assert_false(GameState.flags.has("home_first_orbit"), "an unsaved chart entry is not an earned departure")
	assert_eq(GameState.flags.get("achievements", {}), {"first": true})
	assert_true(SaveManager.has_save(0))
	GameState.from_dict(before)


func test_interrupted_first_orbit_keeps_its_mark_until_the_ochre_checkpoint() -> void:
	var before := GameState.to_dict()
	GameState.orbit = {}
	CradleMode.apply_current()
	Homeward.state()["drive"] = 5
	Homeward.state()["pct"]["verdance"] = Homeward.leave_pct(0)
	for entry: Dictionary in HubPlan.entries("verdance"):
		HubPlan.state(int(entry["site"]))["woken"] = true
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(Homeward.beat_done(Homeward.ORBIT_LOG))
	assert_true(LoadingScreen.opening_flight("ochre", "Ochre", GameState.flags))
	var kit: Array = GameState.flags.get("late_start_robots", []).duplicate()
	var parts := GameState.get_currency("parts").to_float()
	# Close under the loader, then retry from the saved pad or directly
	# from the title's world picker. Neither retry can duplicate the kit.
	for picker: bool in [false, true]:
		CradleMode.reload_for_profile()
		assert_false(CradleMode.read_continue_save().is_empty())
		assert_eq(SaveManager.slot, 0)
		assert_true(SaveManager.load_game())
		assert_true(CradleMode.select_world(1) if picker else Homeward.travel_to_planet(1, null))
		assert_false(SaveManager.has_save())
		var destination := LoadingScreen.flight_name("res://scenes/slice.tscn", "ochre", GameState.flags.get("arrived_from_rocket", false))
		assert_true(LoadingScreen.opening_flight("ochre", destination, GameState.flags), "show the mark when retrying via %s" % ("picker" if picker else "rocket"))
		assert_eq(GameState.flags.get("late_start_robots", []), kit)
		assert_eq(GameState.get_currency("parts").to_float(), parts)
		assert_eq(Homeward.state()["beats"].count(Homeward.ORBIT_LOG), 1)
	# Even an immediate return before WREN's welcome has a real destination save.
	for flag: String in ["arrived_from_rocket", "home_arrived_planet", "home_first_orbit"]:
		GameState.flags.erase(flag)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_false(GameState.flags.has("home_first_orbit"))
	assert_true(Homeward.travel_to_planet(1, null))
	assert_false(GameState.flags.has("home_first_orbit"))
	GameState.from_dict(before)


func test_a_legacy_ochre_welcome_cannot_repeat_first_orbit_on_a_missing_slot() -> void:
	var before := GameState.to_dict()
	Homeward.make_planet_world(1)
	Homeward.mark_beat(Homeward.ORBIT_LOG)
	Homeward.mark_beat("ochre_arrive")
	CradleMode.apply_current()
	assert_true(CradleMode.select_world(1))
	assert_false(GameState.flags.has("home_first_orbit"))
	GameState.from_dict(before)


func test_continue_and_profile_cards_preview_valid_world_copies_without_rewriting_them() -> void:
	CradleMode.apply_current()
	var path := SaveManager.slot_path()
	_save(path, {"version": 1, "stats": {"time_played": 12.0}})
	_save(path, {"currencies": []})
	_save(path + ".tmp", {"stats": {"time_played": 25.0}})
	assert_eq(CradleMode.read_continue_save()["stats"]["time_played"], 25.0)
	assert_eq(ProfileSlots.summary(1)["time_s"], 25.0)
	_save(path + ".tmp", {"flags": "bad"})
	var sibling := SaveManager.profile_dir(2).path_join("slot_0.save")
	_save(sibling, {"saved_unix": 99.0})
	var legacy := SaveManager.root_dir().path_join("slot_0.save")
	_save(legacy, {"saved_unix": 100.0})
	var hashes := {}
	for file: String in [path, path + ".tmp", path + SaveManager.BACKUP_EXT, sibling, legacy]:
		hashes[file] = FileAccess.get_sha256(file)
	var old := CradleMode.read_continue_save()
	assert_eq(int(old["version"]), 1)
	assert_eq(ProfileSlots.summary(1)["time_s"], 12.0)
	assert_eq(ProfileSlots.summary(2)["saved_unix"], 99.0)
	assert_eq(int(SaveManager.migrate(old)["version"]), GameState.SAVE_VERSION)
	for file: String in hashes:
		assert_eq(FileAccess.get_sha256(file), hashes[file])
	assert_false(FileAccess.file_exists(path + SaveManager.BROKEN_EXT))


func test_inactive_card_skips_retired_slot_but_keeps_a_real_ninth_world() -> void:
	var dir := SaveManager.profile_dir(2)
	var path := ProfileSlots.profile_file(2)
	var raw := {"current": 2, "name": "Mira", "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "stats": {"time_played": 18.0}},
		{"index": 1, "slot": 9, "name": "Retired", "stats": {"time_played": 800.0}},
		{"index": 9, "slot": 12, "name": "Quinaris", "stats": {"time_played": 82.0}}]}
	_save(path, raw)
	_save(dir.path_join("slot_0.save"), {"stats": {"time_played": 8.0}})
	_save(dir.path_join("slot_9.save"), {"stats": {"time_played": 900.0}, "parts": [{}, {}]})
	_save(dir.path_join("slot_12.save"), {"stats": {"time_played": 7.0}, "parts": [{}]})
	var card := ProfileSlots.summary(2)
	assert_eq(card.worlds, 2)
	assert_eq(card.world, "Quinaris")
	assert_eq(card.time_s, 25.0)
	assert_eq(card.parts, 1.0)
	raw.current = 1
	_save(path, raw)
	var original := FileAccess.get_sha256(path)
	card = ProfileSlots.summary(2)
	assert_eq(card.name, "Mira")
	assert_eq(card.world, "Verdance")
	assert_eq(card.time_s, 90.0)
	assert_eq(card.parts, 0.0)
	assert_eq(FileAccess.get_sha256(path), original)
	assert_eq(SaveManager.profile_slot, 1)


func test_invalid_selected_world_falls_back_to_another_planets_valid_backup() -> void:
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	CradleMode.apply_current()
	assert_true(CradleMode.save_profile())
	var profile_hash := FileAccess.get_sha256(CradleMode.profile_path())
	_save(SaveManager.slot_path(1), {"stats": "bad"})
	_save(SaveManager.slot_path(0), {"saved_unix": 10.0})
	_save(SaveManager.slot_path(0), {"orbit": []})
	_save(SaveManager.profile_dir(2).path_join("slot_0.save"), {"saved_unix": 99.0})
	assert_eq(CradleMode.read_continue_save()["saved_unix"], 10.0)
	assert_eq(SaveManager.slot, 0)
	assert_false(CradleMode.select_world(1))
	assert_eq(CradleMode.current_index(), 0)
	assert_eq(FileAccess.get_sha256(CradleMode.profile_path()), profile_hash)
	assert_false(CradleMode.profile.has("locker"))


func test_damaged_only_slot_cannot_start_over_via_the_profile_picker() -> void:
	CradleMode.apply_current()
	var path := SaveManager.slot_path()
	_save(path, {"flags": "bad"})
	_save(SaveManager.profile_dir(2).path_join("slot_0.save.bak"), {"saved_unix": 99.0})
	assert_true(CradleMode.read_continue_save().is_empty())
	assert_false(ProfileSlots.summary(1)["empty"])
	assert_true(ProfileSlots.summary(2)["empty"], "a backup alone is an erased slot")
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	watch_signals(picker)
	picker._continue(1)
	assert_signal_not_emitted(picker, "go")
	assert_true(picker.visible)
	assert_eq(picker._subtitle.text, ProfilePicker.summary_text(ProfileSlots.summary(1))[0])
	assert_eq(SaveManager.read_dict(path), {"flags": "bad"})
	assert_false(FileAccess.file_exists(CradleMode.profile_path()))


## [loading] Ochre is on the list, nobody has landed on it.
func _page_with_a_new_planet() -> ProfilePicker:
	CradleMode.apply_current()
	_save(SaveManager.slot_path(0), GameState.to_dict())
	Homeward.make_planet_world(1)
	assert_true(CradleMode.save_profile())
	assert_true(CradleMode.lands_anew(1))
	var p := ProfilePicker.new()
	add_child_autofree(p)
	p.open_picker()
	watch_signals(p)
	return p


## In the title's first seconds the game's scripts still compile, and a first landing needs them.
func test_a_first_landing_asked_for_early_waits_with_the_page_locked() -> void:
	var p := _page_with_a_new_planet()
	Later.pretend = Later.COMPILING
	p._continue_world(1)
	assert_eq(p._subtitle.text, tr("Loading"))
	assert_eq(p.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_DISABLED, "nothing else to press")
	await wait_process_frames(3)
	assert_signal_not_emitted(p, "go")
	assert_eq(CradleMode.current_index(), 0)
	Later.pretend = Later.NO
	await wait_process_frames(3)
	assert_signal_emit_count(p, "go", 1)
	assert_eq(CradleMode.current_index(), 1)


func test_a_landing_given_up_while_it_waited_does_not_come_back() -> void:
	var p := _page_with_a_new_planet()
	Later.pretend = Later.COMPILING
	p._continue_world(1)
	p.close_picker()
	p.open_picker()
	assert_ne(p._subtitle.text, tr("Loading"))
	Later.pretend = Later.NO
	await wait_process_frames(3)
	assert_signal_not_emitted(p, "go", "given up")
	assert_eq(CradleMode.current_index(), 0)
	Later.pretend = Later.COMPILING
	p._continue_world(1)
	p._use(2)
	Later.pretend = Later.NO
	await wait_process_frames(3)
	assert_signal_not_emitted(p, "go", "another profile by then")
	assert_eq(CradleMode.current_index(), 0)


## What a landing cut off mid-write leaves is no save: it is prepared again, and waits like a new one.
func test_a_cut_landing_waits_for_the_scripts_too() -> void:
	var p := _page_with_a_new_planet()
	var cut: String = SaveManager.slot_path(int(CradleMode.worlds()[1]["slot"])) + ".tmp"
	var f := FileAccess.open(cut, FileAccess.WRITE)
	f.store_string("cut")
	f.close()
	assert_false(CradleMode.lands_anew(1), "it looks like a save")
	Later.pretend = Later.COMPILING
	Later.asked.clear()
	p._continue_world(1)
	assert_eq(p._subtitle.text, tr("Loading"))
	assert_eq(Later.asked, PackedStringArray())
	Later.pretend = Later.NO
	await wait_process_frames(3)
	assert_signal_emit_count(p, "go", 1)


# --- Summaries, names -----------------------------------------------------------------------

func test_summary_from_profile_and_save() -> void:
	var prof: Dictionary = {"current": 1, "name": "Mira", "worlds": [
		{"name": "Verdance", "slot": 0, "stats": {"time_played": 3600.0}},
		{"name": "Quinaris", "slot": 1, "stats": {"time_played": 999999.0}}]}
	var ms: Array = Bloom.milestones()
	var done: Array = [str(ms[0]["id"])] if not ms.is_empty() else []
	var save: Dictionary = {"stats": {"time_played": 1800.0}, "flags": {"last_district": "Upton Ferry", "bloom_done": done}, "saved_unix": 77.0,
		"currencies": {"cubes": BigNum.from_float(3400).serialize(), "seeds": BigNum.from_float(120).serialize()}, "parts": [{}, {}, {}]}
	var s: Dictionary = ProfileSlots.summary_from(prof, save, 1)
	assert_false(s["empty"])
	assert_eq(s["name"], "Mira")
	assert_almost_eq(float(s["time_s"]), 5400.0, 0.01, "archived worlds + the current save (not its stale archive)")
	assert_eq(int(s["worlds"]), 2)
	assert_eq(s["world"], "Quinaris")
	assert_eq(s["district"], "Upton Ferry")
	assert_eq(int(s["bloom_pct"]), int(round(100.0 / maxf(ms.size(), 1))))
	assert_true(ProfileSlots.summary_from({}, {}, 3)["empty"])
	assert_eq(ProfileSlots.summary_from({}, {}, 3)["name"], TranslationServer.translate("Profile %d") % 3)
	var lines: Array[String] = ProfilePicker.summary_text(s)
	assert_string_contains(lines[0], "Quinaris")
	assert_string_contains(lines[1], "Upton Ferry")
	assert_almost_eq(float(s["cubes"]), 3400.0, 0.01)
	assert_false(s.has("seeds"), "seeds are no longer a currency")
	assert_false(lines[1].contains(TranslationServer.translate("%s seeds") % ""), lines[1])
	assert_eq(int(s["parts"]), 3)


func test_rename() -> void:
	assert_eq(ProfileSlots.clean_name("  Mira's farm  "), "Mira's farm")
	assert_eq(ProfileSlots.clean_name("a\nb"), "a b")
	assert_eq(ProfileSlots.clean_name("x".repeat(60)).length(), ProfileSlots.NAME_MAX)
	assert_false(ProfileSlots.rename(2, "   "), "no empty names")
	assert_true(ProfileSlots.rename(2, "Second"))
	assert_eq(ProfileSlots.summary(2)["name"], "Second", "written to profile 2's file")
	assert_true(ProfileSlots.rename(1, "First"))
	assert_eq(str(CradleMode.profile["name"]), "First", "the active profile renames in memory too")
	CradleMode.reset_all()
	assert_eq(str(CradleMode.profile["name"]), "First", "New Game keeps the profile's name")


func test_picker_cards_and_focus_grid() -> void:
	# Rename shows only with a keyboard ([g7]); an earlier test may leave the last input on a pad.
	var was_pad: bool = Settings.last_input_pad
	Settings.last_input_pad = false
	CradleMode.save_profile()
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	var p := ProfilePicker.new()
	add_child_autofree(p)
	assert_eq(p._grid.size(), SaveManager.PROFILES + 1, "three slots and Back")
	var row1: Array = p._grid[0]
	assert_eq(row1.size(), 4, "Continue / New / Rename / Delete")
	assert_eq((p._grid[1] as Array).size(), 2, "an empty slot: New / Rename")
	var b: Button = row1[3]
	assert_eq(b.get_node(b.focus_neighbor_bottom), (p._grid[1] as Array)[1], "down clamps to the row below")
	assert_eq(b.get_node(b.focus_neighbor_left), row1[2])
	Settings.last_input_pad = was_pad


## The title has no new profile button, so the Profiles page must offer one on every slot nobody has
## played, also one that was only given a name; never on a played one or one that lists planets.
func test_a_slot_with_only_a_name_still_takes_a_new_profile() -> void:
	assert_true(ProfileSlots.is_free(2))
	assert_true(ProfileSlots.rename(2, "Mira"))
	assert_true(ProfileSlots.is_free(2), "a name alone is not a game")
	var d := CradleMode.default_profile()
	d["worlds"] = [{"name": "Verdance", "slot": 0}, {"name": "Ochre", "slot": 1}]
	_save(ProfileSlots.profile_file(3), d)
	assert_false(ProfileSlots.is_free(3), "two planets with their saves missing: never offered")
	var p := ProfilePicker.new()
	add_child_autofree(p)
	assert_eq(((p._grid[1] as Array)[0] as Button).text, tr("New profile"))
	assert_ne(((p._grid[2] as Array)[0] as Button).text, tr("New profile"))
	_save(SaveManager.profile_dir(2).path_join("slot_0.save"), GameState.to_dict())
	assert_false(ProfileSlots.is_free(2), "played now")


func test_the_arrow_keys_and_enter_reach_new_profile() -> void:
	CradleMode.save_profile()
	SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict())
	var p := ProfilePicker.new()
	add_child_autofree(p)
	p.open_picker()
	await wait_process_frames(3)
	for key: Key in [KEY_DOWN, KEY_ENTER]:
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.keycode = key
			e.physical_keycode = key
			e.pressed = down
			Input.parse_input_event(e)
			await wait_process_frames(2)
	assert_not_null(p._dialog, "Down, then Enter, asks for the new profile's name")
	if p._dialog:
		assert_not_null(p._dialog.find_child("PilotName", true, false))


# --- Steam Cloud -----------------------------------------------------------------------------

class FakeCloud:
	extends Object
	var files: Dictionary = {}
	func isCloudEnabledForAccount() -> bool: return true
	func isCloudEnabledForApp() -> bool: return true
	func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
		files[n] = data
		return true
	func fileRead(n: String, _size: int) -> Dictionary: return {"ret": files.has(n), "buf": files.get(n, PackedByteArray())}
	func fileExists(n: String) -> bool: return files.has(n)
	func getFileSize(n: String) -> int: return (files.get(n, PackedByteArray()) as PackedByteArray).size()
	func getFileCount() -> int: return files.size()
	func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}


func test_cloud_names_keep_profiles_apart() -> void:
	assert_eq(SteamCloud.cloud_name("user://saves/p2/slot_0.save"), "p2_slot_0.save")
	assert_eq(SteamCloud.cloud_name("user://saves/p1/profile.save"), "p1_profile.save")
	assert_eq(SteamCloud.cloud_name("user://saves/slot_0.save"), "slot_0.save")
	var fake := FakeCloud.new()
	var cloud := SteamCloud.new(fake)
	_save(SCRATCH.path_join("p1/slot_0.save"), {"saved_unix": 10.0, "flags": {"m": "one"}})
	_save(SCRATCH.path_join("p2/slot_0.save"), {"saved_unix": 20.0, "flags": {"m": "two"}})
	cloud.sync_dir(SCRATCH.path_join("p1"), "p1_")
	cloud.sync_dir(SCRATCH.path_join("p2"), "p2_")
	assert_true(fake.files.has("p1_slot_0.save") and fake.files.has("p2_slot_0.save"), "same slot, two profiles, two cloud files")
	assert_almost_eq(SteamCloud.saved_unix_of_bytes(fake.files["p1_slot_0.save"]), 10.0, 0.01)
	# A fresh PC pulls each profile back into its own folder.
	_wipe(SCRATCH)
	cloud.sync_dir(SCRATCH.path_join("p2"), "p2_")
	assert_eq(str(SaveManager.read_dict(SCRATCH.path_join("p2/slot_0.save"))["flags"]["m"]), "two")
	assert_false(FileAccess.file_exists(SCRATCH.path_join("p1/slot_0.save")))
	# Cloud saves from before profiles become profile 1's.
	fake.files = {}
	_save(SCRATCH.path_join("legacy/slot_0.save"), {"saved_unix": 30.0, "flags": {"m": "legacy"}})
	fake.files["slot_0.save"] = FileAccess.get_file_as_bytes(SCRATCH.path_join("legacy/slot_0.save"))
	assert_eq(cloud.adopt_legacy("p1_"), 1)
	assert_true(fake.files.has("p1_slot_0.save"))
	assert_eq(cloud.adopt_legacy("p1_"), 0, "once")
	fake.free()


func test_pilot_name_waits_for_confirmation_and_survives_reload() -> void:
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	picker.open_picker()
	var before := SaveManager.profile_slot
	picker._new(2, true)
	assert_eq(SaveManager.profile_slot, before)
	var entry := picker._dialog.find_child("PilotName", true, false) as LineEdit
	assert_not_null(entry)
	entry.text = "   Sol  "
	var starts := [0]
	picker.go.connect(func() -> void: starts[0] += 1)
	entry.text_submitted.emit(entry.text)
	entry.text_submitted.emit(entry.text)
	assert_eq(starts[0], 1)
	assert_eq(SaveManager.profile_slot, 2)
	CradleMode.reload_for_profile()
	assert_eq(CradleMode.profile.get("name"), "Sol")
	assert_true(ProfilePicker.start_new_game("  "))
	assert_eq(CradleMode.profile.get("name"), "Sol")


func test_pilot_name_paste_never_splits_a_visible_character() -> void:
	var prefix := "a".repeat(ProfileSlots.NAME_MAX - 1)
	var entry := LineEdit.new()
	add_child_autofree(entry)
	ProfilePicker._limit_name(entry)
	for tail: String in ["e\u0301", "🇺🇸", "👩‍🚀", "🤖"]:
		entry.text = prefix + tail
		entry.text_changed.emit(entry.text)
		assert_eq(entry.text, prefix + tail if tail.length() == 1 else prefix)
		assert_eq(ProfileSlots.clean_name(entry.text), entry.text)
	assert_eq(ProfileSlots.clean_name("Ada\rLumi"), "Ada Lumi")
