extends GutTest
## O121 (docs/opus/O121.md): can the files on disk tell a deliberate deletion from a
## sync or outside loss? Every history below is produced by the real production calls
## (ProfilePicker.start_new_game, SaveManager.delete_profile / delete_save, CradleMode
## reset steps, SteamCloud.sync_dir) or, for outside losses, by removing / replacing
## files in a folder those calls wrote. The end state of each history is reduced to an
## evidence signature: what the game can observe without any new record (file names and
## readability, the profile's world list, freshness, Parts receipt, last_unix, and the
## order of the saved_unix stamps inside the files; mtimes are ignored because a sync
## download rewrites them and they have 1 s resolution). Histories with equal
## signatures are indistinguishable.
## Set O121_OUT=/path.json to dump every history's signature and game view.

const KEY := "campaign_parts"
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const CloudFake := preload("res://tools/opus/o121/cloud_fake.gd")

## The classification this report asserts. Each group is one equivalence class of
## end states that contains a deliberate deletion and at least one outside loss.
const INDISTINGUISHABLE := [
	["D1_delete_profile_two_worlds", "D1_delete_profile_one_world", "L6_all_files_lost_two_worlds", "L11_all_files_lost_one_world"],
	["D4_delete_save_ochre_api", "L3_ochre_main_and_backup_lost"],
	["D2_new_game_unsaved", "D5_new_game_on_empty_profile", "L15_reset_profile_restored_over_lost_slots"],
]
## With the O121 deletion record (docs/opus/O121.md, validated in a disposable copy)
## only this class still mixes: a New Game on a profile that had no files, and a fresh
## profile whose world files were lost before its first save. Neither holds a checkpoint.
const INDISTINGUISHABLE_WITH_RECORD := [
	["D5_new_game_on_empty_profile", "L15_reset_profile_restored_over_lost_slots"],
]
## Outside losses whose signature no deliberate path on this SHA produces.
const ONLY_LOSS := ["L1_ochre_main_lost_backup_left", "L2_verdance_main_lost_backup_left", "L4_profile_main_lost_backup_left",
	"L5_profile_both_copies_lost", "L8_profile_rolled_back_to_one_world", "L10_one_world_main_lost_backup_left",
	"L13_profile_main_zeroed", "L14_ochre_main_garbage", "L16_tmp_lost_after_cut_between_renames"]

## True when SaveManager has the proposed deletion record (never on the base SHA).
var _tomb: bool = (SaveManager.get_script() as Script).get_script_constant_map().has("ERASED_FILE")
var _state: Dictionary
var _previous: Array
var _runs: Dictionary = {}  # history -> {sig, game, files}
static var _all: Dictionary = {}


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	_fresh_dev_dir()


func _fresh_dev_dir() -> void:
	SaveManager.dev_dir = "test_opus_121_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_use(1)


func after_each() -> void:
	SaveManager.finish_write()
	_wipe_root()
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


func after_all() -> void:
	var out := OS.get_environment("O121_OUT")
	if out != "" and not _all.is_empty():
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(_all, "  ", true))


func _wipe_root() -> void:
	var root := SaveManager.root_dir()
	for n: int in [1, 2, 3]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	var flat := SaveManager.old_flat_root()
	for n: int in [1, 2, 3]:
		DirAccess.remove_absolute(flat.path_join("p%d" % n))
	DirAccess.remove_absolute(flat)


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


# --- Histories --------------------------------------------------------------------------

## Snapshot of the current profile folder: name -> bytes.
func _snap() -> Dictionary:
	var out := {}
	var dir := SaveManager.save_dir()
	for nm: String in DirAccess.get_files_at(dir):
		out[nm] = FileAccess.get_file_as_bytes(dir.path_join(nm))
	return out


func _put(snap: Dictionary) -> void:
	var dir := SaveManager.save_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	for nm: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(nm))
	for nm: String in snap:
		FileAccess.open(dir.path_join(nm), FileAccess.WRITE).store_buffer(snap[nm])


