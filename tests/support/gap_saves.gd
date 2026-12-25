extends GutTest
## For test_gap_lost_profile.gd, test_gap_recover_planet.gd and test_gap_settlement.gd: every test gets a
## save folder of its own with real files in it, and the game is put back afterwards.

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
	SaveManager.dev_dir = "test_gap_saves_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	start_game()


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.damage_notice = ""
	CradleMode.recovered_notice = ""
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


## What the title does: it reads the profile and continues its world.
func start_game() -> void:
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game(), "the world loads")


func save() -> void:
	assert_true(SaveManager.save_game(false), "saved")
	assert_true(CradleMode.save_profile(), "and its profile")


## Lumi flies to planet `k` with `cubes` Cubes in his purse there, and the game is saved.
func play_on(k: int, cubes: float) -> void:
	assert_true(Homeward.travel_to_planet(k, null), "the flight to planet %d" % k)
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	save()


func have(id: String) -> float:
	return GameState.get_currency(id).to_float()


func planets() -> Array:
	return CradleMode.worlds().map(func(w: Dictionary) -> int: return Homeward.planet_index(str(w.get("planet", "verdance"))))


## Every world save on the disk -> its checksum.
func world_files() -> Dictionary:
	var out := {}
	for f: String in DirAccess.get_files_at(SaveManager.save_dir()):
		if f.begins_with("slot_"):
			out[f] = FileAccess.get_md5(SaveManager.save_dir().path_join(f))
	return out


## Every file whose name begins with `start` goes, and the dated copies with them.
func lose(start: String) -> void:
	for f: String in DirAccess.get_files_at(SaveManager.save_dir()):
		if f.begins_with(start):
			assert_eq(DirAccess.remove_absolute(SaveManager.save_dir().path_join(f)), OK)
	SaveManager.remove_tree(SaveManager.save_dir().path_join("history"))
