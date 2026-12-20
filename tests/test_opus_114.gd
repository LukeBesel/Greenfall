extends GutTest
## O114 · Two machines play the same save profile apart, then Steam Cloud brings them together.
## Real SaveManager / CradleMode / Homeward drive payment / SteamCloud.sync_dir, two isolated save
## trees (SaveManager.dev_dir "o114_A" and "o114_B" under the test's XDG_DATA_HOME) and a local fake
## cloud (a Dictionary). No Steam client, no network. Saved times are stamped explicitly so the
## timeline is the same on every run (t = 100 ancestor, 200 A buys the drive, 300 A plays on,
## 400 B, offline the whole time, plays Verdance on).

const SetSync := preload("res://systems/opus/o114/profile_sync.gd")
const CUBES0: float = 2000000.0
const PARTS0: float = 400.0
const B_GAIN: float = 500000.0
const A_GAIN: float = 10000.0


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
var _prefix: String = SteamCloud.profile_prefix(1, true)


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override]
	SteamService.detach()
	for m: String in ["A", "B"]:
		_use(m)
		_wipe(SaveManager.root_dir())
	_cloud = FakeCloud.new()


func after_each() -> void:
	for m: String in ["A", "B"]:
		_use(m)
		_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_before)
	_cloud.free()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## Switch the whole process to machine `m`'s save tree.
func _use(m: String) -> void:
	SaveManager.dev_dir = "o114_" + m
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.persist = true
	CradleMode.path_override = ""


func _dir(m: String) -> String:
	_use(m)
	return SaveManager.save_dir()


func _restamp(path: String, t: float) -> void:
	var d: Dictionary = SaveManager.read_dict(path)
	assert_false(d.is_empty(), "restamp " + path)
	d["saved_unix"] = t
	assert_true(SaveManager.write_dict(path, d))
	DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)  # one generation per step keeps the trace readable


## Continue on machine `m`, as the title does: profile, then the current world's slot.
func _continue(m: String) -> void:
	_use(m)
	CradleMode.load_profile()
	CradleMode.apply_current()
	assert_true(SaveManager.load_game(), "Continue on " + m)


func _snapshot() -> Dictionary:
	return {"drive": Homeward.drive(), "cubes": GameState.get_currency("cubes").to_float(),
		"parts": GameState.get_currency("parts").to_float(), "paid": GameState.flags.get("drive_payment") != null,
		"worlds": CradleMode.worlds().size()}


func _push_all(m: String) -> void:
	var c := SteamCloud.new(_cloud)
	for f: String in DirAccess.get_files_at(_dir(m)):
		if f.ends_with(".save"):
			assert_true(c.push(_dir(m).path_join(f), _prefix + f), "push " + f)


## The shared start, A's history (online) and B's history (offline). Returns both machines' end states.
func _diverge(b_slot_t: float = 400.0, b_rename_t: float = -1.0) -> Dictionary:
	# t=100 ancestor on A, copied to B: both machines in step with the cloud.
	_use("A")
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.apply_current()
	GameState.from_dict({})
	GameState.currencies["cubes"] = BigNum.from_float(CUBES0)
	GameState.currencies["parts"] = BigNum.from_float(PARTS0)
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	var da: String = _dir("A")
	for f: String in ["slot_0.save", "profile.save"]:
		_restamp(da.path_join(f), 100.0)
	var db: String = _dir("B")
	DirAccess.make_dir_recursive_absolute(db)
	for f: String in ["slot_0.save", "profile.save"]:
		assert_eq(DirAccess.copy_absolute(da.path_join(f), db.path_join(f)), OK)
	_push_all("A")
	# A, t=200: buys the Mk V drive through the production payment (world pays, profile owns the drive).
	_continue("A")
	var nd: Dictionary = Homeward.next_drive()
	assert_eq(int(nd.get("tier", 0)), 5)
	assert_true(Homeward._pay_drive(5, nd["cost"]), "A pays for the drive")
	Homeward.state()["drive"] = 5
	Homeward.save()
	for f: String in ["slot_0.save", "profile.save"]:
		_restamp(da.path_join(f), 200.0)
	# A, t=300: plays on (a Verdance-only world saves only its slot).
	_continue("A")
	GameState.add_currency("cubes", BigNum.from_float(A_GAIN))
	assert_true(SaveManager.save_game(false))
	_restamp(da.path_join("slot_0.save"), 300.0)
	_push_all("A")
	_continue("A")
	var a_end: Dictionary = _snapshot()
	# B, t=400, offline since t=100: plays Verdance on from the ancestor.
	_continue("B")
	GameState.add_currency("cubes", BigNum.from_float(B_GAIN))
	assert_true(SaveManager.save_game(false))
	_restamp(db.path_join("slot_0.save"), b_slot_t)
	if b_rename_t > 0.0:  # B renames its profile on the title (only profile.save is written)
		_continue("B")
		assert_true(ProfileSlots.rename(1, "Offline PC"))
		_restamp(db.path_join("profile.save"), b_rename_t)
	_continue("B")
	var b_end: Dictionary = _snapshot()
	gut.p("[o114] A end %s | B end %s" % [str(a_end), str(b_end)])
	return {"A": a_end, "B": b_end}