## Verdance (pad saves) -> Ochre (arrival, pad saves) -> Verdance (arrival, one more save):
## two worlds, every file with a distinct main and backup. Returns {"one": snapshot after
## the Verdance saves (before any departure), "two": final snapshot}.
func _campaign() -> Dictionary:
	GameState.add_currency("parts", BigNum.from_float(37.25))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	var one := _snap()
	assert_true(Homeward.travel_to_planet(1, null))
	assert_true(SaveManager.save_game(false))
	GameState.add_currency("cubes", BigNum.from_float(12.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	return {"one": one, "two": _snap()}


func _rm(names: Array) -> void:
	for nm: String in names:
		DirAccess.remove_absolute(SaveManager.save_dir().path_join(nm))


## Every history ends with its files in profile 1's folder. Returns the end states.
func _histories() -> Dictionary:
	var c := _campaign()
	var one: Dictionary = c["one"]
	var two: Dictionary = c["two"]
	var ends := {}
	var record := func(name: String) -> void:
		ends[name] = _observe()

	# Deliberate deletions (production calls only).
	_put(two)
	_relaunch()
	SaveManager.delete_profile(1)  # what ProfilePicker._delete calls ...
	CradleMode.reload_for_profile()  # ... then this for the current profile
	record.call("D1_delete_profile_two_worlds")
	_put(one)
	_relaunch()
	SaveManager.delete_profile(1)
	CradleMode.reload_for_profile()
	record.call("D1_delete_profile_one_world")
	_put(two)
	_relaunch()
	assert_true(ProfilePicker.start_new_game())  # title New Game over a two-world profile
	record.call("D2_new_game_unsaved")
	assert_true(SaveManager.save_game(false))
	record.call("D2b_new_game_saved_once")
	assert_true(SaveManager.save_game(false))
	record.call("D2c_new_game_saved_twice")
	_put({})
	_relaunch()
	assert_true(ProfilePicker.start_new_game())  # New Game on a profile that never had files
	record.call("D5_new_game_on_empty_profile")
	# reset_all cut by a crash: its first profile write landed, nothing else.
	_put(two)
	_relaunch()
	var old_worlds := CradleMode.worlds().duplicate(true)
	var fresh := CradleMode._fresh_profile()
	fresh["saved_unix"] = Time.get_unix_time_from_system()
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), fresh))
	record.call("D3_reset_cut_before_slot_cleanup")
	# ... and cut after the slot cleanup (reset_all walks the old profile's worlds),
	# before its last two profile writes.
	for w: Dictionary in old_worlds:
		SaveManager.delete_save(int(w["slot"]))
	record.call("D3b_reset_cut_after_slot_cleanup")
	# The only other deletion primitive, with no player path on this SHA.
	_put(two)
	_relaunch()
	SaveManager.delete_save(1)
	record.call("D4_delete_save_ochre_api")

	# Outside losses: a sync client, a user or a restore removes or replaces files.
	var losses := {
		"L1_ochre_main_lost_backup_left": ["slot_1.save"],
		"L2_verdance_main_lost_backup_left": ["slot_0.save"],
		"L3_ochre_main_and_backup_lost": ["slot_1.save", "slot_1.save.bak"],
		"L4_profile_main_lost_backup_left": ["profile.save"],
		"L5_profile_both_copies_lost": ["profile.save", "profile.save.bak"],
		"L6_all_files_lost_two_worlds": two.keys(),
		"L7_cloud_restore_mains_only": two.keys().filter(func(n: String) -> bool: return not n.ends_with(".save")),
	}
	for name: String in losses:
		_put(two)
		_rm(losses[name])
		record.call(name)
	# A sync or backup tool puts the older one-world profile back over the newer one.
	_put(two)
	_rm(["profile.save", "profile.save.bak"])
	for nm: String in one:
		if nm.begins_with("profile"):
			FileAccess.open(SaveManager.save_dir().path_join(nm), FileAccess.WRITE).store_buffer(one[nm])
	record.call("L8_profile_rolled_back_to_one_world")
	# The whole folder restored from an older copy (before the first departure).
	_put(one)
	record.call("L9_folder_rolled_back_to_one_world")
	_put(one)
	_rm(["slot_0.save"])
	record.call("L10_one_world_main_lost_backup_left")
	_put(one)
	_rm(one.keys())
	record.call("L11_all_files_lost_one_world")
	# Damage kinds from O012.
	_put(two)
	FileAccess.open(SaveManager.save_dir().path_join("profile.save"), FileAccess.WRITE)
	record.call("L13_profile_main_zeroed")
	_put(two)
	FileAccess.open(SaveManager.save_dir().path_join("slot_1.save"), FileAccess.WRITE).store_buffer(PackedByteArray([71, 67, 80, 70, 1, 2, 3, 4]))
	record.call("L14_ochre_main_garbage")
	# The two reads of the damaged file in _observe (Godot reports a bad block table).
	assert_engine_error("ERR_FILE_CORRUPT")
	assert_engine_error("ERR_FILE_CORRUPT")
	# A cloud client brings back profile.save only (the folder lost every world file
	# after a New Game wrote its fresh profile): the sync restores the newest profile.
	_put(two)
	_relaunch()
	assert_true(ProfilePicker.start_new_game())
	var reset_profile := _snap()
	_put(two)
	_rm(["slot_0.save", "slot_0.save.bak", "slot_1.save", "slot_1.save.bak", "profile.save", "profile.save.bak"])
	for nm: String in ["profile.save", "profile.save.bak"]:
		FileAccess.open(SaveManager.save_dir().path_join(nm), FileAccess.WRITE).store_buffer(reset_profile[nm])
	record.call("L15_reset_profile_restored_over_lost_slots")
	# A save cut between write_dict's two renames (main already rotated to .bak, the
	# finished .tmp not yet renamed), then the .tmp removed by a cleaner or a sync.
	_put(two)
	var p := SaveManager.slot_path(1)
	DirAccess.remove_absolute(p + SaveManager.BACKUP_EXT)
	assert_eq(DirAccess.rename_absolute(p, p + SaveManager.BACKUP_EXT), OK)
	record.call("L16_tmp_lost_after_cut_between_renames")
	return ends


