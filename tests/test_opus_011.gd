extends GutTest
## O011 (docs/opus/O011.md): a planet trip cut off while its first arrival
## checkpoint is being written. The profile already points at the new planet,
## the slot holds only a cut-off .tmp. Continue falls back to the departure
## world; the next flight to that planet must still be possible.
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


func _first_flight_cut_at_arrival(tmp_bytes: PackedByteArray) -> void:
	GameState.add_currency("cubes", BigNum.from_float(1234.0))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	assert_true(SaveManager.save_game(false), "pad checkpoint")
	assert_true(Homeward.travel_to_planet(1, null))
	assert_eq(SaveManager.slot, 1)
	# The arrival's first write of slot_1 stops before its rename.
	var f := FileAccess.open(SaveManager.slot_path(1) + ".tmp", FileAccess.WRITE)
	f.store_buffer(tmp_bytes)
	f = null
	_relaunch()


func _cut_cases() -> Array:
	return [PackedByteArray(), "not a save".to_utf8_buffer()]


func test_continue_after_a_cut_arrival_checkpoint_returns_to_the_pad_save(cut: Variant = use_parameters(_cut_cases())) -> void:
	_first_flight_cut_at_arrival(cut)
	assert_false(CradleMode.read_continue_save().is_empty(), "Continue is offered")
	assert_eq(SaveManager.slot, 0)
	assert_true(SaveManager.load_game())
	assert_eq(Homeward.current_planet(), 0)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 1234.0, 0.00001)
	assert_almost_eq(_parts(), 37.0, 0.00001)


func test_the_planet_of_a_cut_arrival_checkpoint_can_be_reached_again(cut: Variant = use_parameters(_cut_cases())) -> void:
	_first_flight_cut_at_arrival(cut)
	CradleMode.read_continue_save()
	assert_true(SaveManager.load_game())
	assert_true(SaveManager.save_game(false), "pad checkpoint before the retry")
	var kit := float(Homeward.arrival_kit(1)["parts"])
	var landed := Homeward.travel_to_planet(1, null)
	assert_true(landed, "the rocket can fly to Ochre again")
	assert_eq(Homeward.current_planet(), 1 if landed else 0)
	if landed:
		assert_almost_eq(_parts(), 37.0 + kit, 0.00001, "one arrival kit")
		assert_true(SaveManager.save_game(false))
		_relaunch()
		assert_false(CradleMode.read_continue_save().is_empty())
		assert_true(SaveManager.load_game())
		assert_eq(Homeward.current_planet(), 1)
		assert_almost_eq(_parts(), 37.0 + kit, 0.00001, "still one kit after Continue")


func test_the_title_world_list_can_open_the_planet_of_a_cut_arrival_checkpoint(cut: Variant = use_parameters(_cut_cases())) -> void:
	_first_flight_cut_at_arrival(cut)
	CradleMode.read_continue_save()
	assert_true(SaveManager.load_game())
	var kit := float(Homeward.arrival_kit(1)["parts"])
	assert_true(CradleMode.select_world(1), "the world list can pick Ochre")
	assert_eq(Homeward.current_planet(), 1)
	assert_almost_eq(_parts(), 37.0 + kit, 0.00001, "one arrival kit")


func test_a_planet_already_left_keeps_refusing_a_lone_unreadable_checkpoint() -> void:
	# Only a first landing that never finished a checkpoint starts again. A
	# world Lumi has already left could hold progress: it stays refused.
	_first_flight_cut_at_arrival(PackedByteArray())
	CradleMode.worlds()[1]["last_unix"] = 1.0
	CradleMode.read_continue_save()
	assert_true(SaveManager.load_game())
	assert_false(Homeward.travel_to_planet(1, null))
	assert_eq(Homeward.current_planet(), 0)
	assert_false(CradleMode.select_world(1))
