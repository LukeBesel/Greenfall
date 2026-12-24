extends GutTest
## The same save open in two games (the player started the game twice, or a sync tool put another
## computer's save in place while playing): no game may write over progress it has never seen. It
## keeps its own progress in a copy next to the save and asks which one goes on. Also a save whose
## backup is the only file left: it must not look like an empty slot.

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override, get_tree().auto_accept_quit]
	SaveManager.dev_dir = "two_games_test"
	_wipe(SaveManager.root_dir())
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)  # nothing left of an earlier test's focus loss
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.enabled = true
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.apply_current()
	ProfileSlots.dev_summaries = {}
	_play(100.0)
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false))
	CradleMode.reload_for_profile()
	assert_true(SaveManager.load_game(), "both games start from the same save")


func after_each() -> void:
	for b: Node in _boxes():
		b.free()
	SaveManager.finish_write()
	if SaveManager.has_method("rejoin"):
		SaveManager.call("rejoin")
	SaveManager.write_failed = false
	SaveManager.damage_notice = ""
	SaveManager._from_backup = PackedStringArray()
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	get_tree().auto_accept_quit = _keep[7]
	get_tree().paused = false
	GameState.from_dict(_before)


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _play(cubes: float) -> void:
	GameState.new_game()
	GameState.currencies["cubes"] = BigNum.from_float(cubes)


func _cubes(d: Dictionary) -> float:
	var cur: Dictionary = d.get("currencies", {})
	return BigNum.from_serialized(cur["cubes"]).to_float() if cur.has("cubes") else -1.0


func _on_disk(ext: String = "") -> float:
	return _cubes(SaveManager.read_dict(SaveManager.slot_path() + ext))


## A file as another process writes it: this game hears nothing of it.
func _outside(path: String, d: Dictionary) -> void:
	var f := FileAccess.open_compressed(path + ".elsewhere", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.remove_absolute(path + ".bak")
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	assert_eq(DirAccess.rename_absolute(path + ".elsewhere", path), OK)


## The other window plays on from the shared save to `cubes` and saves.
func _other_window(cubes: float) -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.read_dict(SaveManager.slot_path())))
	d["currencies"]["cubes"] = BigNum.from_float(cubes).serialize()
	d["saved_unix"] = float(d["saved_unix"]) + 30.0
	_outside(SaveManager.slot_path(), d)


## The other window saves its profile under another name.
func _other_profile() -> void:
	var d: Dictionary = SaveManager.read_dict(CradleMode.profile_path())
	d["name"] = "Other"
	_outside(CradleMode.profile_path(), d)


func _name_on_disk() -> String:
	return str(SaveManager.read_dict(CradleMode.profile_path()).get("name", ""))


## The side copy of `path` cannot be written (a full disk). Returns the folder in its way.
func _block_side(path: String) -> String:
	var sides: Dictionary = SaveManager.get("_sides")
	sides[path] = path + ".other-blocked"
	var dir := str(sides[path]) + ".tmp"
	assert_eq(DirAccess.make_dir_recursive_absolute(dir), OK)
	return dir


func _errors_expected() -> void:
	for e: Variant in get_errors():
		e.handled = true


func _frames(n: int = 3) -> void:
	for i: int in n:
		await get_tree().process_frame


func _boxes() -> Array:
	return get_tree().root.get_children().filter(func(n: Node) -> bool: return n is ChoiceBox and not n.is_queued_for_deletion())


## Cubes in every copy next to the slot, whatever it is called.
func _all_copies() -> Array:
	var out: Array = []
	for nm: String in DirAccess.get_files_at(SaveManager.save_dir()):
		if nm.begins_with("slot_0.save"):
			out.append(_cubes(SaveManager.read_dict(SaveManager.save_dir().path_join(nm))))
	return out


func test_an_older_game_never_writes_over_the_other_windows_save() -> void:
	for how: String in ["focus loss", "autosave", "close"]:
		_other_window(900.0)
		GameState.currencies["cubes"] = BigNum.from_float(150.0)
		for i: int in 3:  # the second save used to rotate the last copy out of the backup too
			match how:
				"focus loss":
					SaveManager._gathered_path = ""  # as if ten seconds had gone by
					SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
					SaveManager.finish_write()
				"autosave":
					SaveManager.save_game(true, true)
					SaveManager.finish_write()
				"close":
					SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		assert_almost_eq(_on_disk(), 900.0, 0.01, "%s: the other window's save is still the save" % how)
		assert_has(_all_copies(), 150.0, "%s: this game's progress is on disk too" % how)


