extends GutTest
## O012 (docs/opus/O012.md): the profile file lost or damaged while its backup is
## good. Base 6762a034 read only profile.save (and its .tmp): Continue forgot every
## later planet, and the next flight made a second Ochre with a second arrival kit.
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


func _relaunch() -> void:
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## Verdance -> Ochre -> Verdance with saves on both: two worlds, both files with backups.
func _two_planets() -> void:
	GameState.add_currency("parts", BigNum.from_float(37.25))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(SaveManager.save_game(false))
	GameState.add_currency("cubes", BigNum.from_float(12.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))


func _damage(kind: String) -> void:
	var p := CradleMode.profile_path()
	assert_true(FileAccess.file_exists(p + SaveManager.BACKUP_EXT), "a good profile backup")
	if kind == "missing":
		DirAccess.remove_absolute(p)
	else:  # reads as JSON, wrong types
		var f := FileAccess.open_compressed(p, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		f.store_string(JSON.stringify({"version": 1, "worlds": 3, "current": "x"}))


func test_a_lost_profile_file_keeps_every_planet_and_one_arrival_kit(kind: String = use_parameters(["missing", "shape"])) -> void:
	_two_planets()
	var parts := _parts()
	_damage(kind)
	_relaunch()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(SaveManager.load_game())
	assert_eq(CradleMode.worlds().size(), 2, "Ochre is still on the world list")
	assert_eq(Homeward.world_of(1), 1)
	assert_true(Homeward.travel_to_planet(1, null))
	assert_eq(SaveManager.slot, 1, "the same Ochre, not a new world")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), float(Homeward.arrival_kit(1)["cubes"]) + 12.0, 0.00001)
	assert_almost_eq(_parts(), parts, 0.00001, "no second arrival kit")
