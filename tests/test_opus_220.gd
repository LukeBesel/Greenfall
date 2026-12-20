extends GutTest
## O220 (docs/opus/O220.md): Steam Cloud copies of one save profile from two machines whose
## campaigns put DIFFERENT worlds in the same slot number (A: slot 1 = Ochre, B: slot 1 = the
## planet B flew to), arriving out of order (a profile uploaded before its new world's slot).
## Real production calls: SaveManager.save_game / load_game, CradleMode.save_profile /
## load_profile / read_continue_save / switch_world, Homeward.travel_to_planet,
## SteamCloud.push / sync_dir. Two save trees (SaveManager.dev_dir o220_A / o220_B) and a local
## fake cloud (a Dictionary): no Steam, no network. Saved times are stamped explicitly
## (fixed timeline, no randomness). Built on O114's rig (opus/O114-6762a034).
## A second profile (p2) with its own slot 1 syncs in the same pass to check the profiles never mix.

## Set true in a copy with tools/opus/o114/steam_cloud_set_rule.diff (O114's set rule) applied.
const SET_RULE := false


class FakeCloud:
	extends Object
	var files: Dictionary = {}
	func isCloudEnabledForAccount() -> bool: return true
	func isCloudEnabledForApp() -> bool: return true
	func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
		files[n] = data
		return true
	func fileRead(n: String, _size: int) -> Dictionary: return {"ret": files.has(n), "buf": files.get(n, PackedByteArray())}
	func fileExists(n: String) -> bool: return files.has(n)
	func getFileSize(n: String) -> int: return (files.get(n, PackedByteArray()) as PackedByteArray).size()
	func fileDelete(n: String) -> bool: return files.erase(n)
	func getFileCount() -> int: return files.size()
	func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}


var _keep: Array
var _before: Dictionary
var _cloud: FakeCloud
var _b_planet: int = 2


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, Loader.active, Homeward.hud_override]
	SteamService.detach()
	Loader.active = false
	Homeward.hud_override = -1.0
	for m: String in ["A", "B"]:
		_use(m, 1)
		_wipe(SaveManager.root_dir())
	_cloud = FakeCloud.new()


func after_each() -> void:
	for m: String in ["A", "B"]:
		_use(m, 1)
		_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	Loader.active = _keep[7]
	Homeward.hud_override = _keep[8]
	GameState.from_dict(_before)
	Research.reload()
	_cloud.free()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## Switch the whole process to machine `m`'s save tree, profile `n`; load nothing.
func _use(m: String, n: int) -> void:
	SaveManager.finish_write()
	SaveManager.dev_dir = "o220_" + m
	SaveManager.set_profile(n)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.persist = true
	CradleMode.path_override = ""


func _dir(m: String, n: int = 1) -> String:
	_use(m, n)
	return SaveManager.save_dir()


func _restamp(path: String, t: float) -> void:
	var d: Dictionary = SaveManager.read_dict(path)
	assert_false(d.is_empty(), "restamp " + path)
	d["saved_unix"] = t
	assert_true(SaveManager.write_dict(path, d))
	DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)


## Steam's on_saved: one file to the cloud, under the profile's prefix.
func _push(m: String, n: int, f: String) -> void:
	var dir := _dir(m, n)
	assert_true(SteamCloud.new(_cloud).push(dir.path_join(f), SteamCloud.profile_prefix(n, true) + f), "push %s %d %s" % [m, n, f])


## Continue on machine `m`, as the title does.
func _continue(m: String, n: int = 1) -> void:
	_use(m, n)
	CradleMode.profile = {}
	CradleMode.load_profile()
	CradleMode.read_continue_save()
	CradleMode.apply_current()
	GameState.new_game()
	SaveManager.load_game()


## Mark the loaded world so its slot file says whose world it is (flags survive saves).
func _mark(owner: String) -> void:
	GameState.flags["o220_owner"] = "%s:%s" % [owner, CradleMode.world_name()]