func test_playing_alone_is_as_before() -> void:
	for i: int in 3:
		GameState.currencies["cubes"] = BigNum.from_float(200.0 + i)
		assert_true(SaveManager.save_game(false))
		assert_true(SaveManager.save_game(false, true))
		SaveManager.finish_write()
	assert_almost_eq(_on_disk(), 202.0, 0.01)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_boxes().size(), 0)
	assert_eq(_all_copies().size(), 2, "the save and its backup")


func test_keep_this_game() -> void:
	_other_window(900.0)
	GameState.currencies["cubes"] = BigNum.from_float(150.0)
	assert_false(SaveManager.save_game(false), "not in the save itself, so nothing may count on it")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_boxes().size(), 1, "the player is asked, once")
	if _boxes().is_empty():
		return
	GameState.currencies["cubes"] = BigNum.from_float(160.0)
	(_boxes()[0] as ChoiceBox).answer(0)
	assert_almost_eq(_on_disk(), 160.0, 0.01, "this game is the save again")
	assert_has(_all_copies(), 900.0, "the other window's progress is kept")
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	assert_has(_all_copies(), 900.0, "and later saves leave it alone")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_boxes().size(), 0, "not asked again")


func test_open_the_other_game() -> void:
	_other_window(900.0)
	GameState.currencies["cubes"] = BigNum.from_float(150.0)
	SaveManager.save_game(false)
	assert_true(SaveManager.has_method("use_other_game"))
	if not SaveManager.has_method("use_other_game"):
		return
	SaveManager.call("use_other_game")
	assert_almost_eq(_on_disk(), 900.0, 0.01)
	assert_has(_all_copies(), 150.0)
	SaveManager.enabled = true
	assert_true(SaveManager.load_game())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 900.0, 0.01)
	assert_true(SaveManager.save_game(false), "and it plays on as the save")


func test_the_window_stays_once_to_ask() -> void:
	_other_window(900.0)
	SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_false(get_tree().auto_accept_quit, "asked before the window goes")
	assert_eq(_boxes().size(), 1)
	SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(get_tree().auto_accept_quit, "asked again, it leaves")


func test_the_other_windows_profile_is_kept_as_well() -> void:
	var d: Dictionary = SaveManager.read_dict(CradleMode.profile_path())
	d["name"] = "Other"
	_outside(CradleMode.profile_path(), d)
	CradleMode.profile["name"] = "Mine"
	assert_false(CradleMode.save_profile())
	assert_eq(str(SaveManager.read_dict(CradleMode.profile_path()).get("name")), "Other")
	GameState.currencies["cubes"] = BigNum.from_float(150.0)
	assert_false(SaveManager.save_game(false), "a world and its profile stay together")
	assert_almost_eq(_on_disk(), 100.0, 0.01)
	if SaveManager.has_method("keep_this_game"):
		assert_true(SaveManager.call("keep_this_game"))
	assert_eq(str(SaveManager.read_dict(CradleMode.profile_path()).get("name")), "Mine")
	assert_almost_eq(_on_disk(), 150.0, 0.01)
	var names: Array = []
	for nm: String in DirAccess.get_files_at(SaveManager.save_dir()):
		if nm.begins_with("profile.save"):
			names.append(str(SaveManager.read_dict(SaveManager.save_dir().path_join(nm)).get("name", "")))
	assert_has(names, "Other")


func test_a_save_that_appears_during_a_new_game_is_not_written_over() -> void:
	assert_true(CradleMode.reset_all())
	var d: Dictionary = GameState.to_dict()
	d["currencies"]["cubes"] = BigNum.from_float(700.0).serialize()
	_outside(SaveManager.slot_path(), d)
	_play(5.0)
	assert_false(SaveManager.save_game(false))
	assert_almost_eq(_on_disk(), 700.0, 0.01)
	assert_has(_all_copies(), 5.0)


func test_starting_over_on_purpose_erases_and_plays_on() -> void:
	_other_window(900.0)
	SaveManager.save_game(false)
	if SaveManager.has_method("rejoin"):
		SaveManager.call("rejoin")  # what the title does
	assert_true(CradleMode.reset_all())
	assert_eq(_all_copies(), [], "every copy goes")
	_play(1.0)
	assert_true(SaveManager.save_game(false))
	assert_almost_eq(_on_disk(), 1.0, 0.01)