# --- Evidence ---------------------------------------------------------------------------

func _copy_state(path: String, world: bool) -> String:
	if not FileAccess.file_exists(path):
		return "-"
	var d := SaveManager.read_dict(path)
	if d.is_empty() or (world and not SaveManager.well_formed(d)) or (not world and not d.get("worlds") is Array):
		return "bad"
	return "ok"


## A profile copy reduced to what it says about the campaign (no absolute numbers).
func _profile_kind(d: Dictionary) -> Dictionary:
	if d.is_empty() or not d.get("worlds") is Array:
		return {}
	var ws: Array = d["worlds"]
	var left := 0
	for w: Variant in ws:
		if w is Dictionary and (w as Dictionary).has("last_unix"):
			left += 1
	var fresh: bool = ws.size() == 1 and left == 0 and not d.has(KEY)
	return {"worlds": ws.size(), "left": left, "receipt": d.has(KEY), "fresh": fresh,
		"first_slot_zero": ws.size() > 0 and int((ws[0] as Dictionary).get("slot", -1)) == 0}


func _slot_copies(dir: String, s: int) -> String:
	var p := dir.path_join("slot_%d.save" % s)
	return "%s/%s/%s" % [_copy_state(p, true), _copy_state(p + ".tmp", true), _copy_state(p + SaveManager.BACKUP_EXT, true)]