## The profile's worlds as "name@slot", and each listed slot's own mark.
func _picture(m: String, n: int = 1) -> Dictionary:
	_continue(m, n)
	var out := {"profile": str(CradleMode.profile.get("name", "")), "current": CradleMode.world_name(),
		"parts": GameState.get_currency("parts").to_float(), "worlds": [], "marks": [], "mismatch": []}
	for w: Dictionary in CradleMode.worlds():
		var slot := int(w.get("slot", -1))
		var d := SaveManager.read_world(SaveManager.slot_path(slot))
		var mark := str((d.get("flags", {}) as Dictionary).get("o220_owner", "-"))
		(out["worlds"] as Array).append("%s@%d" % [str(w.get("name", "?")), slot])
		(out["marks"] as Array).append(mark)
		# The slot must hold this profile's own world: same machine, same world name.
		if mark != "-" and mark != "%s:%s" % [out["profile"], str(w.get("name", "?"))]:
			(out["mismatch"] as Array).append("%s@%d holds %s" % [str(w.get("name", "?")), slot, mark])
	return out


## t=100 shared ancestor (profile 1: Verdance; profile 2: Verdance + a planet in slot 1) on A, B
## and the cloud. Then A online and B offline play profile 1 apart:
##   A: t=200 flies to Ochre (slot 1), t=300 plays Ochre, t=500 flies home (profile + slot_0 at 500)
##   B: t=250 flies to planet 2 (slot 1), t=400 plays there
## upload: which of A's files reached the cloud ("all", or "profile_first": A's last slot_0 save
## never uploaded, as when the game closes between the profile write and the next autosave).
func _timeline(upload: String) -> void:
	# Ancestor, made on A for both profiles and copied to B.
	for n: int in [1, 2]:
		_use("A", n)
		CradleMode.profile = CradleMode.default_profile()
		CradleMode.profile["name"] = "A" if n == 1 else "Two"
		CradleMode.apply_current()
		GameState.from_dict({})
		GameState.currencies["parts"] = BigNum.from_float(37.0)
		_mark("A" if n == 1 else "Two")
		assert_true(SaveManager.save_game(false))
		assert_true(CradleMode.save_profile())
		if n == 2:
			assert_true(Homeward.travel_to_planet(1, null))
			_mark("Two")
			assert_true(SaveManager.save_game(false))
			assert_true(CradleMode.save_profile())
		for f: String in DirAccess.get_files_at(_dir("A", n)):
			if f.ends_with(".save"):
				_restamp(_dir("A", n).path_join(f), 100.0)
		var db := _dir("B", n)
		DirAccess.make_dir_recursive_absolute(db)
		for f: String in DirAccess.get_files_at(_dir("A", n)):
			if f.ends_with(".save"):
				assert_eq(DirAccess.copy_absolute(_dir("A", n).path_join(f), db.path_join(f)), OK)
				_push("A", n, f)
	# B renames its copy of profile 1 in the ancestor so the marks tell the machines apart.
	_continue("B")
	CradleMode.profile["name"] = "B"
	_mark("B")
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	for f: String in ["profile.save", "slot_0.save"]:
		_restamp(_dir("B").path_join(f), 100.0)
	# A online.
	var da := _dir("A")
	_continue("A")
	assert_true(Homeward.travel_to_planet(1, null))  # profile written and uploaded before Ochre has a slot
	_mark("A")
	_restamp(da.path_join("profile.save"), 200.0)
	_push("A", 1, "profile.save")
	_continue("A")
	GameState.add_currency("cubes", BigNum.from_float(300.0))
	_mark("A")
	assert_true(SaveManager.save_game(false))  # _saved -> save_profile too
	_restamp(da.path_join("slot_1.save"), 300.0)
	_restamp(da.path_join("profile.save"), 300.0)
	_push("A", 1, "slot_1.save")
	_push("A", 1, "profile.save")
	_continue("A")
	assert_true(Homeward.travel_to_planet(0, null), "A flies home")
	_mark("A")
	assert_true(SaveManager.save_game(false))
	_restamp(da.path_join("slot_0.save"), 500.0)
	_restamp(da.path_join("profile.save"), 500.0)
	_push("A", 1, "profile.save")
	if upload == "all":
		_push("A", 1, "slot_0.save")
	# B offline.
	var db := _dir("B")
	_continue("B")
	if not Homeward.travel_to_planet(_b_planet, null):
		_b_planet = 1
		assert_true(Homeward.travel_to_planet(_b_planet, null), "B flies")
	_mark("B")
	_restamp(db.path_join("profile.save"), 250.0)
	_continue("B")
	GameState.add_currency("cubes", BigNum.from_float(4000.0))
	_mark("B")
	assert_true(SaveManager.save_game(false))
	_restamp(db.path_join("slot_1.save"), 400.0)
	_restamp(db.path_join("profile.save"), 400.0)


