extends GutTest
## C308 (Claude 2): denied rename during saves and profile switching.
## SaveManager.write_dict writes <save>.tmp, verifies it, rotates <save> to .bak and renames the
## .tmp over <save>. On Windows a file held open without FILE_SHARE_DELETE (antivirus, backup or
## cloud-sync scanner) denies both the rename and the delete of <save>. Here the same denial is
## made natively with the Linux immutable attribute (chattr +i, the container runs as root on
## ext4): rename from, rename onto and delete of that file all fail with EPERM. This stands in
## for the Windows lock; it is not a Windows run.

const Kit := preload("res://systems/claude2/c306/port_kit.gd")
const DEV: String = "c308_rename"

var _keep: Array
var _locked: Array = []


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile.duplicate(true), CradleMode.persist,
		CradleMode.path_override, GameState.to_dict()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.dev_dir = DEV
	Kit.wipe(SaveManager.root_dir())


func after_each() -> void:
	SaveManager.finish_write()
	for p: String in _locked:
		_chattr("-i", p)
	_locked.clear()
	Kit.wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	GameState.from_dict(_keep[6])
	SteamService.detach()


func _chattr(flag: String, path: String) -> int:
	return OS.execute("chattr", [flag, ProjectSettings.globalize_path(path)])


func _lock(path: String) -> bool:
	if _chattr("+i", path) != 0:
		return false
	_locked.append(path)
	return true


func _unlock(path: String) -> void:
	_chattr("-i", path)
	_locked.erase(path)


func _play(n: int, cubes: float) -> void:
	SaveManager.set_profile(n)
	SaveManager.slot = 0
	GameState.from_dict({})
	GameState.currencies["cubes"] = BigNum.new(cubes, 0)
	GameState.flags["c308_mark"] = cubes


func _cubes_after_load() -> int:
	GameState.from_dict({})
	if not SaveManager.load_game():
		return -1
	return int(GameState.flags.get("c308_mark", -1))


# --- Native denial: the save file itself is locked -------------------------------------------

func test_locked_save_foreground_save_fails_and_newer_tmp_is_passed_over() -> void:
	_play(1, 100.0)
	assert_true(SaveManager.save_game(false), "v100 saved")
	var path: String = SaveManager.slot_path()
	if not _lock(path):
		pending("chattr +i not available here")
		return
	GameState.flags["c308_mark"] = 200.0
	GameState.currencies["cubes"] = BigNum.new(200.0, 0)
	var ok: bool = SaveManager.save_game(false)
	gut.p("[c308] save onto locked file returned %s; files: %s" % [ok, str(DirAccess.get_files_at(SaveManager.save_dir()))])
	assert_false(ok, "the save reports failure")
	assert_true(FileAccess.file_exists(path + ".tmp"), "the newer save sits complete in .tmp")
	assert_eq(int(SaveManager.read_dict(path + ".tmp")["flags"]["c308_mark"]), 200)
	# Same session, lock still held: what a load (Continue, a profile switch back) gives.
	var got: int = _cubes_after_load()
	gut.p("[c308] load while locked gives mark %d (newest written: 200)" % got)
	assert_eq(got, 100, "REPRODUCES: load_game prefers the stale <save> over the newer complete .tmp")
	# Lock released (scanner done), game restarted: still the stale file wins, then the next save
	# overwrites the .tmp, so the progress in it is gone for good.
	_unlock(path)
	got = _cubes_after_load()
	assert_eq(got, 100, "REPRODUCES: after the lock clears the newer .tmp is still passed over")
	assert_eq(int(SaveManager.read_world(path)["flags"]["c308_mark"]), 100, "REPRODUCES: title/preview read the stale one too")


func test_locked_save_during_background_autosave_and_profile_switch() -> void:
	_play(1, 100.0)
	assert_true(SaveManager.save_game(false))
	var path1: String = SaveManager.slot_path()
	if not _lock(path1):
		pending("chattr +i not available here")
		return
	var saved: Array = [0]
	var on_saved := func() -> void: saved[0] += 1
	EventBus.game_saved.connect(on_saved)
	GameState.flags["c308_mark"] = 300.0
	assert_true(SaveManager.save_game(false, true), "background autosave queued (reports true at once)")
	# Switch profile: set_profile waits for the write (finish_write) first.
	SaveManager.set_profile(2)
	EventBus.game_saved.disconnect(on_saved)
	gut.p("[c308] background write onto locked file: game_saved emitted %d times, p1 files %s" % [saved[0], str(DirAccess.get_files_at(SaveManager.profile_dir(1)))])
	assert_eq(saved[0], 0, "no save announced (silent: nothing tells the player the autosave failed)")
	assert_eq(SaveManager.profile_slot, 2, "the switch itself goes through")
	assert_true(FileAccess.file_exists(path1 + ".tmp"))
	_play(2, 7.0)
	assert_true(SaveManager.save_game(false), "profile 2 saves normally")
	# Switch back to profile 1 and continue.
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	var got: int = _cubes_after_load()
	gut.p("[c308] back on p1, load gives mark %d (newest written: 300)" % got)
	assert_eq(got, 100, "REPRODUCES: the switch back loads the save before the failed autosave")
	_unlock(path1)
	# p2 untouched by p1's lock.
	assert_eq(int(SaveManager.read_save(SaveManager.profile_dir(2).path_join("slot_0.save"))["flags"]["c308_mark"]), 7)