func _is_one_history(s: Dictionary, ends: Dictionary) -> bool:
	for k: String in ends:
		var e: Dictionary = ends[k]
		if int(s["drive"]) == int(e["drive"]) and is_equal_approx(float(s["cubes"]), float(e["cubes"])) \
				and is_equal_approx(float(s["parts"]), float(e["parts"])):
			return true
	return false


func test_per_file_sync_mixes_histories_and_duplicates_the_drive_payment() -> void:
	var ends: Dictionary = _diverge()
	# B comes online: production per-file sync.
	var res: Dictionary = SteamCloud.new(_cloud).sync_dir(_dir("B"), _prefix)
	gut.p("[o114] B per-file sync: %s" % str(res))
	_continue("B")
	var b: Dictionary = _snapshot()
	gut.p("[o114] B after sync: %s" % str(b))
	assert_eq(res.get("profile.save"), "cloud", "A's profile (t=200) beats B's ancestor copy (t=100)")
	assert_eq(res.get("slot_0.save"), "local", "B's slot (t=400) beats A's (t=300)")
	# BASE DEFECT: neither machine ever had this game.
	assert_false(_is_one_history(b, ends), "BASE: the result is a mix of the two histories")
	assert_eq(int(b["drive"]), 5, "the drive A paid for")
	assert_false(bool(b["paid"]), "...without A's payment in the world")
	assert_almost_eq(float(b["cubes"]), CUBES0 + B_GAIN, 0.5, "and B's unspent cubes")
	gut.p("[o114] duplicated: Mk V drive owned (A) while its price, 1200000 cubes + 300 parts, is still in the world (B): cubes %.0f, parts %.0f" % [float(b["cubes"]), float(b["parts"])])
	# A launches next: the same mix arrives there (B uploaded its winning slot).
	var res_a: Dictionary = SteamCloud.new(_cloud).sync_dir(_dir("A"), _prefix)
	_continue("A")
	var a: Dictionary = _snapshot()
	gut.p("[o114] A per-file sync %s -> %s" % [str(res_a), str(a)])
	assert_false(_is_one_history(a, ends), "BASE: A converges on the same mix")
	assert_eq(a, b, "both machines agree on the mixed game")
	assert_true(FileAccess.file_exists(_dir("A").path_join("slot_0.save.local_bak")), "A's own slot only survives as .local_bak")


func test_set_sync_keeps_one_whole_history_and_archives_the_other() -> void:
	var ends: Dictionary = _diverge()
	var sync := SetSync.new(_cloud)
	var res: Dictionary = sync.sync_dir(_dir("B"), _prefix)
	gut.p("[o114] B set sync: %s, archived in %s" % [str(res), sync.last_conflict])
	_continue("B")
	var b: Dictionary = _snapshot()
	assert_true(_is_one_history(b, ends), "B is exactly one machine's game: %s" % str(b))
	assert_eq(b, ends["B"], "the newest history (B, t=400) wins whole")
	# The losing history (A's paid drive) is kept as a full set, never merged in.
	assert_true(res.get("slot_0.save") == "local" and res.get("profile.save") == "local")
	var conf: Array = SetSync.conflicts(_dir("B"))
	assert_eq(conf.size(), 1, "A's cloud set, replaced by B's, is kept on B as well")
	var on_b: String = _dir("B").path_join(str(conf[0]))
	assert_eq(int(SaveManager.read_dict(on_b.path_join("profile.save")).get("homeward", {}).get("drive", 0)), 5)
	# A launches: the cloud now holds B's whole set; A's history goes aside whole.
	var sync_a := SetSync.new(_cloud)
	var res_a: Dictionary = sync_a.sync_dir(_dir("A"), _prefix)
	_continue("A")
	var a: Dictionary = _snapshot()
	gut.p("[o114] A set sync: %s -> %s, archive %s" % [str(res_a), str(a), sync_a.last_conflict])
	assert_eq(a, ends["B"], "A converges on B's whole game")
	assert_ne(sync_a.last_conflict, "")
	var kept_slot: Dictionary = SaveManager.read_dict(sync_a.last_conflict.path_join("slot_0.save"))
	var kept_prof: Dictionary = SaveManager.read_dict(sync_a.last_conflict.path_join("profile.save"))
	assert_eq(str(kept_slot.get("flags", {}).get("drive_payment", "")).length(), 32, "A's paid slot kept")
	assert_eq(int(kept_prof.get("homeward", {}).get("drive", 0)), 5, "with the profile that owns the drive")
	assert_false(FileAccess.file_exists(_dir("A").path_join("slot_0.save.bak")), "no losing .bak left beside the winner")
	# A second sync is a no-op (sets equal), and the archive is not touched.
	assert_eq(SetSync.new(_cloud).sync_dir(_dir("A"), _prefix), {})
	assert_eq(SetSync.conflicts(_dir("A")).size(), 1)