## The evidence signature of profile 1's folder plus the game's own reading of it.
func _observe() -> Dictionary:
	SaveManager.finish_write()
	var dir := SaveManager.profile_dir(1)
	var names: Array = Array(DirAccess.get_files_at(dir)) if DirAccess.dir_exists_absolute(dir) else []
	names.sort()
	var pp := dir.path_join(CradleMode.PROFILE_FILE)
	var main := SaveManager.read_dict(pp)
	var bak := SaveManager.read_dict(pp + SaveManager.BACKUP_EXT)
	var listed: Array = []
	var listed_slots: Array = []
	var ref: Dictionary = main if not main.is_empty() and main.get("worlds") is Array else {}
	var prof_unix := float(ref.get("saved_unix", 0.0))
	for w: Variant in ref.get("worlds", []):
		var s := int((w as Dictionary).get("slot", -1))
		listed_slots.append(s)
		var cp := _slot_copies(dir, s)
		var order := "none"
		var d := SaveManager.read_dict(dir.path_join("slot_%d.save" % s))
		if not d.is_empty():
			order = "slot_newer" if float(d.get("saved_unix", 0.0)) > prof_unix else "profile_newer"
		listed.append("%s %s" % [cp, order])
	var unlisted: Array = []
	for nm: String in names:
		if nm.begins_with("slot_"):
			var s := int(nm.trim_prefix("slot_").get_slice(".", 0))
			if s not in listed_slots and s not in unlisted:
				unlisted.append(s)
	var orphans: Array = []
	for s: int in unlisted:
		var d := SaveManager.read_dict(dir.path_join("slot_%d.save" % s))
		if d.is_empty():
			d = SaveManager.read_dict(dir.path_join("slot_%d.save.bak" % s))
		var order := "unreadable"
		if not d.is_empty():
			order = "orphan_newer" if float(d.get("saved_unix", 0.0)) > prof_unix else "orphan_older"
		orphans.append("%s %s" % [_slot_copies(dir, s), order])
	orphans.sort()
	# A deletion record (none exists on the base SHA; the O121 proposal writes erased.save).
	var record: Variant = SaveManager.read_dict(dir.path_join("erased.save")).get("erased")
	var erased: Array = []
	if record is Dictionary:
		for nm: String in record:
			var s := int(nm.trim_prefix("slot_").get_slice(".", 0)) if nm.begins_with("slot_") else -1
			erased.append("profile" if nm == CradleMode.PROFILE_FILE else ("listed" if s in listed_slots else "unlisted"))
	erased.sort()
	var sig := {
		"erased": erased,
		"dir": DirAccess.dir_exists_absolute(dir),
		"profile": "%s/%s/%s" % [_copy_state(pp, false), _copy_state(pp + ".tmp", false), _copy_state(pp + SaveManager.BACKUP_EXT, false)],
		"main": _profile_kind(main),
		"backup": _profile_kind(bak),
		"listed": listed,
		"orphans": orphans,
	}
	# The game's reading: a fresh launch's title card and Continue, read-only.
	_relaunch()
	var card := ProfileSlots.summary(1)
	var cont := CradleMode.read_continue_save()
	var game := {"empty_card": bool(card.get("empty", false)), "unreadable_card": bool(card.get("unreadable", false)),
		"worlds": CradleMode.worlds().size(), "continue": not cont.is_empty(),
		"continue_slot": SaveManager.slot if not cont.is_empty() else -1}
	return {"sig": sig, "key": JSON.stringify(sig, "", true), "game": game, "files": names}


static func _classes(ends: Dictionary) -> Dictionary:
	var by: Dictionary = {}
	for name: String in ends:
		var k: String = ends[name]["key"]
		if not by.has(k):
			by[k] = []
		by[k].append(name)
	return by


# --- Tests ------------------------------------------------------------------------------

func test_deliberate_and_lost_end_states_fall_into_the_reported_classes() -> void:
	var ends := _histories()
	_all["histories"] = ends
	var classes := _classes(ends)
	var mixed: Array = []
	for k: String in classes:
		var names: Array = classes[k]
		names.sort()
		_all.get_or_add("classes", []).append(names)
		var has_d := names.any(func(n: String) -> bool: return n.begins_with("D"))
		var has_l := names.any(func(n: String) -> bool: return n.begins_with("L"))
		if has_d and has_l:
			mixed.append(names)
	var groups: Array = INDISTINGUISHABLE_WITH_RECORD if _tomb else INDISTINGUISHABLE
	for group: Array in groups:
		var key: String = ends[group[0]]["key"]
		for n: String in group:
			assert_eq(ends[n]["key"], key, "%s has the same evidence as %s" % [n, group[0]])
	if _tomb:
		for pair: Array in [["D1_delete_profile_two_worlds", "L6_all_files_lost_two_worlds"],
				["D4_delete_save_ochre_api", "L3_ochre_main_and_backup_lost"], ["D2_new_game_unsaved", "L15_reset_profile_restored_over_lost_slots"]]:
			assert_ne(ends[pair[0]]["key"], ends[pair[1]]["key"], "the record separates %s from %s" % pair)
			assert_eq(ends[pair[0]]["game"], ends[pair[1]]["game"], "and the game still reads both alike (nothing imported)")
	# Exactly these groups mix a deliberate deletion with an outside loss.
	var expected: Array = []
	for g: Array in groups:
		var s := g.duplicate()
		s.sort()
		expected.append(s)
	for m: Array in mixed:
		assert_true(m in expected, "unexpected deliberate/loss class: %s" % [m])
	assert_eq(mixed.size(), expected.size(), "mixed classes: %s" % [mixed])
	for n: String in ONLY_LOSS:
		var mates: Array = classes[ends[n]["key"]]
		assert_false(mates.any(func(m: String) -> bool: return m.begins_with("D")), "%s shares evidence with a deliberate path: %s" % [n, mates])
	# No deliberate path leaves a lone backup, a lone .tmp or an unreadable file.
	for n: String in ends:
		if n.begins_with("D"):
			for part: String in ends[n]["sig"]["listed"] + ends[n]["sig"]["orphans"]:
				assert_false(part.begins_with("-/-/ok") or part.begins_with("bad"), "%s leaves %s" % [n, part])
			assert_false(ends[n]["sig"]["profile"] in ["-/-/ok", "bad/-/ok"], "%s leaves a lone profile backup" % n)