## B comes online (both profiles sync), then A starts again.
func test_out_of_order_copies_with_conflicting_slot_numbers(upload: String = use_parameters(["all", "profile_first"])) -> void:
	_timeline(upload)
	var a_own := _picture("A")
	var b_own := _picture("B")
	gut.p("[%s] A's own game: %s" % [upload, a_own])
	gut.p("[%s] B's own game: %s" % [upload, b_own])
	assert_eq(a_own["mismatch"], [], "A alone is consistent")
	assert_eq(b_own["mismatch"], [], "B alone is consistent")
	var res1 := SteamCloud.new(_cloud).sync_dir(_dir("B", 1), SteamCloud.profile_prefix(1, true))
	var res2 := SteamCloud.new(_cloud).sync_dir(_dir("B", 2), SteamCloud.profile_prefix(2, true))
	var b := _picture("B")
	var b2 := _picture("B", 2)
	gut.p("[%s] B sync p1 %s p2 %s -> %s | p2 %s" % [upload, res1, res2, b, b2])
	var res_a := SteamCloud.new(_cloud).sync_dir(_dir("A", 1), SteamCloud.profile_prefix(1, true))
	var a := _picture("A")
	gut.p("[%s] A sync %s -> %s" % [upload, res_a, a])
	# What entering the "Ochre" record on A now gives: the planet the profile flies to vs the world loaded.
	_continue("A")
	for i: int in CradleMode.worlds().size():
		if str((CradleMode.worlds()[i] as Dictionary).get("name", "")) == "Ochre":
			CradleMode.switch_world(i, null)
	gut.p("[%s] A enters Ochre: Homeward planet %d (%s), loaded world mark %s, arrived planet flag %s" % [upload,
		Homeward.current_planet(), CradleMode.world_name(), GameState.flags.get("o220_owner", "-"), GameState.flags.get("home_arrived_planet", "-")])
	assert_eq(b2["mismatch"], [], "profile 2 (its own slot 1) never takes profile 1's copies")
	assert_eq(b2["worlds"], ["Verdance@0", "Ochre@1"])
	if SET_RULE:
		var kept := []
		for sub: String in DirAccess.get_directories_at(_dir("B")):
			for f: String in DirAccess.get_files_at(_dir("B").path_join(sub)):
				kept.append("%s/%s" % [sub, f])
		gut.p("[%s] B's own files kept by the set rule: %s" % [upload, kept])
		assert_true(kept.any(func(x: String) -> bool: return x.ends_with("/slot_1.save")), "B's own slot 1 world is kept, not lost")
		assert_eq(b["mismatch"], [], "B ends on one machine's whole game")
		assert_eq(a["mismatch"], [], "A ends on one machine's whole game")
		assert_true(str(b["profile"]) in ["A", "B"] and b["worlds"] == (a_own["worlds"] if b["profile"] == "A" else b_own["worlds"]))
	else:
		# Base 6762a034 (per-file newest wins): A's profile (t=500) lists Ochre@1, B's slot_1 (t=400,
		# B's planet) is newer than A's (t=300): B's world sits under A's Ochre record.
		assert_ne(b["mismatch"], [], "REPRODUCES: B's slot 1 holds another campaign's world under this record")
		assert_ne(a["mismatch"], [], "REPRODUCES: A downloads it too; A's Ochre survives only as slot_1.save.local_bak")
		assert_true(FileAccess.file_exists(_dir("A").path_join("slot_1.save.local_bak")))