## Nothing is locked: what a killed game leaves behind never stops the next one.
func test_leftovers_of_a_killed_game_stop_nobody() -> void:
	_other_window(900.0)
	GameState.currencies["cubes"] = BigNum.from_float(150.0)
	SaveManager.save_game(false)
	if SaveManager.has_method("rejoin"):
		SaveManager.call("rejoin")
	assert_true(SaveManager.load_game())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 900.0, 0.01)
	assert_true(SaveManager.save_game(false))
	_other_window(1000.0)
	GameState.currencies["cubes"] = BigNum.from_float(950.0)
	SaveManager.save_game(false)
	for cubes: float in [150.0, 950.0, 1000.0]:
		assert_has(_all_copies(), cubes, "a second time never writes over the first copy")


func test_a_file_damaged_while_playing_is_no_other_game() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(110.0)
	assert_true(SaveManager.save_game(false))
	var f := FileAccess.open(SaveManager.slot_path(), FileAccess.WRITE)
	f.store_string("damaged")
	f.close()
	GameState.currencies["cubes"] = BigNum.from_float(150.0)
	assert_true(SaveManager.save_game(false))
	assert_almost_eq(_on_disk(), 150.0, 0.01)
	assert_almost_eq(_on_disk(".bak"), 100.0, 0.01, "the good backup is not swapped for the damaged file")


# --- Only the backup is left ----------------------------------------------------------------------

func _start_again() -> void:
	SaveManager._from_backup = SaveManager.restore_missing(SaveManager.save_dir())


func test_a_lone_backup_is_the_players_save() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(200.0)
	assert_true(SaveManager.save_game(false))
	DirAccess.remove_absolute(SaveManager.slot_path())
	_start_again()
	assert_true(SaveManager.has_save())
	assert_true(ProfileSlots.played(1), "PLAY must not start a new game over it")
	assert_true(SaveManager.load_game())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 100.0, 0.01)


func test_an_erased_games_leftover_backup_stays_erased() -> void:
	assert_true(SaveManager.save_game(false))
	var bak := FileAccess.get_file_as_bytes(SaveManager.slot_path() + ".bak")
	SaveManager.delete_save()
	var f := FileAccess.open(SaveManager.slot_path() + ".bak", FileAccess.WRITE)  # a delete the system refused
	f.store_buffer(bak)
	f.close()
	_start_again()
	assert_false(SaveManager.has_save())
	assert_false(ProfileSlots.played(1))


## The other window's last rename was refused (a virus scanner held the file): its newest save lies
## under the temp name, which is also this game's next temp file.
func test_the_other_windows_refused_rename_is_not_written_over() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.read_dict(SaveManager.slot_path())))
	d["currencies"]["cubes"] = BigNum.from_float(900.0).serialize()
	d["saved_unix"] = float(d["saved_unix"]) + 30.0
	_outside(SaveManager.slot_path() + ".tmp", d)
	GameState.currencies["cubes"] = BigNum.from_float(150.0)
	SaveManager.save_game(false)
	SaveManager.save_game(false)
	assert_has(_all_copies(), 900.0)
	assert_has(_all_copies(), 150.0)
	if SaveManager.has_method("keep_this_game"):
		assert_true(SaveManager.call("keep_this_game"))
	assert_almost_eq(_on_disk(), 150.0, 0.01)
	assert_has(_all_copies(), 900.0)


## The game writes its own profile at any moment, also while an autosave is on its thread.
func test_own_profile_writes_during_an_autosave_are_no_other_game() -> void:
	for i: int in 20:
		assert_true(SaveManager.save_game(false, true))
		assert_true(CradleMode.save_profile())
		assert_true(CradleMode.save_profile())
		SaveManager.finish_write()
	assert_true(SaveManager.save_game(false), "still the save")
	assert_eq(_all_copies().size(), 2)


# --- What a review of the two answers found -------------------------------------------------------

func test_no_answer_moves_a_save_without_this_games_copy() -> void:
	for blocked: String in ["world", "profile"]:
		_other_window(900.0)
		_other_profile()
		GameState.currencies["cubes"] = BigNum.from_float(150.0)
		var wall := _block_side(SaveManager.slot_path() if blocked == "world" else CradleMode.profile_path())
		SaveManager.save_game(false)
		SaveManager.call("keep_this_game")
		assert_almost_eq(_on_disk(), 900.0, 0.01, "%s: the only good save stays where it is" % blocked)
		assert_eq(_name_on_disk(), "Other", "%s: and its profile" % blocked)
		assert_ne(SaveManager.call("use_other_game"), true, "%s: no copy, so this game is not left either" % blocked)
		assert_true(SaveManager.get("apart"), "%s: still to be answered" % blocked)
		_errors_expected()
		DirAccess.remove_absolute(wall)
		SaveManager.enabled = true
		SaveManager.save_game(false)
		assert_eq(SaveManager.call("keep_this_game"), true, "%s: with room on the disk it works" % blocked)
		assert_almost_eq(_on_disk(), 150.0, 0.01)
		assert_has(_all_copies(), 900.0)
		_errors_expected()


