extends GutTest
## O018 (docs/opus/O018.md): three save profiles played one after another in one process.
## The real title-to-game probe (tools/opus/o018) found no leaked world, song, achievement or
## research state. This pins the cheap part of that: profile switches through
## SaveManager.set_profile + CradleMode.reload_for_profile + load_game, with research effects
## (a static cache in Research), song plays and achievements made in profile 1 only.
## Fixture copied from tests/test_campaign_parts.gd (real files, private dev dir).

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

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
	for n: int in [1, 2, 3]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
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
		assert_true(SaveManager.load_game(), "profile %d loads" % profile)


func _reach() -> float:
	return Research.stat_mod("scoop_reach", 1.0)


func test_profile_state_stays_in_its_profile() -> void:
	_use(1)
	var base_reach := _reach()
	Research.state()["done"] = ["scoop_beam"]  # +0.5 scoop reach
	Tunes.note_play("sunbaked")
	GameState.flags["achievements"] = {"o018_probe": true}
	GameState.add_currency("cubes", BigNum.from_float(777.0))
	assert_almost_eq(_reach(), base_reach + 0.5, 1e-6, "profile 1 has its research")
	assert_true(SaveManager.save_game(false))
	for p: int in [2, 3]:
		_use(p)
		assert_true(SaveManager.save_game(false), "profile %d gets a save" % p)
	for p: int in [2, 3, 2, 3]:
		_use(p)
		assert_almost_eq(_reach(), base_reach, 1e-6, "profile %d: no research from profile 1 (static cache)" % p)
		assert_eq(Tunes.play_count("sunbaked"), 0, "profile %d: no song plays from profile 1" % p)
		assert_false((GameState.flags.get("achievements", {}) as Dictionary).has("o018_probe"), "profile %d: no achievement" % p)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 1e-6, "profile %d: own wallet" % p)
	_use(1)
	assert_almost_eq(_reach(), base_reach + 0.5, 1e-6, "profile 1 gets its research back")
	assert_eq(Tunes.play_count("sunbaked"), 1)
	assert_true((GameState.flags.get("achievements", {}) as Dictionary).has("o018_probe"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 777.0, 1e-6)
