extends GutTest
## The write side of saving: power cuts just after quick saves, settings and profile choice cut off
## half-way, a disk that refuses only some files, and flags that hold saving for ever.
## The kill sweep over every single file change is tools/save_crash/run.py.

const DIR: String = "write_test"
const CFG: String = "user://test_save_write.cfg"

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override, Settings.settings_path, Settings.master_volume, Settings.fov]
	SaveManager.dev_dir = DIR
	_wipe(SaveManager.root_dir())
	SaveManager._spare_since.clear()
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.write_failed = false
	CradleMode.profile = CradleMode.default_profile()
	Settings.settings_path = CFG


func after_each() -> void:
	_wipe(SaveManager.root_dir())
	SafeCfg.remove(CFG)
	SaveManager._spare_since.clear()
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	Settings.settings_path = _keep[7]
	Settings.master_volume = _keep[8]
	Settings.fov = _keep[9]
	Settings.unsaved = false
	CradleMode.unsaved = false
	SaveManager._choice_unsaved = false
	SaveManager.write_failed = false
	SaveManager._fail_quiet_until = 0
	GameState.from_dict(_before)
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _raw(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _errors_expected() -> void:
	for e: Variant in get_errors():
		e.handled = true


func _save(cubes: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	assert_true(SaveManager.save_game(false))


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _bak_cubes() -> float:
	return BigNum.from_serialized(SaveManager.read_dict(SaveManager.slot_path() + SaveManager.BACKUP_EXT)["currencies"]["cubes"]).to_float()


# --- Power cut -------------------------------------------------------------------------

func test_quick_saves_leave_the_older_backup_for_a_power_cut() -> void:
	for n: float in [1000.0, 2000.0, 3000.0, 4000.0]:
		_save(n)
	assert_eq(_bak_cubes(), 1000.0, "focus loss, pause and quit within seconds do not use up the backup")
	# The power goes: the newest file comes back as zeros.
	var zeros := PackedByteArray()
	zeros.resize(FileAccess.get_file_as_bytes(SaveManager.slot_path()).size())
	_raw(SaveManager.slot_path(), zeros)
	assert_true(SaveManager.load_game())
	assert_eq(_cubes(), 1000.0)
	_errors_expected()


func test_quick_saves_for_a_long_time_do_not_freeze_the_backup() -> void:
	_save(1000.0)
	_save(2000.0)
	_save(3000.0)
	SaveManager._spare_since[SaveManager.slot_path()] = Time.get_ticks_msec() - SaveManager.SPARE_MAX_MS - 1
	_save(4000.0)
	assert_eq(_bak_cubes(), 3000.0)


func test_a_damaged_backup_is_never_the_one_that_stays() -> void:
	_save(1000.0)
	_save(2000.0)
	_raw(SaveManager.slot_path() + SaveManager.BACKUP_EXT, PackedByteArray())
	_save(3000.0)
	assert_eq(_bak_cubes(), 2000.0)


# --- Settings and the profile choice ---------------------------------------------------

func test_a_cut_settings_file_keeps_the_players_settings() -> void:
	Settings.master_volume = 0.3
	Settings.fov = 81.0
	Settings.save_settings()
	Settings.master_volume = 0.4
	Settings.save_settings()
	assert_false(FileAccess.file_exists(CFG + SafeCfg.TMP))
	var whole := FileAccess.get_file_as_bytes(CFG)
	var zeros := PackedByteArray()
	zeros.resize(whole.size())
	for cut: PackedByteArray in [PackedByteArray(), zeros, whole.slice(0, whole.size() >> 1), whole.slice(0, 40)]:
		_raw(CFG, cut)
		Settings.fov = 60.0
		Settings.master_volume = 0.9
		Settings.load_settings()
		assert_eq(Settings.fov, 81.0, "%d bytes left" % cut.size())
		assert_almost_eq(Settings.master_volume, 0.3, 0.001)
	_errors_expected()


func test_a_refused_settings_write_keeps_the_file_and_is_made_up_for() -> void:
	Settings.fov = 81.0
	Settings.save_settings()
	DirAccess.make_dir_absolute(CFG + SafeCfg.TMP)  # nothing can be written there
	Settings.fov = 70.0
	Settings.save_settings()
	_errors_expected()
	assert_true(Settings.unsaved)
	DirAccess.remove_absolute(CFG + SafeCfg.TMP)
	_save(1.0)
	assert_false(Settings.unsaved, "the next good save writes them too")
	Settings.fov = 60.0
	Settings.load_settings()
	assert_eq(Settings.fov, 70.0)


func test_a_short_or_hand_made_settings_file_still_counts() -> void:
	for i: int in 2:
		Settings.save_settings()  # a .bak is there
	for text: String in ["[camera]\n\nfov=77.0\n", "[camera]\nfov=78.0"]:
		_raw(CFG, text.to_utf8_buffer())
		if not text.ends_with("\n"):
			DirAccess.remove_absolute(CFG + SaveManager.BACKUP_EXT)
		Settings.load_settings()
		assert_eq(Settings.fov, 78.0 if not text.ends_with("\n") else 77.0)


func test_a_lost_profile_choice_opens_the_profile_that_was_played() -> void:
	SaveManager.set_profile(2)
	CradleMode.profile = CradleMode.default_profile()
	_save(500.0)
	var path := SaveManager.root_dir().path_join(SaveManager.PROFILES_CFG)
	for cut: String in ["", "[profi"]:
		_raw(path, cut.to_utf8_buffer())
		assert_eq(SaveManager.read_profile_choice(), 2)
	SafeCfg.remove(path)
	assert_eq(SaveManager.read_profile_choice(), 2, "also when it could never be written")
	_errors_expected()


func test_a_refused_profile_choice_is_made_up_for() -> void:
	var tmp := SaveManager.root_dir().path_join(SaveManager.PROFILES_CFG) + SafeCfg.TMP
	DirAccess.make_dir_absolute(tmp)
	SaveManager.set_profile(3)
	_errors_expected()
	assert_eq(SaveManager.read_profile_choice(), 1, "the old choice is whole")
	DirAccess.remove_absolute(tmp)
	_save(5.0)
	assert_eq(SaveManager.read_profile_choice(), 3)


# --- A disk that refuses ---------------------------------------------------------------

func test_a_refused_profile_write_tells_and_recovers() -> void:
	_save(1.0)
	var block := CradleMode.profile_path() + ".tmp"
	DirAccess.make_dir_absolute(block)
	watch_signals(EventBus)
	CradleMode.profile["name"] = "Sol"
	assert_false(CradleMode.save_profile())
	_save(2.0)
	_errors_expected()
	assert_true(SaveManager.write_failed, "quitting now asks first")
	assert_signal_emit_count(EventBus, "toast", 1)
	DirAccess.remove_absolute(block)
	_save(3.0)
	assert_false(SaveManager.write_failed)
	assert_eq(CradleMode.read_profile_copy(CradleMode.profile_path()).get("name"), "Sol", "nobody had to ask for it again")


func test_a_refused_new_game_leaves_the_title_on_the_old_game() -> void:
	_save(700.0)
	CradleMode.save_profile()
	var block := SaveManager.profile_dir(2)  # a file where the profile's folder should be
	FileAccess.open(block, FileAccess.WRITE).store_string("x")
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	picker.open_picker()
	picker._new(2, true)
	var entry := picker._dialog.find_child("PilotName", true, false) as LineEdit
	entry.text_submitted.emit("Sol")
	_errors_expected()
	assert_eq(SaveManager.profile_slot, 1)
	assert_eq(SaveManager.read_profile_choice(), 1)
	DirAccess.remove_absolute(block)
	entry.text_submitted.emit("Sol")
	assert_eq(SaveManager.profile_slot, 2, "and it works once the disk has room")


func test_a_demo_import_cut_half_way_is_done_again() -> void:
	var demo := SaveManager.root_dir().path_join("demo")
	var full := SaveManager.root_dir().path_join("full")
	DirAccess.make_dir_recursive_absolute(demo.path_join("p1"))
	SaveManager.write_dict(demo.path_join("p1/profile.save"), {"name": "Sol"})
	SaveManager.write_dict(demo.path_join("p1/slot_0.save"), {"flags": {"m": 1.0}})
	var block := full.path_join("p1/slot_0.save.importing")
	DirAccess.make_dir_recursive_absolute(block)
	SaveManager.import_demo_tree(demo, full)
	_errors_expected()
	assert_false(FileAccess.file_exists(full.path_join("p1/profile.save")), "no profile without its world")
	DirAccess.remove_absolute(block)
	SaveManager.import_demo_tree(demo, full)
	assert_eq(SaveManager.read_dict(full.path_join("p1/slot_0.save"))["flags"]["m"], 1.0)
	assert_eq(SaveManager.read_dict(full.path_join("p1/profile.save"))["name"], "Sol")


# --- Saving held for ever --------------------------------------------------------------

func _hop() -> HubHop:
	var hop := HubHop.new()
	add_child_autofree(hop)
	hop.flying = true
	return hop


func test_a_flight_that_never_ends_is_told() -> void:
	var hop := _hop()
	var watch := SaveWatch.new()
	watch_signals(EventBus)
	for i: int in 170:
		watch.tick(1.0)
	assert_signal_not_emitted(EventBus, "toast", "a long flight is no reason")
	for i: int in 20:
		watch.tick(1.0)
	_errors_expected()
	assert_signal_emit_count(EventBus, "toast", 1)
	assert_true(hop.flying, "Lumi is not on foot: the state in the air is not written")
	for i: int in 310:
		watch.tick(1.0)
	_errors_expected()
	assert_signal_emit_count(EventBus, "toast", 2, "again every few minutes")
	hop.flying = false
	watch.tick(1.0)
	assert_eq(watch.held_s, 0.0)


class Hands extends Node:
	var enabled := true


class Walker extends Node3D:
	var input := Hands.new()
	func _exit_tree() -> void:
		input.free()


class Yard extends Node3D:
	var launching := true
	var patch := Walker.new()
	func _init() -> void:
		add_child(patch)


func test_a_flag_left_over_after_the_flight_lets_go_and_saves() -> void:
	_save(100.0)
	var hop := _hop()
	var yard := Yard.new()
	var scene := get_tree().current_scene
	get_tree().root.add_child(yard)
	get_tree().current_scene = yard
	GameState.currencies["cubes"] = BigNum.from_float(900.0)
	assert_false(SaveManager.save_game())
	var watch := SaveWatch.new()
	for i: int in 190:
		watch.tick(1.0)
	SaveManager.finish_write()
	_errors_expected()
	assert_false(yard.launching)
	assert_false(hop.flying)
	get_tree().current_scene = scene
	yard.free()
	assert_true(SaveManager.load_game())
	assert_eq(_cubes(), 900.0)


func test_a_first_landing_blanked_by_a_power_cut_can_be_flown_again() -> void:
	_save(100.0)
	Homeward.make_planet_world(1)
	var i := CradleMode.worlds().size() - 1
	var slot := int(CradleMode.worlds()[i]["slot"])
	CradleMode.profile[CradleMode.CampaignParts.KEY] = {"rev": 3, "amount": [4.0, 2], "carry": 0.0, "slots": [0, slot]}
	_raw(SaveManager.slot_path(slot), PackedByteArray())
	assert_true(CradleMode.set_aside_cut_landing(i), "it held nothing, and the planet would stay shut for good")
	assert_false(SaveManager.has_save(slot))
	_raw(SaveManager.slot_path(slot), PackedByteArray())
	CradleMode.worlds()[i]["last_unix"] = 5.0
	assert_false(CradleMode.set_aside_cut_landing(i), "a planet that was lived on is never started over")