func test_the_game_treats_a_lost_world_exactly_like_a_deleted_one() -> void:
	# The files tell L1 (Ochre's main lost, its .bak intact) from D4 (Ochre deleted),
	# but the game reads both the same way: Ochre has no checkpoint (Codex: keep it so,
	# lone world backups stay inactive). Same for the whole profile: delete vs lost.
	var ends := _histories()
	assert_ne(ends["L1_ochre_main_lost_backup_left"]["key"], ends["D4_delete_save_ochre_api"]["key"])
	assert_eq(ends["L1_ochre_main_lost_backup_left"]["game"], ends["D4_delete_save_ochre_api"]["game"])
	assert_ne(ends["L10_one_world_main_lost_backup_left"]["key"], ends["D2_new_game_unsaved"]["key"])
	assert_true(ends["D1_delete_profile_two_worlds"]["game"]["empty_card"])
	assert_true(ends["L6_all_files_lost_two_worlds"]["game"]["empty_card"])
	assert_false(ends["L10_one_world_main_lost_backup_left"]["game"]["continue"], "a lone Verdance backup is not offered")


## Two computers, one cloud (SteamCloud remote_storage, the project default). Computer
## A is this test's save root, B a second root that synced the same profile earlier.
func _two_computers(fake: Object) -> Dictionary:
	var pfx := SteamCloud.profile_prefix(1, true)
	_campaign()
	var a := SaveManager.dev_dir
	SteamService.attach(fake, false)
	assert_not_null(SteamService.cloud, "remote_storage cloud mode")
	var cloud: SteamCloud = SteamService.cloud
	cloud.sync_dir(SaveManager.profile_dir(1), pfx)
	var uploaded := Array(cloud.list()).filter(func(n: String) -> bool: return n.begins_with(pfx))
	uploaded.sort()
	assert_eq(uploaded, [pfx + "profile.save", pfx + "slot_0.save", pfx + "slot_1.save"], "only main files reach the cloud")
	_on(a + "_b")
	cloud.sync_dir(SaveManager.profile_dir(1), pfx)
	var b_files := Array(DirAccess.get_files_at(SaveManager.profile_dir(1)))
	b_files.sort()
	assert_eq(b_files, ["profile.save", "slot_0.save", "slot_1.save"])
	_on(a)
	return {"a": a, "b": a + "_b", "pfx": pfx, "cloud": cloud}


func _on(dev: String) -> void:
	SaveManager.dev_dir = dev
	SaveManager.set_profile(1)


func _close(c: Dictionary, fake: Object) -> void:
	SteamService.detach()
	_on(c["b"])
	_wipe_root()
	_on(c["a"])
	fake.free()


func _sync(c: Dictionary, dev: String) -> Dictionary:
	_on(dev)
	return (c["cloud"] as SteamCloud).sync_dir(SaveManager.profile_dir(1), c["pfx"])


## A deletes the profile with the real delete path (its cloud copies go too). B still
## has the files: on base its next sync cannot tell this from files the cloud never had
## and uploads them, and A's next sync downloads them: the deleted profile is back.
func test_a_profile_deleted_on_one_computer_and_the_other_computers_sync() -> void:
	var fake: Object = CloudFake.new()
	var c := _two_computers(fake)
	var pfx: String = c["pfx"]
	OS.delay_msec(700)  # SteamCloud.pick_newer treats stamps within 0.5 s as a tie
	SaveManager.delete_profile(1)  # ProfilePicker._delete's call
	assert_eq(Array(fake.files.keys()).filter(func(n: String) -> bool: return n.begins_with(pfx) and n != pfx + "erased.save"), [])
	var res_b := _sync(c, c["b"])
	var res_a := _sync(c, c["a"])
	_all["profile_delete_sync"] = {"b": res_b, "a": res_a}
	_relaunch()
	if not _tomb:
		assert_eq(res_b.get("profile.save"), "local", "B cannot tell a deletion from a file the cloud never had")
		assert_eq(res_a.get("profile.save"), "cloud")
		assert_eq(res_a.get("slot_1.save"), "cloud")
		assert_eq(CradleMode.worlds().size(), 2, "the deleted two-world profile is back on A")
		assert_false(CradleMode.read_continue_save().is_empty())
	else:
		assert_false(res_b.has("profile.save"), "B neither uploads nor keeps playing the erased profile")
		assert_false(res_a.has("profile.save"))
		assert_true(ProfileSlots.summary(1)["empty"], "A stays deleted")
		_on(c["b"])
		assert_true(FileAccess.file_exists(SaveManager.save_dir().path_join("slot_1.save.erased")), "B keeps its copy aside, inactive")
		_relaunch()
		assert_true(ProfileSlots.summary(1)["empty"], "B shows the profile deleted too")
		_on(c["a"])
	_close(c, fake)


