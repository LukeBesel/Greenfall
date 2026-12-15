extends GutTest
## F152 | A new pilot is named, and the game stops before the first checkpoint after the intro.
## Every point at which the reset can stop is tried on six starting profiles, then the player
## relaunches and continues, starts over in the same profile, or starts in another profile.
## No path may load or write over a save that belongs to someone else.
## Report: F152_REPORT=1. Real files in an isolated save folder (SaveManager.dev_dir).

const Run := preload("res://tools/fable/f152/first_run.gd")
const Parts := preload("res://systems/campaign_parts.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const SHAPES := ["empty folder", "named, never played", "one world", "two worlds", "two worlds and the old challenge slot", "first save cut off"]
const TARGET := 2
## The functions tools/fable/f152/first_run.gd follows step by step, as they read at e263ed9.
const SOURCE := {
	"_fresh_profile": "2c580fdd8fda3b0fb636ec6142b4e431", "reset_all": "f68026fcd297784c75070a364583333d", "write_dict": "947a0bf02b158f99224a027639f4d094", "delete_save": "bae51438c4866e697fe7688571820877",
}

var _state: Dictionary
var _previous: Array
var _root: String
var _faults: Array[String] = []
var _checks := 0
var _stage_last := false
var _refused := 0
var _old_slots: Array = []


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_fable_152_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	_root = SaveManager.root_dir()
	_faults = []
	_checks = 0
	_refused = 0


func after_each() -> void:
	SaveManager.finish_write()
	Run.wipe(_root)
	DirAccess.remove_absolute(_root)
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


# --- Starting profiles ---------------------------------------------------------------------

func _played_profile(n: int, pilot: String, worlds: int) -> void:
	Run.play_new(n, pilot)
	GameState.add_currency("parts", BigNum.from_float(41.0))
	Run.checkpoint(pilot)
	Run.checkpoint(pilot)  # a second save, so the slot has its backup beside it
	if worlds > 1:
		Homeward.travel_to_planet(1, null)
		Run.checkpoint(pilot)


## Profile 1 is a neighbour with a game in it, profile 3 is empty, profile 2 has `shape`.
## `active` is the profile the title opens on.
func _build(shape: int, active: int) -> Dictionary:
	Run.wipe(_root)
	CradleMode.profile = {}
	SaveManager.profile_slot = 3  # so the first play_new switches folders
	_played_profile(1, "Neighbour", 2)
	match shape:
		1:
			Run.play_new(TARGET, "Old")
		2:
			_played_profile(TARGET, "Old", 1)
		3, 4:
			_played_profile(TARGET, "Old", 2)
		5:
			Run.play_new(TARGET, "Old")
			GameState.flags["f152_owner"] = "Old"
			Run.staged_write(SaveManager.slot_path(), GameState.to_dict(), 0)
	if shape == 4:
		SaveManager.profile_slot = TARGET
		SaveManager.write_dict(SaveManager.slot_path(CradleMode.LEGACY_CHALLENGE_SLOT),
			{"version": GameState.SAVE_VERSION, "currencies": {}, "upgrades": {}, "stats": {}, "flags": {"f152_owner": "Challenge"}})
	SaveManager.set_profile(active)
	SaveManager.finish_write()
	return Run.snapshot(_root)


# --- Checks --------------------------------------------------------------------------------

func _fault(where: String, what: String) -> void:
	_faults.append("%s: %s" % [where, what])


func _slots() -> Array:
	var out := []
	for w: Dictionary in CradleMode.worlds():
		out.append(int(w.get("slot", 0)))
	return out


## Reading a cut-off file logs a JSON error in the engine. Those are expected here, others are not.
func _only_cut_file_errors() -> void:
	var other := 0
	for e: Variant in get_errors():
		if e.contains_text("Parse JSON failed") or e.contains_text("could not be read"):
			e.handled = true
		else:
			other += 1
	assert_eq(other, 0, "errors other than reading a cut-off file")


func _name() -> String:
	return str(CradleMode.profile.get("name", ""))


## Files that no step here may touch: the neighbour's profile and the old challenge slot.
func _others_kept(where: String, base: Dictionary, also: String = "") -> void:
	_checks += 1
	var now := Run.snapshot(_root)
	for prefix: String in ["p1/", "p%d/slot_9" % TARGET, also]:
		if prefix == "":
			continue
		var diff := Run.changed(Run.under(base, prefix), Run.under(now, prefix))
		if not diff.is_empty():
			_fault(where, "files changed that belong to someone else: %s" % [diff])


## After a relaunch: the profile on disk is either the old game, whole, or a new one that lists
## no world of the old game.
func _coherent(where: String, base: Dictionary, old_name: String, new_names: Array) -> void:
	_checks += 1
	var name := _name()
	if name == old_name:
		# The old game is whole: every world file as it was, and the profile lists the same worlds.
		# (The profile file itself may now be the copy that was the backup.)
		var now := Run.snapshot(_root)
		for rel: String in Run.under(base, "p%d/slot_" % TARGET):
			if not now.has(rel) or now[rel] != base[rel]:
				_fault(where, "the old profile is still listed but its file %s changed" % rel)
		if _slots() != _old_slots:
			_fault(where, "the old profile now lists slots %s, it listed %s" % [_slots(), _old_slots])
		return
	if not (name in new_names):
		_fault(where, "profile name is '%s'" % name)
	if CradleMode.profile.has(Parts.KEY) and not _stage_last:
		_fault(where, "a new profile carries the old game's Parts receipt")
	for w: Dictionary in CradleMode.worlds():
		var who := Run.owner_at(SaveManager.slot_path(int(w.get("slot", 0))))
		if who != "" and who != name and not (who == "unreadable" and _stage_last):
			_fault(where, "new profile '%s' lists slot %d, which holds a save of '%s'" % [name, int(w.get("slot", 0)), who])


## Continue, then the first checkpoint: nothing of another owner is loaded or written over.
func _continue_and_save(where: String, base: Dictionary, old_name: String, cut_first_save: bool) -> void:
	_checks += 1
	var name := _name()
	var loaded := Run.continue_game()
	if loaded == "?":
		# Refused only where the current world's one file is a cut-off temporary file.
		var path := SaveManager.slot_path()
		if FileAccess.file_exists(path) or not FileAccess.file_exists(path + ".tmp") or not SaveManager.read_world(path).is_empty():
			_fault(where, "Continue was refused")
		_refused += 1
		return
	if loaded != "" and loaded != name:
		_fault(where, "profile '%s' loaded a save of '%s'" % [name, loaded])
	var before := Run.checkpoint(name)
	if before != "" and before != name and not (before == "unreadable" and (_stage_last or (cut_first_save and name == old_name))):
		_fault(where, "the first checkpoint of '%s' went over a save of '%s'" % [name, before])
	_others_kept(where + " then Continue", base)


func _retry_same(where: String, base: Dictionary, pilot: String) -> int:
	_checks += 1
	if not Run.play_new(TARGET, pilot):
		_fault(where, "starting over was refused")
		return 0
	if _name() != pilot or CradleMode.worlds().size() != 1 or CradleMode.profile.has(Parts.KEY):
		_fault(where, "the retried profile is not fresh: %s" % [CradleMode.profile])
	if SaveManager.has_save():
		_fault(where, "the retried game starts on occupied slot %d" % SaveManager.slot)
	var before := Run.checkpoint(pilot)
	if before != "":
		_fault(where, "the retry's first checkpoint went over a save of '%s'" % before)
	Run.relaunch()
	var loaded := Run.continue_game()
	if loaded != pilot:
		_fault(where, "after the retry, Continue loaded '%s'" % loaded)
	_others_kept(where + " then start over", base)
	var left := 0  # old saves still in the folder that no profile lists
	for rel: String in Run.snapshot(_root):
		if rel.begins_with("p%d/slot_" % TARGET) and not rel.begins_with("p%d/slot_9" % TARGET) and rel.ends_with(".save"):
			if Run.owner_at(_root.path_join(rel)) != pilot:
				left += 1
	return left


func _retry_elsewhere(where: String, halted: Dictionary) -> void:
	_checks += 1
	if not Run.play_new(3, "Other"):
		_fault(where, "starting in the empty profile was refused")
		return
	var before := Run.checkpoint("Other")
	if before != "":
		_fault(where, "the empty profile's first checkpoint went over a save of '%s'" % before)
	_others_kept(where + " then play in profile 3", halted, "p%d/" % TARGET)


## Every stopping point of naming a pilot in profile TARGET, on one starting shape.
func _sweep(shape: int, active: int, deep: bool) -> Dictionary:
	var base := _build(shape, active)
	var old_name := "Old" if shape > 0 else ""
	Run.relaunch()
	SaveManager.set_profile(TARGET)
	CradleMode.reload_for_profile()
	_old_slots = _slots()
	var points: int = Run.staged_reset("New", -1)["points"]
	var names: Array = []
	var left_max := 0
	# The last two points are the first checkpoint itself, half written and whole.
	for k: int in points + 2:
		Run.restore(_root, base)
		Run.relaunch()
		SaveManager.set_profile(TARGET)
		CradleMode.reload_for_profile()
		var what := ""
		_stage_last = k >= points
		if _stage_last:
			Run.play_new(TARGET, "New")
			GameState.flags["f152_owner"] = "New"
			Run.staged_write(SaveManager.slot_path(), GameState.to_dict(), k - points)
			what = "first checkpoint, write stage %d" % (k - points)
		else:
			var r: Dictionary = Run.staged_reset("New", k)
			what = str((r["names"] as Array)[-1])
		names.append(what)
		var where := "%s, stopped at '%s'" % [SHAPES[shape], what]
		var halted := Run.snapshot(_root)
		Run.relaunch()
		_others_kept(where, base)
		_coherent(where, base, old_name, ["New"])
		_continue_and_save(where, base, old_name, shape == 5)
		Run.restore(_root, halted)
		Run.relaunch()
		left_max = maxi(left_max, _retry_same(where, base, "Retry"))
		Run.restore(_root, halted)
		Run.relaunch()
		_retry_elsewhere(where, halted)
		if not deep or _stage_last:
			continue
		# The retry stops too.
		Run.restore(_root, halted)
		Run.relaunch()
		var again: int = Run.staged_reset("Retry", -1)["points"]
		for j: int in again:
			Run.restore(_root, halted)
			Run.relaunch()
			var r2: Dictionary = Run.staged_reset("Retry", j)
			var where2 := "%s, then the retry stopped at '%s'" % [where, (r2["names"] as Array)[-1]]
			var halted2 := Run.snapshot(_root)
			Run.relaunch()
			_others_kept(where2, base)
			_coherent(where2, base, old_name, ["New", "Retry"])
			_continue_and_save(where2, base, old_name, shape == 5)
			Run.restore(_root, halted2)
			Run.relaunch()
			left_max = maxi(left_max, _retry_same(where2, base, "Third"))
	_stage_last = false
	return {"points": points + 2, "names": names, "left": left_max, "refused": _refused}


# --- Tests ---------------------------------------------------------------------------------

func test_the_followed_functions_are_the_ones_this_was_written_against() -> void:
	var now := Run.source_hashes()
	for fn: String in SOURCE:
		assert_eq(now[fn], SOURCE[fn], "%s changed since F152: read it against tools/fable/f152/first_run.gd staged_reset" % fn)


func test_a_full_staged_reset_leaves_what_the_real_reset_leaves() -> void:
	for shape: int in SHAPES.size():
		var base := _build(shape, 1)
		var sides := []
		for real: bool in [true, false]:
			Run.restore(_root, base)
			Run.relaunch()
			SaveManager.set_profile(TARGET)
			CradleMode.reload_for_profile()
			if real:
				assert_true(CradleMode.reset_all("New"))
			else:
				assert_false(Run.staged_reset("New", -1)["halted"])
			var files := {}
			for rel: String in Run.snapshot(_root):
				var d := SaveManager.read_dict(_root.path_join(rel))
				d.erase("saved_unix")
				files[rel] = d if rel.ends_with(".save") or rel.ends_with(".bak") else {}
			sides.append([files, CradleMode.profile.duplicate(true), SaveManager.slot])
		(sides[0][1] as Dictionary).erase("saved_unix")
		(sides[1][1] as Dictionary).erase("saved_unix")
		assert_eq(sides[0][0], sides[1][0], "%s: the same files with the same contents" % SHAPES[shape])
		assert_eq(sides[0][1], sides[1][1], "%s: the same profile in memory" % SHAPES[shape])
		assert_eq(sides[0][2], sides[1][2], "%s: the same world slot" % SHAPES[shape])
	_only_cut_file_errors()


func test_no_stopping_point_lets_a_retry_touch_another_owners_save() -> void:
	var total := 0
	for shape: int in SHAPES.size():
		var r := _sweep(shape, 1, true)
		total += int(r["points"])
		if OS.get_environment("F152_REPORT") != "":
			print("F152 | %s | %d stopping points | checks so far %d | faults so far %d | most old saves left unlisted after a retry: %d | Continue refused so far: %d" % [
				SHAPES[shape], r["points"], _checks, _faults.size(), r["left"], r["refused"]])
	for f: String in _faults.slice(0, 12):
		gut.p(f)
	assert_eq(_faults.size(), 0, "faults over %d stopping points and %d checks" % [total, _checks])
	assert_gt(_checks, 1000)
	_only_cut_file_errors()


func test_the_same_holds_when_the_title_opened_on_the_profile_being_reset() -> void:
	for shape: int in [1, 3, 5]:
		_sweep(shape, TARGET, false)
	for f: String in _faults.slice(0, 12):
		gut.p(f)
	assert_eq(_faults.size(), 0, "faults over %d checks" % _checks)
	assert_gt(_checks, 100)
	_only_cut_file_errors()


func test_a_first_checkpoint_cut_off_mid_write_blocks_continue_until_the_pilot_starts_over() -> void:
	var base := _build(0, 1)
	Run.relaunch()
	assert_true(Run.play_new(TARGET, "New"))
	GameState.flags["f152_owner"] = "New"
	Run.staged_write(SaveManager.slot_path(), GameState.to_dict(), 0)
	Run.relaunch()
	var card: Dictionary = ProfileSlots.summary(TARGET)
	var refused := not CradleMode.select_world(CradleMode.current_index())
	# Nothing of anyone's is lost, and starting over works.
	assert_true(Run.play_new(TARGET, "Again"))
	assert_false(SaveManager.has_save())
	assert_eq(Run.checkpoint("Again"), "")
	Run.relaunch()
	assert_eq(Run.continue_game(), "Again")
	assert_eq(Run.changed(Run.under(base, "p1/"), Run.under(Run.snapshot(_root), "p1/")), [] as Array[String])
	_only_cut_file_errors()
	if refused:
		pending("a pilot whose very first save was cut off sees an unreadable profile (card: unreadable=%s) and Continue is refused until they start over (docs/fable/F152.md)" % card.get("unreadable", false))


func test_the_checks_notice_a_planted_fault() -> void:
	# The state the reset is built to avoid, made by hand: a new name over the old game's world.
	var base := _build(2, 1)
	Run.relaunch()
	SaveManager.set_profile(TARGET)
	CradleMode.reload_for_profile()
	_old_slots = _slots()
	var planted: Dictionary = CradleMode.default_profile()
	planted["name"] = "New"
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), planted))
	Run.relaunch()
	_coherent("planted", base, "Old", ["New"])
	_continue_and_save("planted", base, "Old", false)
	assert_eq(_faults.size(), 3, "listed, loaded and written over: %s" % [_faults])
	_faults.clear()