func test_set_sync_local_newer_wins_whole_and_archives_cloud_only_files() -> void:
	var ends: Dictionary = _diverge()
	# A writes a world B never had (slot_3, stamped 350) and uploads it; B (t=400) is still newer.
	var da: String = _dir("A")
	assert_true(SaveManager.write_dict(da.path_join("slot_3.save"), {"version": 1.0, "saved_unix": 350.0, "flags": {"m": "A only"}}))
	SteamCloud.new(_cloud).push(da.path_join("slot_3.save"), _prefix + "slot_3.save")
	var sync := SetSync.new(_cloud)
	var res: Dictionary = sync.sync_dir(_dir("B"), _prefix)
	gut.p("[o114] B set sync with a cloud-only slot: %s, archive %s" % [str(res), sync.last_conflict])
	assert_eq(res.get("slot_3.save"), "archived")
	assert_false(_cloud.files.has(_prefix + "slot_3.save"), "the losing history's extra file leaves the cloud")
	assert_true(FileAccess.file_exists(sync.last_conflict.path_join("slot_3.save")), "...but is kept locally")
	assert_false(FileAccess.file_exists(_dir("B").path_join("slot_3.save")), "and is not mixed into the winner")
	_continue("B")
	assert_eq(_snapshot(), ends["B"])


func test_set_sync_unreadable_cloud_changes_nothing() -> void:
	_diverge()
	_cloud.files[_prefix + "slot_0.save"] = PackedByteArray([1, 2, 3])  # truncated download
	var db: String = _dir("B")
	var before: PackedByteArray = FileAccess.get_file_as_bytes(db.path_join("slot_0.save"))
	var sync := SetSync.new(_cloud)
	assert_eq(sync.sync_dir(db, _prefix), {})
	assert_eq(FileAccess.get_file_as_bytes(db.path_join("slot_0.save")), before)
	assert_false(sync.push(db.path_join("slot_0.save"), _prefix + "slot_0.save"), "no upload over the unread copy")
	assert_eq(SetSync.conflicts(db), [])


func test_single_machine_flow_unchanged() -> void:
	# One machine, online: every save pushed. The set sync must do nothing on relaunch, like production.
	_use("A")
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.apply_current()
	GameState.from_dict({})
	GameState.currencies["cubes"] = BigNum.from_float(CUBES0)
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	_push_all("A")
	assert_eq(SteamCloud.new(_cloud).sync_dir(_dir("A"), _prefix).values().filter(func(v: Variant) -> bool: return v == "cloud"), [])
	assert_eq(SetSync.new(_cloud).sync_dir(_dir("A"), _prefix), {})
	# A fresh install (empty local): both take the whole cloud set.
	var dc: String = _dir("B")
	var r: Dictionary = SetSync.new(_cloud).sync_dir(dc, _prefix)
	assert_eq(r.get("slot_0.save"), "cloud")
	assert_eq(r.get("profile.save"), "cloud")
	assert_eq(SetSync.conflicts(dc), [])


func test_per_file_sync_can_also_lose_a_paid_purchase() -> void:
	# Mirror case: B (offline) only renamed its profile late (t=450) and saved its slot early (t=250).
	var ends: Dictionary = _diverge(250.0, 450.0)
	var res: Dictionary = SteamCloud.new(_cloud).sync_dir(_dir("B"), _prefix)
	_continue("B")
	var b: Dictionary = _snapshot()
	gut.p("[o114] B per-file sync (rename case) %s -> %s" % [str(res), str(b)])
	assert_eq(res.get("profile.save"), "local")
	assert_eq(res.get("slot_0.save"), "cloud")
	assert_false(_is_one_history(b, ends), "BASE: a mix again")
	assert_true(bool(b["paid"]), "A's world, which paid for the drive")
	assert_eq(int(b["drive"]), 0, "BASE: ...under B's profile, which has no drive: the purchase is lost")
	# The set rule on the same timeline (fresh trees, same stamps):
	after_each()
	before_each()
	ends = _diverge(250.0, 450.0)
	SetSync.new(_cloud).sync_dir(_dir("B"), _prefix)
	_continue("B")
	assert_eq(_snapshot(), ends["B"], "set rule: B's whole newer history, nothing lost (A's kept in conflict_*)")
	assert_eq(SetSync.conflicts(_dir("B")).size(), 1)
