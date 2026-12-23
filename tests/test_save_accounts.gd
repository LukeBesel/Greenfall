extends GutTest
## Steam Cloud with two Steam accounts on one computer, cut and misplaced cloud copies, and save
## stamps after a clock that was years ahead. All simulated: no Steam here.

const FakeSteam := preload("res://tests/test_steam.gd").FakeSteam


class Account:
	extends FakeSteam
	var id: int = 0
	func getSteamID() -> int: return id


var _keep: Array
var _apis: Array = []


func before_each() -> void:
	SaveManager.finish_write()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile, CradleMode.persist,
		CradleMode.path_override, Economy.planet["name"], Loader.active, SaveManager.enabled, GameState.to_dict(), GameState.saved_unix]
	SaveManager.dev_dir = "test_accounts_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	SaveManager.enabled = true
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	_open(1)


func after_each() -> void:
	SaveManager.finish_write()
	SteamService.detach()
	for a: Object in _apis:
		a.free()
	_apis = []
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.remove_tree(SaveManager.old_flat_root())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	Economy.planet["name"] = _keep[6]
	Loader.active = _keep[7]
	SaveManager.enabled = _keep[8]
	GameState.from_dict(_keep[9])
	GameState.saved_unix = _keep[10]


func _open(n: int) -> void:
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()
	if not SaveManager.load_game():
		GameState.new_game()


func _account(id: int) -> Account:
	var a := Account.new()
	a.id = id
	_apis.append(a)
	return a


## The game starts with this account signed in to Steam.
func _start(a: Account, n: int = 1) -> void:
	SteamService.detach()
	SteamService.attach(a, false)
	_open(n)


func _play(who: String) -> void:
	GameState.flags["who"] = who
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false))


func _who_in(bytes: PackedByteArray) -> String:
	var p := SaveManager.root_dir().path_join("look.tmp")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return str((SaveManager.read_dict(p).get("flags", {}) as Dictionary).get("who", ""))


func _save_bytes(who: String, stamp: float) -> PackedByteArray:
	var p := SaveManager.root_dir().path_join("make.x")
	assert_true(SaveManager.write_dict(p, {"version": GameState.SAVE_VERSION, "saved_unix": stamp, "flags": {"who": who}}))
	return FileAccess.get_file_as_bytes(p)


const R0: String = "r_p1_slot_0.save"


func test_two_steam_accounts_on_one_computer_keep_their_own_cloud_saves() -> void:
	var now := Time.get_unix_time_from_system()
	for theirs: float in [now - 86400.0, now + 86400.0]:  # the second account's own save: older, then newer
		var one := _account(76561190000000001)
		var two := _account(76561190000000002)
		_start(one)
		_play("account one")
		assert_eq(_who_in(one.files[R0]), "account one")
		two.files[R0] = _save_bytes("account two", theirs)
		_start(two)
		assert_eq(str(GameState.flags["who"]), "account one", "the game on this computer stays")
		assert_eq(_who_in(two.files[R0]), "account two", "the second account's cloud save is not replaced")
		_play("two, on one's profile")
		assert_eq(_who_in(two.files[R0]), "account two", "nor by an autosave")
		_start(one)
		assert_eq(str(GameState.flags["who"]), "two, on one's profile", "the newest game on this computer")
		assert_eq(_who_in(one.files[R0]), "two, on one's profile")
		SteamService.detach()
		SaveManager.remove_tree(SaveManager.root_dir())
		_open(1)


func test_a_profile_emptied_by_the_second_account_becomes_theirs() -> void:
	for start_over: bool in [false, true]:
		var one := _account(1)
		var two := _account(2)
		_start(one)
		_play("account one")
		two.files[R0] = _save_bytes("account two", Time.get_unix_time_from_system() - 86400.0)
		_start(two)
		if start_over:
			assert_true(CradleMode.reset_all())
			GameState.new_game()
			_play("two, new game")
			assert_eq(_who_in(two.files[R0]), "two, new game")
		else:
			SaveManager.delete_profile(1)
			CradleMode.reload_for_profile()
			assert_eq(_who_in(two.files[R0]), "account two", "only this computer's copy was deleted")
			_start(two)
			assert_eq(str(GameState.flags.get("who", "")), "account two", "their own cloud save comes down")
		assert_eq(_who_in(one.files[R0]), "account one", "the first account still has its game in its cloud")
		SteamService.detach()
		SaveManager.remove_tree(SaveManager.root_dir())
		_open(1)


