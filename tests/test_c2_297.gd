extends GutTest
## [C297] Pickup persistence through a reboot before the pickup's toast closes. Real compressed
## saves in a throwaway --save-dir profile (pattern of test_profile_rewards.gd). For every archive
## pickup path: baseline autosave S0, pickup (toast captured, still "open"), then
##   kill  : no further save, reload from disk -> key absent AND the source still offers it,
##   close : focus-out/close save (SaveManager._notification -> save_game()) -> key present once,
##   bg    : background autosave gathered right after the pickup, a second pickup before the write
##           finishes -> file holds exactly the gathered snapshot,
##   torn  : crash between the two renames (.tmp left, slot moved to .bak) -> load picks the .tmp.
## Evidence class: forced state on production static paths (no world, no Interactables).

const MAP := preload("res://tools/claude2/c296/archive_map.gd")
const FR := preload("res://systems/field_relics.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log"]

var _state: Dictionary
var _previous: Array
var _toasts: Array[String] = []


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "c2_297_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	GameState._income_log = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	_toasts.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	var folder := SaveManager.profile_dir(1)
	if DirAccess.dir_exists_absolute(folder):
		for name_: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(name_))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Tunes.file_override = {}


func _on_toast(text: String, _kind: String = "") -> void:
	_toasts.append(text)


## One pickup path: {name, take: Callable -> bool, has: Callable -> int (copies archived), offered: Callable -> bool}
func _cases() -> Array[Dictionary]:
	return [
		{"name": "treasure", "take": func() -> bool: return Treasures.keep("seed_tin"),
			"has": func() -> int: return (GameState.flags.get("treasures", []) as Array).count("seed_tin"),
			"offered": func() -> bool: return not Treasures.is_kept("seed_tin")},
		{"name": "base_cd", "take": func() -> bool: return Tunes.grant("fall_of_lm1"),
			"has": func() -> int: return (Tunes.st()["found"] as Array).count("fall_of_lm1"),
			"offered": func() -> bool: return "fall_of_lm1" in Tunes.cds_left("verdance") and not Treasures.is_kept("cd:fall_of_lm1")},
		{"name": "rubble_cd", "take": func() -> bool: return _rubble("glass_dunes"),
			"has": func() -> int: return (Tunes.st()["found"] as Array).count("glass_dunes"),
			"offered": func() -> bool: return "glass_dunes" in CdFinds.candidates("ochre", 1)},
		{"name": "relic_fare", "take": func() -> bool: return FR.reward("fare"),
			"has": func() -> int: return Codex.unlocked_list().count("relics:fare"),
			"offered": func() -> bool: return not Codex.is_unlocked("relics:fare")},
		{"name": "gnome_part", "take": func() -> bool: return not EggCollect.has_part("gnomes", 2) and EggCollect.add("gnomes", 2) >= 1,  # eggs.gd:775 guard
			"has": func() -> int: return EggCollect.parts("gnomes").count(2),
			"offered": func() -> bool: return not EggCollect.has_part("gnomes", 2)},
	]


func _rubble(id: String) -> bool:
	GameState.stats["hexes_cleaned"] = 100.0
	var got := ""
	for i: int in 40:
		got = CdFinds.roll("ochre", 1, 0.0 if i == 39 else 0.99, 0.0)
		if got != "":
			break
	return got == id and CdFinds.take(id)


func _base() -> void:
	assert_true(Tunes.find_first_cd(), "first CD (opens CD paths)")
	assert_true(SaveManager.save_game(false), "S0 autosave written")
	_toasts.clear()


func _reload() -> void:
	GameState.new_game()  # the process dies: memory is gone
	assert_true(SaveManager.load_game(), "reload from disk")


func _wallet() -> Dictionary:
	return GameState.to_dict()["currencies"]


func test_c297_kill_before_any_save_reverts_cleanly_and_the_source_returns() -> void:
	for c: Dictionary in _cases():
		before_each_case()
		_base()
		var w0 := _wallet()
		assert_true((c.take as Callable).call(), "%s taken" % c.name)
		assert_eq((c.has as Callable).call(), 1, "%s archived in memory" % c.name)
		assert_false((c.offered as Callable).call(), "%s source gone in memory" % c.name)
		_reload()
		assert_eq((c.has as Callable).call(), 0, "%s kill: not archived" % c.name)
		assert_true((c.offered as Callable).call(), "%s kill: source offered again (no loss)" % c.name)
		assert_eq(_wallet(), w0, "%s kill: wallet back to S0 with the key (no orphan reward)" % c.name)
		assert_true((c.take as Callable).call(), "%s retake after kill" % c.name)
		assert_eq((c.has as Callable).call(), 1, "%s once" % c.name)


func test_c297_close_save_while_toast_open_keeps_the_pickup_once() -> void:
	for c: Dictionary in _cases():
		before_each_case()
		_base()
		assert_true((c.take as Callable).call(), "%s taken" % c.name)
		var w1 := _wallet()
		SaveManager._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)  # the save a focus-out/close writes
		_reload()
		assert_eq((c.has as Callable).call(), 1, "%s close: archived once" % c.name)
		assert_false((c.offered as Callable).call(), "%s close: source not offered again" % c.name)
		assert_false((c.take as Callable).call(), "%s close: cannot be taken twice" % c.name)
		assert_eq(_wallet(), w1, "%s close: wallet kept, no repeat" % c.name)


func test_c297_background_autosave_is_a_snapshot_of_the_gather() -> void:
	_base()
	var cs := _cases()
	assert_true((cs[0].take as Callable).call())
	assert_true(SaveManager.save_game(true, true), "background autosave gathered")
	assert_true((cs[3].take as Callable).call(), "second pickup while the worker writes")
	SaveManager.finish_write()
	_reload()
	assert_eq((cs[0].has as Callable).call(), 1, "gathered pickup on disk")
	assert_eq((cs[3].has as Callable).call(), 0, "later pickup not raced into the file")
	assert_true((cs[3].offered as Callable).call(), "later pickup still offered")


func test_c297_crash_between_renames_recovers_the_tmp() -> void:
	_base()
	var cs := _cases()
	assert_true((cs[0].take as Callable).call())
	assert_true(SaveManager.save_game(false))
	var path := SaveManager.slot_path()
	# The crash point: old save rotated to .bak, the new one still named .tmp.
	DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)
	assert_eq(DirAccess.rename_absolute(path, path + ".tmp"), OK)
	_reload()
	assert_eq((cs[0].has as Callable).call(), 1, "torn rename: newest copy (.tmp) loads")


func test_c297_set_letter_flag_is_saved_before_the_letter_shows() -> void:
	# The last treasure of a planet: _kept -> _open_set_letter sets treasures_set_<pid> at once and
	# shows the letter 2.5 s later. A close/focus-out save in that window, then a crash or quit,
	# keeps the flag and the letter never pops (it stays readable on the shelf).
	_base()
	for d: Dictionary in Treasures.list("ochre"):
		Treasures.keep(str(d["id"]))
	var t := Treasures.new()
	t.planet = "ochre"
	add_child_autofree(t)
	t._open_set_letter()  # not awaited: the 2.5 s timer is "the toast still open"
	SaveManager._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_reload()
	assert_true(bool(GameState.flags.get("treasures_set_ochre", false)), "COUNTEREXAMPLE (low) the one-time letter is marked shown")
	assert_false(Treasures.set_doc("ochre").is_empty(), "the letter is still readable on the shelf")


func before_each_case() -> void:
	after_each()
	before_each()
