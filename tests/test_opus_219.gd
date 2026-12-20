extends GutTest
## O219 (docs/opus/O219.md): profile migration from a legacy folder that refuses renames
## (read-only, or one file held), and from a copy that left partial destination files.
## Needs tools/opus/o219/denyfs.so preloaded (DENYFS_ROOT = the run's XDG_DATA_HOME,
## DENYFS_RULES = a rules file this test rewrites); without it the denial rows are pending.
## Real production calls: SaveManager.migrate_to_profiles / import_flat_tree, then a fresh start's
## reads: ProfileSlots.summary, CradleMode.reload_for_profile / read_continue_save /
## switch_world, SaveManager.load_game / has_save. The legacy files are bytes of a real
## Verdance -> Ochre campaign (SaveManager.save_game, Homeward.travel_to_planet); placing them
## in the old layouts and the refusals are the fixture.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const FILES := ["profile.save", "slot_0.save", "slot_1.save"]

var _state: Dictionary
var _previous: Array
var _gen: int = 0
var _legacy: Dictionary = {}
var _ochre_cubes: float = -1.0
const COLD := "user://o219_cold"
## Set true in a copy with tools/opus/o219/migration_completes.diff applied.
const FIXED := false


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_219_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_rules([])


func _rmtree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d: String in DirAccess.get_directories_at(dir):
		_rmtree(dir.path_join(d))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func after_each() -> void:
	_rules([])
	SaveManager.finish_write()
	_rmtree(SaveManager.root_dir())
	_rmtree(SaveManager.old_flat_root())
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


func _shim() -> bool:
	return OS.get_environment("DENYFS_RULES") != "" and OS.get_environment("LD_PRELOAD").contains("denyfs")


func _rules(lines: Array) -> void:
	var p := OS.get_environment("DENYFS_RULES")
	if p == "":
		return
	_gen += 1
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("gen %d\n%s\n" % [_gen, "\n".join(lines)])
	f.close()


func _activate(n: int) -> void:
	SaveManager.finish_write()
	SaveManager.set_profile(n)
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()


## The legacy campaign: profile 3 plays Verdance (37 Parts), flies to Ochre, earns 500 Cubes there.
## Its three files become the old layout's bytes; profile 3's folder is then removed.
func _build_legacy() -> void:
	_activate(3)
	GameState.add_currency("parts", BigNum.from_float(37.0))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	GameState.add_currency("cubes", BigNum.from_float(500.0))
	_ochre_cubes = GameState.get_currency("cubes").to_float()
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	var dir := SaveManager.profile_dir(3)
	for nm: String in FILES:
		_legacy[nm] = FileAccess.get_file_as_bytes(dir.path_join(nm))
	_rmtree(dir)
	SaveManager.set_profile(1)


