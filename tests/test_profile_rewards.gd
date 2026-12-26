extends GutTest
## Real compressed saves, title-screen world selection, and the game_loaded
## hook. No user profile is read or written by this fixture.

const Locker := preload("res://systems/locker_items.gd")
const TRACK := "dune_caravan"
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log"]

var _state: Dictionary
var _previous: Array


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"]]
	SaveManager.dev_dir = "test_profile_rewards_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	GameState._income_log = []
	_use_profile(1)


func after_each() -> void:
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var folder := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(folder):
			for name_: String in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder.path_join(name_))
			DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	for key: String in STATE:
		GameState.set(key, _state[key])


func _use_profile(n: int) -> void:
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())
	else:
		GameState.new_game()


func _outfit() -> void:
	GameState.flags["locker_owned"] = true
	GameState.stats["hexes_cleaned"] = 120
	Glim.set_found()
	GameState.add_currency("cubes", BigNum.from_float(638.75))
	assert_true(Glim.buy_look("shells", "sunset"))
	assert_true(Glim.wear("shells", "sunset"))
	Glim.st()["owned"].append(Glim.key_of("hats", "cap_cobalt"))
	assert_true(Glim.equip_hat("cap_back_red"))
	assert_true(Glim.set_hat_initial("r"))
	Tunes.st()["first_cd"] = true
	assert_true(Tunes.grant("sunbaked", true))
	assert_true(Tunes.hold(TRACK))
	assert_true(Tunes.hold(TRACK))


func _check_funds(wallet: float, earned: float) -> void:
	assert_almost_eq(GameState.get_currency("cubes").to_float(), wallet, 0.00001)
	assert_almost_eq(BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float(), earned, 0.00001)


func test_stale_retired_slot_cannot_supply_a_campaign_wardrobe_or_discs() -> void:
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false))
	_outfit()
	SaveManager.slot = CradleMode.LEGACY_CHALLENGE_SLOT
	var path := SaveManager.slot_path()
	assert_true(SaveManager.write_dict(path, GameState.to_dict()))
	var original := FileAccess.get_sha256(path)
	assert_eq(CradleMode.bank(), 0)
	assert_true(CradleMode.select_world(0))
	assert_eq(SaveManager.slot, 0)
	assert_true(SaveManager.load_game())
	assert_false(Glim.hat_owned("cap_cobalt"))
	assert_true(Tunes.held().is_empty())
	assert_eq(FileAccess.get_sha256(path), original)


func test_profile_switch_keeps_paid_shell_hat_initial_spent_copy_and_wallet_separate() -> void:
	_outfit()
	assert_true(Tunes.spend_scratched(TRACK, false))
	CradleMode.bank()
	assert_true(SaveManager.save_game(false))
	_use_profile(2)
	assert_false(Glim.is_found())
	assert_false(Glim.look_unlocked("shells", "sunset"))
	assert_false(Glim.hat_owned("cap_cobalt"))
	assert_eq(Glim.hat_initial(), "")
	assert_eq(Tunes.play_count(TRACK), 0)
	assert_true(Tunes.held().is_empty())
	GameState.add_currency("cubes", BigNum.from_float(17.5))
	CradleMode.bank()
	assert_true(SaveManager.save_game(false))
	_use_profile(1)
	assert_true(Glim.look_unlocked("shells", "sunset"))
	assert_eq(Glim.worn("shells"), "sunset")
	assert_true(Glim.hat_owned("cap_mint"))
	assert_eq(Glim.equipped_hat(), "cap_back_red")
	assert_eq(Glim.hat_initial(), "R")
	assert_eq(Tunes.play_count(TRACK), 1)
	assert_eq(Tunes.held(), [TRACK])
	assert_eq(int(GameState.stats["scratched_cds_played"]), 1)
	_check_funds(488.75, 638.75)
	_use_profile(2)
	_check_funds(17.5, 17.5)
	assert_true(Glim.st()["owned"].is_empty())
	assert_true(Tunes.held().is_empty())


func test_case_and_equipment_move_through_an_older_slot_without_restoring_spent_copies() -> void:
	_outfit()
	CdFinds.pending()["s:morning_shift"] = {"hex": 70, "scratched": true}
	assert_true(SaveManager.save_game(false))
	Homeward.make_planet_world(1)
	assert_true(CradleMode.select_world(1))
	assert_eq(Glim.worn("shells"), "sunset")
	assert_eq(Glim.equipped_hat(), "cap_back_red")
	assert_eq(Glim.hat_initial(), "R")
	assert_true(CdFinds.pending().is_empty())
	assert_eq(Tunes.held(), [TRACK, TRACK])
	assert_true(Tunes.spend_scratched(TRACK, false))
	assert_true(Glim.wear("shells", "cherry"), "earned shell travels to a new world")
	assert_true(Glim.equip_hat(""))
	assert_true(Glim.set_hat_initial(""))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	CradleMode.restore_locker()
	_check_funds(488.75, 638.75)
	assert_eq(Glim.worn("shells"), "cherry")
	assert_true(Glim.look_unlocked("shells", "sunset"))
	assert_eq(Glim.equipped_hat(), "")
	assert_eq(Glim.hat_initial(), "")
	assert_true(CdFinds.pending().has("s:morning_shift"))
	assert_eq(Tunes.held(), [TRACK])
	assert_eq(Tunes.play_count(TRACK), 1)
	assert_true(Tunes.spend_scratched(TRACK, false))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.select_world(1))
	assert_true(SaveManager.load_game())
	assert_eq(Tunes.play_count(TRACK), 2)
	assert_true(Tunes.held().is_empty())
	assert_false(Tunes.can_play_scratched(TRACK))
	assert_false(Tunes.is_found(TRACK))