## A takes New Game (the real title path) and quits before the first save: reset_all
## deletes the old worlds' cloud copies and uploads the fresh profile. On base B's sync
## downloads the fresh profile but uploads its old world files, and A's next sync brings
## them down: the fresh profile's Continue resumes the ERASED campaign's Verdance.
func test_a_new_game_on_one_computer_and_the_other_computers_sync() -> void:
	var fake: Object = CloudFake.new()
	var c := _two_computers(fake)
	var pfx: String = c["pfx"]
	var old_parts := GameState.get_currency("parts").to_float()
	var old_created := GameState.created_unix
	_relaunch()
	OS.delay_msec(700)
	assert_true(ProfilePicker.start_new_game("Second run"))
	var left := Array(fake.files.keys()).filter(func(n: String) -> bool: return n.begins_with(pfx) and n != pfx + "erased.save")
	assert_eq(left, [pfx + "profile.save"], "the reset removed the old worlds from the cloud")
	var res_b := _sync(c, c["b"])
	var res_a := _sync(c, c["a"])
	assert_eq(res_b.get("profile.save"), "cloud")
	_relaunch()
	assert_eq(CradleMode.profile.get("name"), "Second run")
	assert_eq(CradleMode.worlds().size(), 1)
	var cont := CradleMode.read_continue_save()
	_all["new_game_sync"] = {"b": res_b, "a": res_a, "continue": not cont.is_empty()}
	if not _tomb:
		assert_eq(res_b.get("slot_0.save"), "local", "B re-uploads the erased Verdance")
		assert_eq(res_a.get("slot_0.save"), "cloud")
		assert_false(cont.is_empty(), "the new game offers Continue")
		assert_true(SaveManager.load_game())
		assert_eq(GameState.created_unix, old_created, "Continue resumes the erased campaign's Verdance")
		assert_almost_eq(GameState.get_currency("parts").to_float(), old_parts, 0.00001, "with the erased campaign's Parts")
		_all["new_game_sync"]["parts"] = GameState.get_currency("parts").to_float()
	else:
		assert_false(res_b.has("slot_0.save"))
		assert_false(res_a.has("slot_0.save"))
		assert_true(cont.is_empty(), "the new game starts fresh")
		_on(c["b"])
		_relaunch()
		assert_true(CradleMode.read_continue_save().is_empty(), "on B too")
		_on(c["a"])
	_close(c, fake)


## The other computer's inputs after a deletion elsewhere and after a cloud loss.
func test_a_cloud_loss_and_a_deletion_elsewhere_give_the_other_computer_the_same_inputs() -> void:
	var fake: Object = CloudFake.new()
	var c := _two_computers(fake)
	OS.delay_msec(700)
	var kept: Dictionary = fake.files.duplicate()
	fake.files.clear()  # the cloud lost every copy
	var res_loss := _sync(c, c["b"])
	fake.files = kept.duplicate()
	_on(c["a"])
	SaveManager.delete_profile(1)
	var res_delete := _sync(c, c["b"])
	_all["loss_vs_delete_sync"] = {"loss": res_loss, "delete": res_delete}
	assert_eq(res_loss, {"profile.save": "local", "slot_0.save": "local", "slot_1.save": "local"})
	if not _tomb:
		assert_eq(res_delete, res_loss, "indistinguishable to the other computer")
	else:
		assert_ne(res_delete, res_loss)
		assert_false(res_delete.has("profile.save"))
	_close(c, fake)
