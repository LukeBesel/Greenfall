extends GutTest
## O217 (docs/opus/O217.md): save file identity under case folding and Unicode normalization.
## Run plain (Linux, case-sensitive) and under tools/opus/o217/foldfs.c (LD_PRELOAD, FOLDFS_ROOT =
## the isolated XDG_DATA_HOME): lookups ignore case and NFC/NFD, new names keep their case, like
## NTFS / APFS. Tests that need folding report "pending" in a plain run.
## Real production calls: SaveManager.write_dict / read_save / read_world / save_game / load_game /
## has_save / delete_save / delete_profile / migrate_to_profiles / import_flat_tree,
## ProfileSlots.rename / summary, CradleMode.reload_for_profile, Homeward.travel_to_planet,
## SteamCloud.sync_dir / cloud_name with a local fake cloud (no Steam, no network).

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const EXTS := ["", ".tmp", ".bak", ".broken", ".v9", ".local_bak", ".download", ".demo_imported"]


## A local stand-in for ISteamRemoteStorage (same calls SteamCloud makes). fold = the cloud
## namespace ignores case (an assumption to test both ways; Steam's own rule is not modelled).
class FakeCloud:
	extends Object
	var files: Dictionary = {}
	var fold: bool = false
	func _k(n: String) -> String:
		if fold:
			for k: String in files:
				if k.to_lower() == n.to_lower():
					return k
		return n
	func isCloudEnabledForAccount() -> bool: return true
	func isCloudEnabledForApp() -> bool: return true
	func fileWrite(n: String, data: PackedByteArray, _size: int = 0) -> bool:
		files[_k(n)] = data
		return true
	func fileRead(n: String, _size: int) -> Dictionary: return {"ret": files.has(_k(n)), "buf": files.get(_k(n), PackedByteArray())}
	func fileExists(n: String) -> bool: return files.has(_k(n))
	func getFileSize(n: String) -> int: return (files.get(_k(n), PackedByteArray()) as PackedByteArray).size()
	func fileDelete(n: String) -> bool: return files.erase(_k(n))
	func getFileCount() -> int: return files.size()
	func getFileNameAndSize(i: int) -> Dictionary: return {"name": files.keys()[i], "size": 0}


var _state: Dictionary
var _previous: Array
var _scratch: String


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_217_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_scratch = "user://o217_scratch_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_scratch)
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []


func _rmtree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d: String in DirAccess.get_directories_at(dir):
		_rmtree(dir.path_join(d))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func after_each() -> void:
	SaveManager.finish_write()
	_rmtree(SaveManager.root_dir())
	_rmtree(_scratch)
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


## True when this process runs on the simulated folding file system.
func _folding() -> bool:
	var p := _scratch.path_join("O217Probe")
	FileAccess.open(p, FileAccess.WRITE).store_string("x")
	var f := FileAccess.file_exists(_scratch.path_join("o217probe"))
	DirAccess.remove_absolute(p)
	return f


## Godot 4.7.2 warns "Case mismatch opening requested file" when a lookup resolves to another
## spelling: expected on the folding disk, so those engine messages are not failures here.
func _accept_case_warnings() -> int:
	var n := 0
	for e: Variant in get_errors():
		if str(e.code).contains("Case mismatch") or str(e.rationale).contains("Case mismatch"):
			e.handled = true
			n += 1
	return n


func _need_folding() -> bool:
	if _folding():
		return true
	pending("needs tools/opus/o217/foldfs.so (LD_PRELOAD); see docs/opus/O217.md")
	return false


func _activate(n: int) -> void:
	SaveManager.finish_write()
	SaveManager.set_profile(n)
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()