class Flight extends Node:
	var flying: bool = true


func test_nothing_is_asked_or_moved_in_flight() -> void:
	var hop := Flight.new()
	hop.add_to_group(&"hub_hop")
	add_child_autofree(hop)
	_other_window(900.0)
	_other_profile()
	GameState.currencies["cubes"] = BigNum.from_float(150.0)
	assert_false(CradleMode.save_profile(), "the profile is saved in flight as well")
	await _frames()
	assert_eq(_boxes().size(), 0, "not asked in the air")
	assert_eq(SaveManager.call("ask_before_leaving"), false, "Quit leaves as it always did")
	SaveManager.call("keep_this_game")
	assert_almost_eq(_on_disk(), 900.0, 0.01, "no world of this game to put there yet")
	hop.flying = false
	SaveManager.save_game(false)
	await _frames()
	assert_eq(_boxes().size(), 1, "asked after the landing")
	if _boxes().size() == 1:
		(_boxes()[0] as ChoiceBox).answer(0)
	assert_almost_eq(_on_disk(), 150.0, 0.01)
	assert_has(_all_copies(), 900.0)


## One window alone: what its own refused rename left behind is no other game.
func test_an_own_temp_profile_from_last_time_is_no_other_game() -> void:
	var d: Dictionary = SaveManager.read_dict(CradleMode.profile_path())
	d["name"] = "Newest"
	d["saved_unix"] = float(d["saved_unix"]) + 30.0
	_outside(CradleMode.profile_path() + ".tmp", d)
	CradleMode.reload_for_profile()  # the next start
	assert_eq(str(CradleMode.profile.get("name")), "Newest")
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false))
	assert_false(SaveManager.get("apart"))
	assert_eq(_name_on_disk(), "Newest")


func test_a_new_game_begins_with_nothing_to_choose() -> void:
	_other_window(900.0)
	SaveManager.save_game(false)
	assert_true(SaveManager.get("apart"))
	assert_true(CradleMode.reset_all())
	assert_false(SaveManager.get("apart"))
	_play(1.0)
	assert_true(SaveManager.save_game(false))
	assert_almost_eq(_on_disk(), 1.0, 0.01)


## A write of the title (a new name) that went to a side copy: what is opened next has nothing to do with it.
func test_a_profile_opened_from_the_title_is_not_asked_about() -> void:
	SaveManager.enabled = false
	_other_profile()
	CradleMode.profile["name"] = "Mine"
	assert_false(CradleMode.save_profile())
	assert_true(CradleMode.refresh_profile(), "Continue reads what the other window saved")
	assert_eq(str(CradleMode.profile.get("name")), "Other")
	SaveManager.enabled = true
	assert_true(SaveManager.load_game())
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false), "and it is simply the save")
	assert_false(SaveManager.get("apart"))
	_other_profile()
	assert_false(CradleMode.save_profile())
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	assert_true(CradleMode.save_profile(), "another profile has its own file")


func test_the_demo_end_screen_goes_with_the_game() -> void:
	assert_true("_to_title" in SaveManager)
	if not "_to_title" in SaveManager:
		return
	var went: Array = []
	var before: Callable = SaveManager.get("_to_title")
	SaveManager.set("_to_title", func() -> void: went.append(1))
	var layer := CanvasLayer.new()  # as Demo.show_end_screen builds it with a window
	layer.name = "DemoEndScreen"
	layer.add_child(load("res://steam/demo_end_screen.gd").new())
	get_tree().root.add_child(layer)
	_other_window(900.0)
	SaveManager.save_game(false)
	assert_eq(SaveManager.call("ask_before_leaving"), true)
	assert_eq(_boxes().size(), 1)
	if _boxes().size() == 1:
		(_boxes()[0] as ChoiceBox).answer(1)
	assert_eq(went, [1], "to the title")
	assert_true(layer.is_queued_for_deletion(), "with nothing over it")
	assert_false(get_tree().paused)
	SaveManager.set("_to_title", before)
	await _frames()


