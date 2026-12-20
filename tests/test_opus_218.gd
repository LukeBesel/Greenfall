extends GutTest
## O218 (docs/opus/O218.md): a rename denied after a save's bytes were written and read back.
## Needs tools/opus/o218/denyfs.so preloaded (DENYFS_ROOT = the run's XDG_DATA_HOME,
## DENYFS_RULES = a rules file this test rewrites); without it every test is pending.
## Real production calls: SaveManager.write_dict / read_save / read_world / save_game / load_game,
## CradleMode.save_profile / reload_for_profile, Homeward.travel_to_planet. The denial is the only fixture.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const P := 2
## Set true in a copy with tools/opus/o218/read_newer_profile_tmp.diff applied.
const FIXED := false

var _state: Dictionary
var _previous: Array
var _scratch: String
var _gen: int = 0


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_218_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_scratch = "user://o218_scratch_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_scratch)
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


func _shim() -> bool:
	if OS.get_environment("DENYFS_RULES") != "" and OS.get_environment("LD_PRELOAD").contains("denyfs"):
		return true
	pending("needs tools/opus/o218/denyfs.so: see docs/opus/O218.md")
	return false


## Replace the denial rules ("<op> <suffix> <count>" lines, see denyfs.c). [] = deny nothing.
func _rules(lines: Array) -> void:
	var p := OS.get_environment("DENYFS_RULES")
	if p == "":
		return
	_gen += 1
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("gen %d\n%s\n" % [_gen, "\n".join(lines)])
	f.close()


## Denial models of one write_dict call on <name> (main) after its .tmp was written and read back.
## The four mutations write_dict makes: remove .bak, rename main -> .bak, (fallback) remove main, rename .tmp -> main.
static func models(name: String) -> Dictionary:
	var m := "/" + name
	return {
		# POSIX-style: only the final rename is refused once
		"final_rename": ["rename_dst %s 1" % m],
		# the rotate main -> .bak is refused once (the fallback may still delete main)
		"rotate": ["rename_src %s 1" % m],
		# the backup slot is held: .bak cannot be removed or replaced
		"bak_held": ["unlink %s.bak 1" % m, "rename_dst %s.bak 1" % m],
		# main is held open by another program (Windows sharing lock, antivirus, sync client):
		# it cannot be renamed, deleted or replaced (Godot's Windows rename deletes the target first)
		"main_held": ["rename_src %s -1" % m, "unlink %s -1" % m, "rename_dst %s -1" % m],
		# the whole folder refuses renames and deletes (turned read-only after the .tmp was written)
		"folder_frozen": ["rename_src .save -1", "rename_dst .save -1", "rename_src .bak -1", "rename_dst .bak -1", "unlink .bak -1", "unlink .save -1", "unlink .tmp -1"],
	}