## 1. Every name the save code creates, local and cloud, stays distinct under case folding and
## NFC/NFD, and is plain lower-case ASCII (so no file system can respell it).
func test_every_save_name_is_fold_unique_lowercase_ascii() -> void:
	var names: Array = [SaveManager.PROFILES_CFG, SaveManager.FLAT_IMPORT_MARKER]
	var cloud: Array = []
	for n: int in range(1, SaveManager.PROFILES + 1):
		for base: String in ["profile.save"] + range(12).map(func(s: int) -> String: return "slot_%d.save" % s):
			for ext: String in EXTS:
				names.append("p%d/%s%s" % [n, base, ext])
			for root: String in ["user://saves", "user://saves" + SaveManager.ROUND_SUFFIX, "user://saves_demo", "user://saves_demo" + SaveManager.ROUND_SUFFIX]:
				cloud.append(SteamCloud.cloud_name("%s/p%d/%s" % [root, n, base]))
	for list: Array in [names, cloud]:
		var seen := {}
		for nm: String in list:
			assert_eq(nm, nm.to_lower(), "lower case: " + nm)
			assert_true(nm.to_ascii_buffer().get_string_from_ascii() == nm and nm.to_utf8_buffer().size() == nm.length(), "ASCII: " + nm)
			seen[nm.to_lower()] = int(seen.get(nm.to_lower(), 0)) + 1
		for k: String in seen:
			if int(seen[k]) > 1 and list == names:
				fail_test("fold collision " + k)
	# Cloud names of the demo and full game are the same on purpose ("p1_" / "r_p1_"), never a fold accident.
	assert_eq(SteamCloud.cloud_name("user://saves_round/p2/slot_0.save"), "r_p2_slot_0.save")
	assert_eq(SteamCloud.cloud_name("user://saves/p2/slot_0.save"), "p2_slot_0.save")