func _put(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## What a fresh start offers for profile 1: the title card, Continue, and a flight to Ochre.
func _see() -> Dictionary:
	_activate(1)
	var card := ProfileSlots.summary(1)
	var out := {"card_worlds": int(card["worlds"]), "card_world": str(card["world"]), "card_empty": bool(card["empty"])}
	var saved := CradleMode.read_continue_save()
	out["continue"] = CradleMode.world_name() if not saved.is_empty() else "-"
	out["loads"] = not saved.is_empty() and SaveManager.load_game()
	# Ochre as the player reaches it (world picker / rocket): its own checkpoint, or a new Ochre.
	var ochre := -1
	for i: int in CradleMode.worlds().size():
		if str((CradleMode.worlds()[i] as Dictionary).get("name", "")) == "Ochre":
			ochre = i
	out["ochre_listed"] = ochre >= 0
	out["ochre_slot_file"] = ochre >= 0 and SaveManager.has_save(int((CradleMode.worlds()[ochre] as Dictionary).get("slot", -1)))
	out["ochre_cubes"] = -1.0
	if ochre >= 0 and CradleMode.current_index() != ochre:
		CradleMode.switch_world(ochre, null)
	if ochre >= 0:
		out["ochre_cubes"] = GameState.get_currency("cubes").to_float()
	return out


func _left_in(dir: String) -> Array:
	var out := []
	for nm: String in FILES:
		if FileAccess.file_exists(dir.path_join(nm)):
			out.append(nm)
	return out


## Pre-profile layout (files directly in the save root) -> SaveManager.migrate_to_profiles.
##   run1 = refusals during the first start; play = the player starts a new game in the empty
##   profile 1 before the next start; run2 = the next start with no refusal.
func test_migrate_to_profiles(c: Array = use_parameters([
		["clean", [], false],
		["root_read_only", ["rename_src .save -1"], false],
		["root_read_only", ["rename_src .save -1"], true],
		["one_file_held", ["rename_src /slot_1.save -1"], false],
		["one_file_held", ["rename_src /slot_1.save -1"], true],
		["profile_held", ["rename_src /profile.save -1"], false],
		["profile_held", ["rename_src /profile.save -1"], true],
		["dest_has_tmp_junk", [], false]])) -> void:
	if not (c[1] as Array).is_empty() and not _shim():
		pending("needs tools/opus/o219/denyfs.so")
		return
	_build_legacy()
	var root := SaveManager.root_dir()
	for nm: String in FILES:
		_put(root.path_join(nm), _legacy[nm])
	if c[0] == "dest_has_tmp_junk":
		_put(SaveManager.profile_dir(1).path_join("profile.save.tmp"), "cut".to_utf8_buffer())
	_rules(c[1])
	var moved1 := SaveManager.migrate_to_profiles(root)
	_rules([])
	var after1 := _see()
	if c[2]:  # the player plays from what the title offers (Continue, or a new game in an empty profile)
		_activate(1)
		CradleMode.read_continue_save()
		SaveManager.load_game()
		GameState.add_currency("cubes", BigNum.from_float(1.0))
		assert_true(SaveManager.save_game(false))
		assert_true(CradleMode.save_profile())
	var moved2 := SaveManager.migrate_to_profiles(root)
	var after2 := _see()
	var row := "%-17s play=%s | run1 moved %d -> %s | run2 moved %d -> %s | left in root %s" % [c[0], c[2], moved1, after1, moved2, after2, _left_in(root)]
	gut.p(row)
	for nm: String in _left_in(root):
		assert_eq(FileAccess.get_file_as_bytes(root.path_join(nm)), _legacy[nm], "legacy %s unchanged" % nm)
	# Whole = Ochre is listed, has its own checkpoint and the Cubes earned there (Continue may
	# open Verdance when the player played there in between).
	var whole: bool = after2["ochre_listed"] and after2["ochre_slot_file"] and is_equal_approx(float(after2["ochre_cubes"]), _ochre_cubes)
	var expect_whole: bool = c[0] in ["clean", "dest_has_tmp_junk"] or (c[0] == "root_read_only" and not c[2]) \
		or (FIXED and (c[0] == "one_file_held" or (c[0] == "profile_held" and not c[2])))
	assert_eq(whole, expect_whole, ("the old campaign arrives whole after the next start" if expect_whole
		else "REPRODUCES: the old campaign never arrives whole (%s)" % c[0]))


## Flat-game tree (old_flat_root/p1) -> SaveManager.import_flat_tree (copies, writes flat_import.done).
##   enospc_slot1: the copy of slot_1.save is cut by a full disk (fclose reports ENOSPC);
##   partial_dest: an earlier import stopped after copying profile.save (no marker yet).
func test_import_flat_tree(c: Array = use_parameters([
		["clean", []], ["enospc_slot1", ["write_close /p1/slot_1.save 1 ENOSPC"]], ["partial_dest", []]])) -> void:
	if not (c[1] as Array).is_empty() and not _shim():
		pending("needs tools/opus/o219/denyfs.so")
		return
	_build_legacy()
	var src := SaveManager.old_flat_root()
	var dst := SaveManager.root_dir()
	for nm: String in FILES:
		_put(src.path_join("p1").path_join(nm), _legacy[nm])
	if c[0] == "partial_dest":
		_put(dst.path_join("p1").path_join("profile.save"), _legacy["profile.save"])
	_rules(c[1])
	var n1 := SaveManager.import_flat_tree(src, dst)
	_rules([])
	# Judge the copies by their bytes on disk: in the writing process Godot 4.7.2 can read a cut
	# ZSTD file back whole from a reused buffer (O125 engine note), so _see() alone can mislead.
	var cut := []
	for nm: String in FILES:
		var b := FileAccess.get_file_as_bytes(dst.path_join("p1").path_join(nm))
		if not b.is_empty() and (b != _legacy[nm] or not SteamCloud.complete_save(b)):
			cut.append("%s %d/%d bytes" % [nm, b.size(), (_legacy[nm] as PackedByteArray).size()])
	gut.p("%s: destination files not whole after run 1: %s" % [c[0], cut])
	if c[0] == "enospc_slot1" and OS.get_environment("O219_COLD") != "":
		# Keep the imported tree for test_cold_start_after_a_cut_import (a second process).
		_rmtree(COLD)
		DirAccess.make_dir_recursive_absolute(COLD.path_join("p1"))
		for nm: String in DirAccess.get_files_at(dst.path_join("p1")):
			DirAccess.copy_absolute(dst.path_join("p1").path_join(nm), COLD.path_join("p1").path_join(nm))
		FileAccess.open(COLD.path_join("cubes.txt"), FileAccess.WRITE).store_string(str(_ochre_cubes))
	var after1 := _see()
	var n2 := SaveManager.import_flat_tree(src, dst)
	var after2 := _see()
	gut.p("%-13s | run1 copied %d -> %s | run2 copied %d -> %s | marker %s" % [c[0], n1, after1, n2, after2,
		FileAccess.file_exists(dst.path_join(SaveManager.FLAT_IMPORT_MARKER))])
	for nm: String in FILES:
		assert_eq(FileAccess.get_file_as_bytes(src.path_join("p1").path_join(nm)), _legacy[nm], "flat %s never changed" % nm)
	var whole: bool = after2["continue"] == "Ochre" and after2["ochre_slot_file"] and is_equal_approx(float(after2["ochre_cubes"]), _ochre_cubes)
	var expect_whole: bool = c[0] in ["clean", "enospc_slot1"]  # enospc: whole only in this process, see the cold test
	if c[0] == "enospc_slot1" and FIXED:
		assert_eq(cut, [], "the cut copy was removed and imported again on the next start")
		assert_push_error("did not copy whole")
	elif c[0] == "enospc_slot1":
		assert_eq(cut.size(), 1, "REPRODUCES: slot_1.save imported cut, marker written: never copied again")
		assert_true(FileAccess.file_exists(dst.path_join(SaveManager.FLAT_IMPORT_MARKER)))
	assert_eq(whole, expect_whole, ("the flat campaign arrives whole" if expect_whole
		else "REPRODUCES: the flat campaign never arrives whole (%s)" % c[0]))


## Second process (O219_PHASE=cold): a cold start on the tree a cut import left (kept by the
## enospc_slot1 row when O219_COLD=1). What Continue and the Ochre flight give the player.
func test_cold_start_after_a_cut_import() -> void:
	if OS.get_environment("O219_PHASE") != "cold":
		pending("second process only: O219_PHASE=cold after a run with O219_COLD=1")
		return
	assert_true(DirAccess.dir_exists_absolute(COLD.path_join("p1")), "phase 1 kept the tree")
	var want := float(FileAccess.get_file_as_string(COLD.path_join("cubes.txt")))
	DirAccess.make_dir_recursive_absolute(SaveManager.profile_dir(1))
	for nm: String in DirAccess.get_files_at(COLD.path_join("p1")):
		DirAccess.copy_absolute(COLD.path_join("p1").path_join(nm), SaveManager.profile_dir(1).path_join(nm))
	var cold := SaveManager.read_world(SaveManager.profile_dir(1).path_join("slot_1.save"))
	gut.p("cold read of the cut slot_1.save: %s" % ("empty" if cold.is_empty() else "whole"))
	var seen := _see()
	gut.p("cold start: %s (Ochre had %.0f Cubes)" % [seen, want])
	assert_true(cold.is_empty(), "REPRODUCES: the cut copy does not read on a cold start")
	assert_false(is_equal_approx(float(seen["ochre_cubes"]), want), "REPRODUCES: the player's Ochre is gone (a new Ochre or none)")
	var n := 0
	for e: Variant in get_errors():  # Godot's decompressor / JSON parser on the cut file: expected here
		e.handled = true
		n += 1
	gut.p("engine errors from reading the cut file: %d" % n)
	_rmtree(COLD)