class LandingSlice extends Node3D:
	var building := false
	var patch: Patch
	var achievements: Achievements


class LandingHop extends HubHop:
	var succeeds := false

	func arrive_with(_sm: SiteManager, _lumi: Patch, _cam: SphereCam, _terrain: SphereTerrain, _to_i: int) -> bool:
		return succeeds


func test_touchdown_banks_the_achievement_before_an_immediate_return() -> void:
	var world: LandingSlice = autofree(LandingSlice.new())
	world.achievements = autofree(Achievements.new())
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = autofree(SliceOrbit.new())
	sites.so.w = world
	sites.so.globe = autofree(OrbitPlanet.new())
	var flight: LandingHop = autofree(LandingHop.new())
	sites.hop = flight
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	watch_signals(EventBus)
	await sites._arrive()
	assert_false(Achievements.met(Achievements.def("home_landed")), "an allocated slot and failed approach earn nothing")
	assert_false(SaveManager.has_save())
	flight.succeeds = true
	await sites._arrive()
	SaveManager.finish_write()
	var first := SaveManager.read_world(SaveManager.slot_path())
	assert_eq(first.get("stats", {}).get("planets_landed", 0), 1.0)
	var stamp := float(first.get("flags", {}).get("achievements", {}).get("home_landed", 0.0))
	assert_gt(stamp, 0.0)
	assert_false(Homeward.beat_done("ochre_arrive"), "the landing precedes the delayed welcome")
	assert_true(Homeward.travel_to_planet(0, null))
	await sites._arrive()
	SaveManager.finish_write()
	_use_profile(1)
	assert_eq(int(GameState.stats.get("planets_landed", 0)), 0, "no return trip credit on Verdance")
	assert_almost_eq(float(Achievements.unlocked_map().get("home_landed", 0.0)), stamp, 0.001)
	assert_true(Homeward.travel_to_planet(1, null))
	await sites._arrive()
	SaveManager.finish_write()
	assert_eq(int(GameState.stats.get("planets_landed", 0)), 2)
	assert_signal_emit_count(EventBus, "achievement_unlocked", 1)
	_use_profile(2)
	assert_false(Achievements.is_unlocked("home_landed"))
	assert_false(Achievements.met(Achievements.def("home_landed")))


func test_older_first_welcome_proves_a_landing_without_inventing_progress() -> void:
	var badge := Achievements.def("home_landed")
	Homeward.make_planet_world(1)
	Homeward.mark_beat(Homeward.ORBIT_LOG)
	assert_false(Achievements.met(badge), "departure alone cannot confirm a landing")
	Homeward.mark_beat("ochre_arrive")
	CradleMode.reload_for_profile()
	assert_true(Achievements.met(badge))
	assert_eq(int(GameState.stats.get("planets_landed", 0)), 0)
	assert_has(Achievements.check_all(50.0), "home_landed")
	assert_false("home_landed" in Achievements.check_all(60.0))
	assert_eq(Achievements.unlocked_map()["home_landed"], 50.0)


func test_interrupted_first_landing_keeps_the_outfit_and_only_unspent_discs() -> void:
	_outfit()
	GameState.flags["verdance_repair_route"] = false
	GameState.flags["skins_unlocked"] = ["aurora", "sprout", "bolt"]
	assert_true(LumiStyle.wear_preset("sprout"))
	assert_true(LumiStyle.save_look(1, LumiStyle.current(), "Garden"))
	assert_true(Tunes.spend_scratched(TRACK, false))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	# Stop before Ochre's first checkpoint. Continue must find Verdance.
	CradleMode.reload_for_profile()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_eq(SaveManager.slot, 0)
	assert_true(SaveManager.load_game())
	_check_funds(488.75, 638.75)
	assert_eq(Tunes.held(), [TRACK])
	assert_true(CradleMode.select_world(1))
	assert_eq(Tunes.play_count(TRACK), 1)
	assert_eq(Tunes.held(), [TRACK])
	assert_eq(Glim.worn("shells"), "sunset")
	assert_eq(Glim.equipped_hat(), "cap_back_red")
	assert_eq(Glim.hat_initial(), "R")
	assert_true(LumiStyle.same(LumiStyle.current(), LumiStyle.preset("sprout")))
	assert_eq(LumiStyle.look(1)["name"], "Garden")
	# The original disc found on Ochre retires the last preview. The old
	# Verdance slot must not restore that copy or the deleted outfit.
	assert_true(Tunes.grant(TRACK, true))
	assert_true(LumiStyle.wear_preset("bolt"))
	LumiStyle.delete_look(1)
	assert_true(SaveManager.save_game(false))
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	assert_true(Tunes.is_found(TRACK))
	assert_eq(Tunes.play_count(TRACK), 1)
	assert_true(Tunes.held().is_empty())
	assert_true(LumiStyle.same(LumiStyle.current(), LumiStyle.preset("bolt")))
	assert_true(LumiStyle.look(1).is_empty())
	_check_funds(488.75, 638.75)