func test_not_asked_over_the_credits() -> void:
	CreditsRoll.playing += 1
	_other_window(900.0)
	SaveManager.save_game(false)
	await _frames()
	assert_eq(_boxes().size(), 0)
	CreditsRoll.playing -= 1
	await _frames()
	assert_eq(_boxes().size(), 1, "but after them")


## Windows only: elsewhere an open file can be renamed.
func test_a_file_held_open_leaves_both_saves_as_they_were() -> void:
	if OS.get_name() != "Windows":
		pass_test("an open file is no obstacle here")
		return
	for held: String in [CradleMode.profile_path(), SaveManager.slot_path()]:
		_other_window(900.0)
		_other_profile()
		GameState.currencies["cubes"] = BigNum.from_float(150.0)
		CradleMode.profile["name"] = "Mine"
		SaveManager.save_game(false)
		var said: Array = []
		var hear := func(text: String, _kind: String) -> void: said.append(text)
		EventBus.toast.connect(hear)
		var hold := FileAccess.open(held, FileAccess.READ)
		assert_eq(SaveManager.call("ask_before_leaving"), true)
		if _boxes().size() == 1:
			(_boxes()[0] as ChoiceBox).answer(0)
		EventBus.toast.disconnect(hear)
		assert_almost_eq(_on_disk(), 900.0, 0.01, "%s held: the world is still the other game's" % held.get_file())
		assert_eq(_name_on_disk(), "Other", "%s held: and so is the profile" % held.get_file())
		assert_eq(said.filter(func(s: String) -> bool: return "Another program" in s).size(), 1, "the real reason")
		await _frames(5)
		assert_eq(_boxes().size(), 0, "not asked again at once")
		hold = null
		_errors_expected()
		assert_eq(SaveManager.call("keep_this_game"), true)
		assert_almost_eq(_on_disk(), 150.0, 0.01)
		assert_eq(_name_on_disk(), "Mine")
		_errors_expected()


## The other window saves while this one is between its look at the save and the renames.
func test_a_save_that_lands_while_this_one_is_written_is_kept() -> void:
	var path := SaveManager.slot_path()
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.read_dict(path)))
	d["currencies"]["cubes"] = BigNum.from_float(900.0).serialize()
	d["saved_unix"] = float(d["saved_unix"]) + 30.0
	_outside(path + ".waits", d)
	GameState.currencies["cubes"] = BigNum.from_float(150.0)
	GameState.flags["filler"] = Crypto.new().generate_random_bytes(6 << 20).hex_encode()  # a slow write
	var other := Thread.new()
	other.start(func() -> bool:
		var end := Time.get_ticks_msec() + 20000
		while not FileAccess.file_exists(path + ".tmp"):
			if Time.get_ticks_msec() > end:
				return false
			OS.delay_usec(200)
		DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
		return DirAccess.rename_absolute(path + ".waits", path) == OK)
	SaveManager.save_game(false)
	assert_true(other.wait_to_finish(), "the other window saved meanwhile")
	GameState.flags.erase("filler")
	assert_almost_eq(_on_disk(), 900.0, 0.01, "its save is still the save")
	SaveManager.save_game(false)
	SaveManager.save_game(false)
	assert_has(_all_copies(), 900.0)
	assert_has(_all_copies(), 150.0)


func test_every_window_has_its_own_name_for_its_copy() -> void:
	_other_window(900.0)
	SaveManager.save_game(false)
	var sides := Array(DirAccess.get_files_at(SaveManager.save_dir())).filter(func(n: String) -> bool: return ".other" in n)
	assert_eq(sides.size(), 2, "the world and its profile")
	for nm: String in sides:
		assert_string_contains(nm, "-%d" % OS.get_process_id())


## A game cut off between the renames of "Keep this game" leaves the slot empty for a moment.
func test_a_world_left_only_as_a_side_copy_comes_back() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.read_dict(SaveManager.slot_path())))
	d["currencies"]["cubes"] = BigNum.from_float(300.0).serialize()
	d["saved_unix"] = float(d["saved_unix"]) + 30.0
	_outside(SaveManager.slot_path() + ".other-20260101-000000-1", d)
	DirAccess.rename_absolute(SaveManager.slot_path(), SaveManager.slot_path() + ".bak")
	_start_again()
	assert_true(SaveManager.has_save())
	assert_almost_eq(_on_disk(), 300.0, 0.01, "the newest copy")