## 2. A whole campaign on the folding file system: same worlds, Continue, rename, delete.
func test_campaign_round_trip_on_the_file_system_in_use() -> void:
	gut.p("folding file system: %s" % _folding())
	_activate(2)
	assert_true(ProfileSlots.rename(2, "Jos\u00e9"))
	GameState.add_currency("parts", BigNum.from_float(37.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	_activate(1)
	var card := ProfileSlots.summary(2)
	assert_eq([card["name"], card["worlds"], card["world"]], ["Jos\u00e9", 2, "Ochre"])
	_activate(2)
	assert_true(SaveManager.load_game())
	assert_eq(CradleMode.world_name(), "Ochre")
	var files := Array(DirAccess.get_files_at(SaveManager.profile_dir(2)))
	files.sort()
	var folded := {}
	for f: String in files:
		folded[f.to_lower()] = true
	assert_eq(folded.size(), files.size(), "no two spellings of one file: %s" % [files])
	for f: String in ["profile.save", "slot_0.save", "slot_1.save"]:
		assert_has(files, f)
	SaveManager.delete_save(1)
	assert_false(SaveManager.has_save(1))
	SaveManager.delete_profile(2)
	assert_eq(Array(DirAccess.get_files_at(SaveManager.profile_dir(2))), [], "profile erased")


## 3. The save tree under a user folder with a non-ASCII name (a Windows / macOS account
## "José"), written NFC by the game; with FOLDFS_NFD=1 the disk stores it NFD (HFS+).
func test_non_ascii_user_folder_name() -> void:
	var dir := _scratch.path_join("Jos\u00e9 \u00c5sa").path_join("p1")
	DirAccess.make_dir_recursive_absolute(dir)
	var p := dir.path_join("slot_0.save")
	assert_true(SaveManager.write_dict(p, {"version": 1, "saved_unix": 5.0, "m": "a"}))
	assert_true(SaveManager.write_dict(p, {"version": 1, "saved_unix": 6.0, "m": "b"}))
	assert_eq(str(SaveManager.read_save(p).get("m")), "b")
	var listed := Array(DirAccess.get_directories_at(_scratch))
	gut.p("stored folder name code points: %s" % [listed.map(func(s: String) -> int: return s.length())])
	assert_eq(Array(DirAccess.get_files_at(dir)).size(), 2, "slot_0.save + .bak, reachable through the NFC name")


## 4. A leftover copy whose name differs only in case ("Slot_0.save.TMP": a sync tool, an
## archive restore, a manual copy). On a folding disk it IS the slot's .tmp for every lookup
## (has_save, read_world, load_game), but delete_save compares listed names case-sensitively and
## leaves it: the erased world comes back. Asserted as base behaviour.
func test_delete_save_misses_a_case_variant_leftover() -> void:
	if not _need_folding():
		return
	_activate(1)
	GameState.add_currency("cubes", BigNum.from_float(4242.0))
	assert_true(SaveManager.save_game(false))
	var path := SaveManager.slot_path(0)
	var bytes := FileAccess.get_file_as_bytes(path)
	FileAccess.open(path.get_base_dir().path_join("Slot_0.save.TMP"), FileAccess.WRITE).store_buffer(bytes)
	assert_true(FileAccess.file_exists(path + ".tmp"), "the folding disk resolves the variant as the .tmp")
	SaveManager.delete_save(0)
	var back := SaveManager.has_save(0)
	gut.p("after delete_save: has_save=%s, files=%s" % [back, DirAccess.get_files_at(path.get_base_dir())])
	assert_true(back, "REPRODUCES (low): the erased world is still offered")
	GameState.new_game()
	assert_true(SaveManager.load_game(), "and Continue loads it")
	assert_eq(GameState.get_currency("cubes").to_float(), 4242.0)
	gut.p("case warnings: %d" % _accept_case_warnings())


## 5. Cloud copies of one slot under two spellings ("r_p1_slot_0.save", "r_p1_Slot_0.save"):
## both map to the same local file on a folding disk. The newest must win, never the order.
func test_cloud_spellings_of_one_slot_on_a_folding_disk(c: Array = use_parameters([[false], [true]])) -> void:
	if not _need_folding():
		return
	var fake := FakeCloud.new()
	var cloud := SteamCloud.new(fake)
	var dir := _scratch.path_join("p1")
	DirAccess.make_dir_recursive_absolute(dir)
	var older := _bytes(1000.0, "old")
	var newer := _bytes(3000.0, "new")
	if c[0]:
		fake.files["r_p1_Slot_0.save"] = older
		fake.files["r_p1_slot_0.save"] = newer
	else:
		fake.files["r_p1_slot_0.save"] = newer
		fake.files["r_p1_Slot_0.save"] = older
	var local := dir.path_join("slot_0.save")
	assert_true(SaveManager.write_dict(local, {"version": 1, "saved_unix": 2000.0, "m": "local"}))
	var res := cloud.sync_dir(dir, "r_p1_")
	var got := str(SaveManager.read_dict(local).get("m"))
	gut.p("order %s -> %s, local now %s, cloud lower=%s upper=%s" % ["upper first" if c[0] else "lower first", res, got,
		SteamCloud.saved_unix_of_bytes(fake.files["r_p1_slot_0.save"]), SteamCloud.saved_unix_of_bytes(fake.files["r_p1_Slot_0.save"])])
	gut.p("case warnings: %d" % _accept_case_warnings())
	assert_eq(got, "new", "the newest copy of the slot is on disk")
	assert_almost_eq(SteamCloud.saved_unix_of_bytes(fake.files["r_p1_slot_0.save"]), 3000.0, 0.01, "the real cloud name keeps the newest copy")
	fake.free()


## 6. A local case variant on a case-sensitive disk (Linux) is uploaded under its own cloud
## name; a folding cloud namespace would then take it as the real slot.
func test_local_case_variant_upload(c: Array = use_parameters([[false], [true]])) -> void:
	if _folding():
		pending("only meaningful on a case-sensitive disk")
		return
	var fake := FakeCloud.new()
	fake.fold = c[0]
	var cloud := SteamCloud.new(fake)
	var dir := _scratch.path_join("p1")
	DirAccess.make_dir_recursive_absolute(dir)
	fake.files["r_p1_slot_0.save"] = _bytes(3000.0, "current")
	assert_true(SaveManager.write_dict(dir.path_join("slot_0.save"), {"version": 1, "saved_unix": 3000.0, "m": "current"}))
	assert_true(SaveManager.write_dict(dir.path_join("Slot_0.save"), {"version": 1, "saved_unix": 4000.0, "m": "stray copy"}))
	var res := cloud.sync_dir(dir, "r_p1_")
	gut.p("fold=%s -> %s cloud=%s" % [c[0], res, fake.files.keys()])
	var real_cloud := str(_dict(fake.files[fake._k("r_p1_slot_0.save")]).get("m"))
	if c[0]:
		assert_eq(real_cloud, "stray copy", "REPRODUCES (folding cloud, assumption): the stray copy replaced the slot in the cloud")
	else:
		assert_eq(real_cloud, "current")
		assert_true(fake.files.has("r_p1_Slot_0.save"), "the stray copy is uploaded under its own name")
	fake.free()


func _bytes(saved: float, m: String) -> PackedByteArray:
	var p := _scratch.path_join("_b.save")
	assert_true(SaveManager.write_dict(p, {"version": 1, "saved_unix": saved, "m": m}))
	var b := FileAccess.get_file_as_bytes(p)
	for ext: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(p + ext)
	return b


func _dict(b: PackedByteArray) -> Dictionary:
	var p := _scratch.path_join("_d.save")
	FileAccess.open(p, FileAccess.WRITE).store_buffer(b)
	var d := SaveManager.read_dict(p)
	DirAccess.remove_absolute(p)
	return d
