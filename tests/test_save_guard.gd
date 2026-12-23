extends GutTest
## Two copies of the game on one save folder (systems/save_guard.gd), and planet and profile
## switches while an autosave is still being written. The other copy is played by plain
## SaveManager.write_dict calls: like a second process, they are unknown to this one.

const Guard := preload("res://systems/save_guard.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var _state: Dictionary
var _keep: Array
var _toasts: Array[String] = []


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile, CradleMode.persist,
		CradleMode.path_override, Economy.planet["name"], Loader.active, SaveManager.enabled]
	SaveManager.dev_dir = "test_save_guard_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	SaveManager.enabled = true
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Guard.slow_ms = 0
	GameState._income_log = []
	GameState._crew_sales = []
	_toasts = []
	EventBus.toast.connect(_on_toast)
	_open(1)


func after_each() -> void:
	SaveManager.finish_write()
	Guard.slow_ms = 0
	Guard.behind = ""
	if is_instance_valid(SaveManager._other_box):
		SaveManager._other_box.answer(-1)
		SaveManager._other_box = null
	EventBus.toast.disconnect(_on_toast)
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	Economy.planet["name"] = _keep[6]
	Loader.active = _keep[7]
	SaveManager.enabled = _keep[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


## Opens profile n as the title does: its profile, then its save (or a new game).
func _open(n: int) -> void:
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()
	if not SaveManager.load_game():
		GameState.new_game()


func _who(path: String) -> String:
	return str((SaveManager.read_dict(path).get("flags", {}) as Dictionary).get("who", ""))


## What a second copy writes after playing on from the save on disk.
func _other_window_plays(who: String, hours: float = 2.0) -> void:
	var path := SaveManager.slot_path()
	var d := SaveManager.read_dict(path)
	d["flags"]["who"] = who
	d["stats"]["time_played"] = float(d["stats"].get("time_played", 0.0)) + hours * 3600.0
	d["saved_unix"] = float(d["saved_unix"]) + hours * 3600.0
	assert_true(SaveManager.write_dict(path, d))


func _start() -> String:
	GameState.flags["who"] = "both"
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false))
	return SaveManager.slot_path()


# --- Two copies at once ------------------------------------------------------------------------

func test_an_older_window_never_saves_over_the_newer_one() -> void:
	for background: bool in [false, true]:
		_open(1)
		var path := _start()
		assert_true(SaveManager.save_game(false), "one copy alone saves again and again")
		_other_window_plays("newest")
		GameState.flags["who"] = "older window"
		SaveManager.save_game(false, background)
		SaveManager.finish_write()
		SaveManager.save_game(false, background)
		SaveManager.finish_write()
		assert_eq(_who(path), "newest")
		assert_eq(_who(path + ".other"), "older window", "what was played here is kept too")
		assert_eq(Guard.asides(path).size(), 1, "one file, however often this window saves")
		assert_eq(_toasts, [] as Array[String], "no word about a full disk")
		assert_false(SaveManager.write_failed)
		assert_eq(Guard.behind, SaveManager.save_dir())
		SaveManager.delete_save()
		assert_eq(Guard.asides(path).size(), 0, "an erased game takes its copies along")


func test_the_player_is_asked_and_can_keep_this_window() -> void:
	var path := _start()
	_other_window_plays("other")
	var ahead := float(SaveManager.read_dict(path)["saved_unix"])
	GameState.flags["who"] = "mine"
	assert_false(SaveManager.save_game(false))
	SaveManager._process(0.0)
	assert_true(is_instance_valid(SaveManager._other_box), "a question comes up")
	var box: ChoiceBox = SaveManager._other_box
	SaveManager._process(0.0)
	assert_same(SaveManager._other_box, box, "once")
	box.answer(1)
	await wait_process_frames(2)
	assert_eq(_who(path), "mine")
	assert_gt(float(SaveManager.read_dict(path)["saved_unix"]), ahead, "later than the other window's, for Steam Cloud too")
	var kept: Array = Guard.asides(path).map(_who)
	assert_has(kept, "other")
	assert_eq(Guard.behind, "")
	assert_true(SaveManager.save_game(false), "and saving goes on")
	assert_eq(_who(path), "mine")