func _gen_of(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "-"
	return str(SaveManager.read_dict(path).get("m", "?"))


## 1. write_dict: generations A (backup), B (previous checkpoint), C (denied). Records where each
## generation ends up and what read_save / read_world / load_game's order would use.
func test_write_dict_under_each_denial(model: String = use_parameters(["final_rename", "rotate", "bak_held", "main_held", "folder_frozen"])) -> void:
	if not _shim():
		return
	var p := _scratch.path_join("x.save")
	for g: String in ["A", "B"]:
		assert_true(SaveManager.write_dict(p, {"version": 1, "saved_unix": 1.0, "m": g, "currencies": {}, "upgrades": {}, "stats": {}, "flags": {}}))
	_rules(models("x.save")[model])
	var ok := SaveManager.write_dict(p, {"version": 1, "saved_unix": 2.0, "m": "C", "currencies": {}, "upgrades": {}, "stats": {}, "flags": {}})
	_rules([])
	var files := {"main": _gen_of(p), "tmp": _gen_of(p + ".tmp"), "bak": _gen_of(p + ".bak")}
	var picked := str(SaveManager.read_save(p).get("m", "-"))
	var kept_b: bool = "B" in files.values()
	gut.p("%-13s ok=%s files=%s read_save=%s previous(B) kept=%s" % [model, ok, files, picked, kept_b])
	assert_true(picked in ["B", "C"], "the game reads the previous or the new checkpoint")
	if ok:
		assert_eq(picked, "C", "a reported success is what the game reads")
	else:
		assert_true(kept_b, "a failed write keeps the previous checkpoint")
	# The invariant this item asks about: B survives somewhere unless C committed with B as its backup.
	var preserved: bool = files["bak"] == "B" or files["main"] == "B" or files["tmp"] == "B"
	if model in ["rotate", "bak_held"]:
		assert_false(preserved, "REPRODUCES: the previous checkpoint is deleted (write_dict's remove(main) fallback)")
	else:
		assert_true(preserved, "previous checkpoint preserved")


## 2. A whole flight with profile.save held while Homeward.travel_to_planet writes the profile,
## then the game closes after `ochre_saves` arrival autosaves (the hold lasts `held` writes).
## Continue then re-flies to Ochre if it opened Verdance. Compare with the undenied reference.
func test_flight_with_the_profile_file_held(c: Array = use_parameters([
		["none", 0, 0], ["main_held", 1, 0], ["main_held", 1, 1], ["main_held", 2, 1], ["main_held", 3, 2],
		["final_rename", 1, 0], ["rotate", 1, 0], ["folder_frozen", 1, 0], ["folder_frozen", 2, 1],
		["main_held", -1, 0], ["main_held", -1, 1], ["main_held", -1, 3]])) -> void:
	if not _shim():
		return
	var model: String = c[0]
	SaveManager.set_profile(P)
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()
	GameState.add_currency("parts", BigNum.from_float(37.0))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	var lines: Array = []
	if model != "none":
		for l: String in models("profile.save")[model]:
			var parts := l.split(" ")
			if model == "folder_frozen":
				lines.append(l)
			else:
				lines.append("%s %s %d" % [parts[0], parts[1], int(c[1])])
	_rules(lines)
	assert_true(Homeward.travel_to_planet(1, null))
	for i: int in int(c[2]):
		GameState.add_currency("cubes", BigNum.from_float(100.0))  # progress made on Ochre
		SaveManager.save_game(false)
	if model == "folder_frozen" and int(c[1]) == 1:
		_rules([])
	_rules([])
	var dir := SaveManager.profile_dir(P)
	var on_disk := Array(DirAccess.get_files_at(dir))
	on_disk.sort()
	# A fresh launch: Continue.
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()
	var cont_world := CradleMode.world_name()
	var cont_worlds := CradleMode.worlds().size()
	SaveManager.load_game()
	var parts0 := GameState.get_currency("parts").to_float()
	if cont_world != "Ochre":
		assert_true(Homeward.travel_to_planet(1, null), "fly to Ochre again")
		assert_true(SaveManager.save_game(false))
	var slots := []
	for w: Dictionary in CradleMode.worlds():
		slots.append("%s@%d" % [str(w.get("name", "?")), int(w.get("slot", -1))])
	var row := "%s held=%d arrival_saves=%d | files=%s | Continue=%s (%d worlds, Parts %.0f) | after=%s Parts %.0f" % [
		model, int(c[1]), int(c[2]), on_disk, cont_world, cont_worlds, parts0, slots, GameState.get_currency("parts").to_float()]
	gut.p(row)
	var ochres := slots.filter(func(s: String) -> bool: return s.begins_with("Ochre")).size()
	assert_eq(ochres, 1, "one Ochre world listed")
	assert_eq(CradleMode.worlds().size(), 2, "Verdance + Ochre")
	# A committed Ochre checkpoint (slot_1.save) that the profile Continue read does not list: the
	# player's Ochre progress is unreachable and the retry flight builds a second Ochre with a
	# second arrival kit. Base 6762a034 does this when profile.save stays held for the session
	# (rows marked true); the O218 read diff flips exactly those rows.
	var orphan := cont_world != "Ochre" and on_disk.has("slot_1.save")
	var expect_orphan := model == "main_held" and int(c[1]) < 0 and int(c[2]) > 0 and not FIXED
	assert_eq(orphan, expect_orphan, "REPRODUCES on base: committed Ochre orphaned" if expect_orphan else "no orphaned Ochre")