func test_return_keeps_ochre_discoveries_and_receipts_without_replaying_them() -> void:
	_outfit()
	GameState.flags["verdance_repair_route"] = false
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	var kit := 4000.0
	GameState.add_currency("cubes", BigNum.from_float(kit))
	assert_true(Glim.buy("light"))
	assert_true(Tunes.spend_scratched(TRACK, false))
	GameState.flags["biomes_visited"] = ["dust_dunes", "frostcap", "neon_coast"]
	assert_true("biome_3" in Achievements.check_all(123.5))
	assert_true(Codex.unlock("animals:fennec"))
	assert_true(SaveManager.save_game(false))
	watch_signals(EventBus)
	assert_true(Homeward.travel_to_planet(0, null))
	_check_funds(488.75, 638.75)
	assert_eq(Glim.tier("light"), 1)
	assert_eq(Tunes.held(), [TRACK])
	assert_eq(Tunes.play_count(TRACK), 1)
	assert_true(GameState.flags.get("biomes_visited", []).is_empty())
	assert_eq(Achievements.unlocked_map().get("biome_3"), 123.5)
	assert_eq(Codex.unlocked_list().count("animals:fennec"), 1)
	# A quick quit before Verdance's next autosave still has the departure archive.
	_use_profile(2)
	assert_false(Achievements.is_unlocked("biome_3"))
	assert_false(Codex.is_unlocked("animals:fennec"))
	_use_profile(1)
	assert_eq(Achievements.unlocked_map().get("biome_3"), 123.5)
	assert_eq(Codex.unlocked_list().count("animals:fennec"), 1)
	assert_true(Tunes.spend_scratched(TRACK, false))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.select_world(1))
	assert_true(SaveManager.load_game())
	_check_funds(kit - 60.0, kit)
	assert_eq(Glim.tier("light"), 1)
	assert_eq(Glim.worn("shells"), "sunset")
	assert_eq(Tunes.play_count(TRACK), 2)
	assert_true(Tunes.held().is_empty())
	assert_eq(Codex.unlocked_list().count("animals:fennec"), 1)
	assert_signal_not_emitted(EventBus, "achievement_unlocked")
	assert_signal_not_emitted(EventBus, "codex_unlocked")


func test_legacy_world_keeps_the_first_known_unlock_date() -> void:
	var profile := {"current": 0}
	var first := {"achievements": {"biome_1": 100, "hex_1": true}, "codex": ["animals:cat"]}
	var second := {"achievements": {"biome_1": 40.5, "hex_2": true}, "codex": ["animals:cat", "animals:fennec"]}
	Locker.archive(profile, first)
	profile["current"] = 1
	Locker.restore(profile, second, {})
	assert_eq(second["achievements"], {"biome_1": 40.5, "hex_1": true, "hex_2": true})
	assert_eq(second["codex"], ["animals:cat", "animals:fennec"])
	Locker.archive(profile, second)
	profile["current"] = 0
	Locker.restore(profile, first, {})
	assert_eq(first["achievements"], second["achievements"])
	assert_eq(first["codex"], second["codex"])


func test_legacy_cases_contribute_each_physical_disc_once() -> void:
	var profile := {"current": 0}
	var first := {"songs": {"scratched": [TRACK, TRACK]}}
	var second := {"songs": {"scratched": [TRACK, "sunbaked"], "found": ["sunbaked"]}}
	var stale := [first.duplicate(true), second.duplicate(true)]
	Locker.archive(profile, first)
	profile["current"] = 1
	Locker.restore(profile, second, {})
	Locker.restore(profile, second, {})
	assert_eq(second["songs"]["scratched"], [TRACK, TRACK, TRACK])
	second["songs"]["scratched"].clear()
	second["songs"]["plays"] = {TRACK: 3}
	Locker.archive(profile, second)
	profile = JSON.parse_string(JSON.stringify(profile))
	for i: int in stale.size():
		profile["current"] = i
		Locker.restore(profile, stale[i], {})
		assert_true(stale[i]["songs"]["scratched"].is_empty())
		assert_eq(int(stale[i]["songs"]["plays"][TRACK]), 3)


func test_legacy_repaired_companion_needs_no_second_wakeup_on_travel() -> void:
	for pending: bool in [true, false]:
		var profile := {}
		Locker.archive(profile, {"glim_repaired": true, "glim_repair_pending": pending})
		GameState.flags = {}
		Locker.restore(profile, GameState.flags, {})
		assert_eq(Glim.is_found(), not pending)