func test_one_account_syncs_and_deletes_as_before() -> void:
	var a := _account(1)
	_start(a)
	_play("mine")
	SaveManager.delete_profile(1)
	assert_false(a.files.has(R0))
	assert_true(a.files.has("r_p1_erased.save"), "the deletion reaches the other computer")
	for nm: String in a.files:
		assert_false(nm.contains("steam_account"), "the mark is not uploaded")


func test_a_cut_or_misplaced_cloud_copy_never_replaces_a_save() -> void:
	var a := _account(1)
	_start(a)
	_play("local")
	var newer := _save_bytes("newer cloud", Time.get_unix_time_from_system() + 5000.0)
	for cut: int in [0, 1, 4, 30, newer.size() / 2, newer.size() - 1]:
		a.files[R0] = newer.slice(0, cut)
		_start(a)
		assert_eq(str(GameState.flags["who"]), "local", "cut at %d" % cut)
	a.files.clear()
	a.files["r_p2_slot_0.save"] = newer  # another profile's
	_start(a)
	assert_eq(str(GameState.flags["who"]), "local")
	_open(2)
	assert_eq(str(GameState.flags["who"]), "newer cloud")
	_open(1)
	a.files[R0] = newer
	_start(a)
	assert_eq(str(GameState.flags["who"]), "newer cloud")
	var kept := SteamCloud.conflicts(SaveManager.profile_dir(1))
	assert_eq(kept.size(), 1, "the losing game is kept as files")
	assert_eq(str(SaveManager.read_dict(SaveManager.profile_dir(1).path_join(kept[0]).path_join("slot_0.save"))["flags"]["who"]), "local")


# --- A clock that was years ahead ---------------------------------------------------------------

func test_every_save_of_a_profile_is_later_than_the_last_one() -> void:
	var y2099 := 4070908800.0
	Homeward.make_planet_world(1)
	assert_true(CradleMode.save_profile())
	_play("verdance")
	GameState.saved_unix = y2099  # one save while the clock stood in 2099, then it was put right
	_play("verdance 2099")
	var last := float(SaveManager.read_dict(SaveManager.slot_path())["saved_unix"])
	assert_gt(last, y2099)
	assert_true(CradleMode.switch_world(1))
	_play("ochre")
	var ochre := float(SaveManager.read_dict(SaveManager.slot_path())["saved_unix"])
	assert_gt(ochre, last, "the planet played last is the newest file")
	var other := _account(1)
	var cloud := SteamCloud.new(other)
	for nm: String in ["profile.save", "slot_0.save", "slot_1.save"]:
		assert_true(cloud.push(SaveManager.save_dir().path_join(nm)))
	# This computer goes back to the day before Ochre: the cloud's set is the newer one, not a tie.
	var d := SaveManager.read_dict(SaveManager.slot_path())
	d["saved_unix"] = last - 10.0
	d["flags"]["who"] = "ochre, old"
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), d))
	var p := SaveManager.read_dict(CradleMode.profile_path())
	p["saved_unix"] = last - 10.0
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), p))
	assert_eq(cloud.sync_dir(SaveManager.save_dir(), SteamCloud.profile_prefix(1, true)).get("slot_1.save"), "cloud")
	_open(1)
	assert_eq(str(GameState.flags["who"]), "ochre")


func test_renaming_a_parked_profile_keeps_it_the_newest() -> void:
	_play("ahead")
	CradleMode.profile["saved_unix"] = 4070908800.0
	assert_true(CradleMode.save_profile())
	var was := float(SaveManager.read_dict(ProfileSlots.profile_file(1))["saved_unix"])
	_open(2)
	assert_true(ProfileSlots.rename(1, "Ana"))
	assert_gt(float(SaveManager.read_dict(ProfileSlots.profile_file(1))["saved_unix"]), was)
	# A last write whose rename was refused sits beside it as .tmp: the name must win.
	assert_eq(str(CradleMode.read_profile_copy(ProfileSlots.profile_file(1))["name"]), "Ana")


func test_the_conflict_just_kept_is_not_the_one_dropped() -> void:
	var dir := SaveManager.save_dir()
	for i: int in SteamCloud.KEEP:
		DirAccess.make_dir_recursive_absolute(dir.path_join("conflict_%d" % (4070908800 + i)))
	var a := _account(1)
	_start(a)
	_play("local")
	a.files[R0] = _save_bytes("cloud", Time.get_unix_time_from_system() + 5000.0)
	_start(a)
	var held: Array = []
	for c: String in SteamCloud.conflicts(dir):
		held.append_array(DirAccess.get_files_at(dir.path_join(c)))
	assert_eq(SteamCloud.conflicts(dir).size(), SteamCloud.KEEP)
	assert_has(held, "slot_0.save")