func test_loading_again_takes_the_newest() -> void:
	var path := _start()
	_other_window_plays("newest")
	GameState.flags["who"] = "older window"
	SaveManager.save_game(false)
	CradleMode.refresh_from_disk()
	assert_true(SaveManager.load_game())
	assert_eq(str(GameState.flags["who"]), "newest")
	assert_eq(Guard.behind, "")
	GameState.flags["who"] = "played on"
	assert_true(SaveManager.save_game(false))
	assert_eq(_who(path), "played on")


## The other window landed on a new planet: only its profile file says so.
func test_an_older_profile_never_replaces_the_newer_one() -> void:
	_start()
	var p := CradleMode.profile_path()
	var d := SaveManager.read_dict(p)
	d["worlds"].append({"index": 1, "slot": 1, "planet": "ochre", "name": "Ochre", "seed": 5})
	d["current"] = 1
	d["saved_unix"] = float(d["saved_unix"]) + 60.0
	assert_true(SaveManager.write_dict(p, d))
	assert_false(CradleMode.save_profile())
	assert_eq((SaveManager.read_dict(p)["worlds"] as Array).size(), 2)
	assert_false(SaveManager.save_game(false), "the world goes with its profile")
	CradleMode.refresh_from_disk()
	assert_eq(CradleMode.worlds().size(), 2, "the title reads it again before Continue")
	assert_true(ProfileSlots.rename(1, "Ana"))
	assert_eq((SaveManager.read_dict(p)["worlds"] as Array).size(), 2)


func test_a_new_game_or_deletion_in_the_other_window_is_not_undone() -> void:
	var path := _start()
	for ext: String in ["", ".bak"]:
		if FileAccess.file_exists(path + ext):
			DirAccess.remove_absolute(path + ext)
	var gone := GameState.saved_unix + 5.0
	assert_true(SaveManager.write_dict(SaveManager.save_dir().path_join(SaveManager.ERASED_FILE),
		{"version": 1, "saved_unix": gone, "erased": {"slot_0.save": gone}}))
	GameState.flags["who"] = "older window"
	assert_false(SaveManager.save_game(false))
	assert_false(FileAccess.file_exists(path), "the erased game does not come back")
	assert_eq(_who(path + ".other"), "older window")


func test_a_lost_or_damaged_file_is_simply_written_again() -> void:
	var path := _start()
	DirAccess.remove_absolute(path)
	assert_true(SaveManager.save_game(false))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("not a save")
	f.close()
	assert_true(SaveManager.save_game(false))
	assert_eq(_who(path), "both")
	assert_eq(Guard.behind, "")


## Everything one copy does by itself: nothing of it may look like a second window.
func test_one_copy_alone_never_meets_the_question() -> void:
	_start()
	assert_true(CradleMode.reset_all("Ana"))
	GameState.new_game()
	assert_true(SaveManager.save_game(false), "after New Game")
	SaveManager.delete_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.save_game(false), "after Delete")
	assert_true(CradleMode.save_profile())
	_open(2)
	assert_true(ProfileSlots.rename(1, "Bo"), "a parked profile")
	assert_true(SaveManager.save_game(false))
	_open(1)
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false))
	assert_eq(Guard.behind, "")


func test_only_the_newest_copies_are_kept() -> void:
	var path := _start()
	for i: int in Guard.KEEP + 3:
		_other_window_plays("other %d" % i)
		GameState.flags["who"] = "mine %d" % i
		SaveManager.save_game(false)
		assert_true(SaveManager.load_game())
	var have: Array = Guard.asides(path).map(_who)
	assert_eq(have.size(), Guard.KEEP)
	assert_eq(have[-1], "mine %d" % (Guard.KEEP + 2))


# --- A switch while an autosave is being written ------------------------------------------------