func test_locked_backup_only_costs_the_backup() -> void:
	_play(1, 100.0)
	assert_true(SaveManager.save_game(false))
	GameState.flags["c308_mark"] = 150.0
	assert_true(SaveManager.save_game(false))
	var path: String = SaveManager.slot_path()
	if not _lock(path + ".bak"):
		pending("chattr +i not available here")
		return
	GameState.flags["c308_mark"] = 200.0
	var ok: bool = SaveManager.save_game(false)
	var bak: int = int(SaveManager.read_dict(path + ".bak")["flags"]["c308_mark"])
	gut.p("[c308] locked .bak: save ok=%s, .bak holds %d, files %s" % [ok, bak, str(DirAccess.get_files_at(SaveManager.save_dir()))])
	assert_true(ok, "the save itself lands")
	assert_eq(_cubes_after_load(), 200)
	assert_eq(bak, 100, "the backup is two saves old (150 was deleted, not rotated)")
	assert_false(FileAccess.file_exists(path + ".tmp"))


func test_locked_profile_file_on_profile_switch() -> void:
	_play(1, 100.0)
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.profile["c308_note"] = "first"
	assert_true(CradleMode.save_profile())
	var pf: String = CradleMode.profile_path()
	if not _lock(pf):
		pending("chattr +i not available here")
		return
	CradleMode.profile["c308_note"] = "second"
	var ok: bool = CradleMode.save_profile()
	assert_false(ok, "profile write onto a locked profile.save fails")
	# CradleMode.load_profile reads through SaveManager.read_save (from_dict drops unknown keys, so
	# read the raw dictionary it starts from).
	var note: String = str(SaveManager.read_save(pf).get("c308_note", ""))
	gut.p("[c308] profile.save locked: save ok=%s, reload gives note '%s' (newest: second), .tmp present %s" % [ok, note, FileAccess.file_exists(pf + ".tmp")])
	assert_eq(note, "first", "REPRODUCES: the newer profile in .tmp is passed over on reload")
	_unlock(pf)


func test_profiles_cfg_locked_keeps_last_choice() -> void:
	_play(1, 1.0)
	assert_true(SaveManager.save_game(false))
	SaveManager.set_profile(2)
	var cfg: String = SaveManager.root_dir().path_join(SaveManager.PROFILES_CFG)
	if not _lock(cfg):
		pending("chattr +i not available here")
		return
	SaveManager.set_profile(3)
	gut.p("[c308] profiles.cfg locked: choice read back %d after switching to 3" % SaveManager.read_profile_choice())
	assert_eq(SaveManager.profile_slot, 3, "the session switches")
	assert_eq(SaveManager.read_profile_choice(), 2, "next launch opens the profile chosen before the lock (no data lost)")


# --- Guard for any reorder: a .tmp cut short by a crash must never beat the good save ---------

func test_cut_tmp_never_beats_the_save() -> void:
	_play(1, 100.0)
	assert_true(SaveManager.save_game(false))
	var path: String = SaveManager.slot_path()
	var whole: PackedByteArray = FileAccess.get_file_as_bytes(path)
	for cut: int in [0, 1, 16, whole.size() / 2, whole.size() - 1]:
		var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
		f.store_buffer(whole.slice(0, cut))
		f = null
		assert_eq(_cubes_after_load(), 100, "cut at %d/%d bytes: the save loads" % [cut, whole.size()])
		assert_eq(int(SaveManager.read_world(path)["flags"]["c308_mark"]), 100, "preview, cut %d" % cut)
	DirAccess.remove_absolute(path + ".tmp")
	# A whole .tmp left by a crash between the two renames (no save file): the [beat] case.
	GameState.flags["c308_mark"] = 400.0
	assert_true(SaveManager.write_dict(path + ".tmp.c308", GameState.to_dict()))
	DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(path + ".tmp.c308", path + ".tmp")
	assert_eq(_cubes_after_load(), 400, "crash between renames: the .tmp loads")