func _marked(who: String, parts: float) -> void:
	GameState.flags["who"] = who
	GameState.currencies["parts"] = BigNum.from_float(parts)


## Profile 1 with two planets, profile 2 with one.
func _two_profiles() -> void:
	_open(2)
	_marked("p2 verdance", 22.0)
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false))
	_open(1)
	Homeward.make_planet_world(1)
	assert_true(CradleMode.save_profile())
	_marked("p1 verdance", 11.0)
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.switch_world(1))
	_marked("p1 ochre", 12.0)
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.switch_world(0))
	assert_eq(str(GameState.flags["who"]), "p1 verdance")


func _slow_autosave() -> void:
	Guard.slow_ms = 120
	GameState.flags["late"] = true
	assert_true(SaveManager.save_game(false, true))
	assert_true(SaveManager._write_task >= 0, "still being written")


func _check_all(p1_erased: bool = false) -> void:
	SaveManager.finish_write()
	Guard.slow_ms = 0
	var p1 := SaveManager.profile_dir(1)
	var p2 := SaveManager.profile_dir(2)
	if not p1_erased:
		assert_eq(_who(p1.path_join("slot_0.save")), "p1 verdance")
		assert_eq(_who(p1.path_join("slot_1.save")), "p1 ochre")
		assert_true(bool(SaveManager.read_dict(p1.path_join("slot_0.save"))["flags"].get("late", false)), "the autosave landed")
		assert_eq((CradleMode.read_profile_copy(p1.path_join("profile.save"))["worlds"] as Array).size(), 2)
	assert_eq(_who(p2.path_join("slot_0.save")), "p2 verdance")
	assert_eq((CradleMode.read_profile_copy(p2.path_join("profile.save"))["worlds"] as Array).size(), 1)
	assert_eq(CradleMode.CampaignParts.receipt(SaveManager.read_dict(p2.path_join("profile.save"))), {}, "no wallet of the other profile")
	assert_eq(Guard.behind, "")


func test_a_planet_switch_during_an_autosave() -> void:
	_two_profiles()
	_slow_autosave()
	assert_true(CradleMode.switch_world(1))
	assert_eq(str(GameState.flags["who"]), "p1 ochre")
	assert_true(SaveManager.save_game(false))
	_check_all()


func test_a_profile_switch_during_an_autosave() -> void:
	_two_profiles()
	_slow_autosave()
	_open(2)
	assert_eq(str(GameState.flags["who"]), "p2 verdance")
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	_check_all()


func test_the_title_and_continue_during_an_autosave() -> void:
	_two_profiles()
	_slow_autosave()
	SaveManager.enabled = false  # the title
	assert_true(CradleMode.select_world(1))
	SaveManager.enabled = true
	assert_true(SaveManager.load_game())
	assert_eq(str(GameState.flags["who"]), "p1 ochre")
	_check_all()


func test_new_game_and_delete_during_an_autosave() -> void:
	for erase: bool in [false, true]:
		_two_profiles()
		_slow_autosave()
		if erase:
			SaveManager.delete_profile(1)
			CradleMode.reload_for_profile()
		else:
			assert_true(ProfilePicker.start_new_game())
		SaveManager.finish_write()
		assert_false(SaveManager.has_save(0), "the late write does not bring the erased game back")
		assert_false(SaveManager.has_save(1))
		assert_eq(CradleMode.worlds().size(), 1)
		_check_all(true)
		SaveManager.delete_profile(2)
		_open(1)


func test_a_missing_first_world_never_inherits_the_game_in_memory() -> void:
	_two_profiles()
	assert_true(CradleMode.switch_world(1))
	SaveManager.finish_write()
	var v := SaveManager.slot_path(0)
	for ext: String in ["", ".bak"]:
		DirAccess.remove_absolute(v + ext)
	assert_true(CradleMode.select_world(0))
	assert_false(SaveManager.load_game())
	assert_eq(str(GameState.flags.get("who", "")), "", "Ochre's game is not started again as Verdance")
