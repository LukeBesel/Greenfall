extends GutTest
## Saves in old shapes (tests/fixtures: the shapes of save versions 1, 3, 4 and 6, rebuilt from the
## code of that time) load into today's game, play, save and load again without losing money,
## Parts, robots, cleaned hexes, bases or story flags. Damaged files fall back to the backup.
## Settings written by an older build keep their values.
## Plays PLAY_S game seconds per save; GREENFALL_OLD_SAVE_S=60 for the full release check.
## Everything is in a scratch save folder (SaveManager.dev_dir), never the player's.

const DIR: String = "res://tests/fixtures/old_saves/"
const PLAY_S: float = 5.0

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override]
	_state = GameState.to_dict()


func before_each() -> void:
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = "old_saves_test"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.damage_notice = ""
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()


func after_each() -> void:
	await _close()
	SaveManager.enabled = false
	_wipe(SaveManager.root_dir())
	SaveManager.damage_notice = ""


func after_all() -> void:
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_state)
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _open() -> void:
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _world.get("planet") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for i: int in 10:
		await get_tree().physics_frame


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


func _play() -> void:
	var seconds: float = PLAY_S
	if OS.get_environment("GREENFALL_OLD_SAVE_S").is_valid_float():
		seconds = OS.get_environment("GREENFALL_OLD_SAVE_S").to_float()
	var until: float = float(GameState.stats.get("time_played", 0.0)) + seconds
	var t0: int = Time.get_ticks_msec()
	while float(GameState.stats.get("time_played", 0.0)) < until and Time.get_ticks_msec() - t0 < int(seconds * 4000.0) + 30000:
		get_tree().paused = false  # a story card may pause the game
		await get_tree().physics_frame
	assert_gte(float(GameState.stats.get("time_played", 0.0)), until, "the game ran for %d s" % int(seconds))


func _money(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _robots() -> Array:
	var out: Array = []
	var so: SliceOrbit = _world.get("orbit")
	for u: Dictionary in so.crews.crew.robots():
		out.append("%s %s t%d" % [u["name"], u["type"], int(u["tier"])])
	out.sort()
	return out


func _cleaned() -> int:
	return int(_world.get("field").cleaned_count)


## Base levels: the start site's, plus every other hub's.
func _bases() -> Dictionary:
	var out: Dictionary = {"start": int(GameState.world.get("hub_level", 1))}
	var hubs: Dictionary = (_world.get("orbit") as SliceOrbit).hub_states
	for k: Variant in hubs:
		if int((hubs[k] as Dictionary).get("level", 1)) > 1:
			out[str(k)] = int(hubs[k]["level"])
	return out


func _snap() -> Dictionary:
	return {"cubes": _money("cubes"), "parts": _money("parts"), "robots": _robots(), "cleaned": _cleaned(),
		"bases": _bases(), "flags": GameState.flags.keys()}


func _put(name: String) -> Dictionary:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(DIR + name)
	assert_gt(bytes.size(), 0, "fixture %s" % name)
	var f := FileAccess.open(SaveManager.slot_path(), FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return SaveManager.read_dict(SaveManager.slot_path())


func _robot_names(v: Variant, out: Array) -> void:
	if v is Dictionary:
		if v.has("type") and v.has("tier") and v.has("name"):
			out.append(str(v["name"]))
		for k: Variant in v:
			_robot_names(v[k], out)
	elif v is Array:
		for e: Variant in v:
			_robot_names(e, out)


## Story flags of the old file that later versions drop or rename on purpose.
const DROPPED_FLAGS: Array[String] = ["press_hopper", "ledger_act", "ledger_resolved", "ledger_relay_hub", "ledger_coupons", "rocket_ready_unix"]


func _round_trip(name: String) -> void:
	var raw: Dictionary = _put(name)
	await _open()
	var a: Dictionary = _snap()
	var cur: Dictionary = raw.get("currencies", {})
	for id: String in ["cubes", "parts"]:
		if cur.has(id):
			assert_gte(a[id], BigNum.from_serialized(cur[id]).to_float() - 0.5, "%s: %s kept" % [name, id])
	for flag: String in (raw.get("flags", {}) as Dictionary):
		if not flag in DROPPED_FLAGS:
			assert_has(a.flags, flag, "%s: story flag %s kept" % [name, flag])
	var names: Array = []
	_robot_names((raw.get("orbit", {}) as Dictionary).get("robots", {}), names)
	for n: String in names:
		assert_true(a.robots.any(func(r: String) -> bool: return r.begins_with(n + " ")), "%s: robot %s kept" % [name, n])
	var old_level: int = int((raw.get("world", {}) as Dictionary).get("hub_level", 1))
	assert_gte(int(a.bases.start), old_level, "%s: the start base keeps its level" % name)

	await _play()
	var b: Dictionary = _snap()
	assert_true(SaveManager.save_game(), "%s: saves" % name)
	var saved: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	assert_eq(int(saved.get("version", 0)), GameState.SAVE_VERSION)
	await _close()
	SaveManager.enabled = false  # the second load only reads
	GameState.new_game()
	SaveManager.enabled = true
	await _open()
	var c: Dictionary = _snap()
	gut.p("%s\n  loaded %s\n  played %s\n  again  %s" % [name, _short(a), _short(b), _short(c)])
	assert_gte(c.cubes, b.cubes - 0.5, "%s: money after a second load" % name)
	assert_gte(c.parts, b.parts - 0.5, "%s: Parts after a second load" % name)
	assert_eq(c.robots, b.robots, "%s: robots after a second load" % name)
	assert_gte(c.cleaned, b.cleaned, "%s: cleaned hexes after a second load" % name)
	assert_eq(c.bases, b.bases, "%s: bases after a second load" % name)
	for flag: String in b.flags:
		assert_has(c.flags, flag, "%s: flag %s after a second load" % [name, flag])


func _short(s: Dictionary) -> String:
	return "cubes %.0f parts %.0f robots %s cleaned %d bases %s flags %d" % [s.cubes, s.parts, str(s.robots), s.cleaned, str(s.bases), s.flags.size()]


func test_version_1_flat() -> void:
	await _round_trip("v1_flat_m0.save")


func test_version_3_flat_two_bases() -> void:
	await _round_trip("v3_flat_two_bases.save")


func test_version_4_flat_oldtown() -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/flat_v4_oldtown.save"), ProjectSettings.globalize_path(SaveManager.slot_path()))
	var raw: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	await _open()
	assert_gte(_money("cubes"), BigNum.from_serialized(raw.currencies.cubes).to_float() - 0.5)
	assert_gte(int(GameState.world.get("hub_level", 1)), int(raw.world.hub_level))
	assert_gt(_cleaned(), 0, "cleaned hexes carried onto the globe")
	await _play()
	var b: Dictionary = _snap()
	assert_true(SaveManager.save_game())
	await _close()
	GameState.new_game()
	await _open()
	var c: Dictionary = _snap()
	gut.p("v4 played %s\n  again %s" % [_short(b), _short(c)])
	assert_gte(c.cubes, b.cubes - 0.5)
	assert_gte(c.cleaned, b.cleaned)
	assert_eq(c.bases, b.bases)


func test_version_6_globe_with_planting() -> void:
	await _round_trip("v6_globe_planting.save")


# --- damaged files -----------------------------------------------------------

func _raw_write(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _whole(cubes: float) -> PackedByteArray:
	GameState.new_game()
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	var path: String = SaveManager.save_dir().path_join("probe.save")
	assert_true(SaveManager.write_dict(path, GameState.to_dict()))
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	GameState.new_game()
	return bytes


## The engine reports a corrupt file on the console: expected here.
func _expect_engine_errors() -> void:
	for e: Variant in get_errors():
		e.handled = true


func test_half_written_file_loads_the_backup_and_keeps_both() -> void:
	var good: PackedByteArray = _whole(700.0)
	var path: String = SaveManager.slot_path()
	var half: PackedByteArray = _whole(900.0)
	half = half.slice(0, half.size() / 2)
	_raw_write(path, half)
	_raw_write(path + SaveManager.BACKUP_EXT, good)
	assert_true(SaveManager.load_game())
	_expect_engine_errors()
	assert_almost_eq(_money("cubes"), 700.0, 0.5)
	assert_eq(FileAccess.get_file_as_bytes(path + SaveManager.BROKEN_EXT), half, "the damaged file is kept as it was")
	assert_eq(FileAccess.get_file_as_bytes(path), good, "the backup is the save now, unchanged")
	assert_ne(SaveManager.damage_notice, "", "the player is told")


func test_both_files_damaged_are_kept_through_later_saves() -> void:
	var path: String = SaveManager.slot_path()
	var junk := "not a save".to_utf8_buffer()
	var junk2 := "nor is this".to_utf8_buffer()
	_raw_write(path, junk)
	_raw_write(path + SaveManager.BACKUP_EXT, junk2)
	assert_false(SaveManager.load_game())
	_expect_engine_errors()
	assert_ne(SaveManager.damage_notice, "", "the player is told")
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	assert_eq(FileAccess.get_file_as_bytes(path + ".broken"), junk)
	assert_eq(FileAccess.get_file_as_bytes(path + ".broken.2"), junk2, "a later save never deletes the unreadable backup")


func test_a_half_written_tmp_never_replaces_a_good_save() -> void:
	var good: PackedByteArray = _whole(321.0)
	var path: String = SaveManager.slot_path()
	_raw_write(path, good)
	_raw_write(path + ".tmp", good.slice(0, 20))
	assert_true(SaveManager.load_game())
	assert_almost_eq(_money("cubes"), 321.0, 0.5)
	assert_eq(FileAccess.get_file_as_bytes(path), good)
	assert_eq(SaveManager.damage_notice, "")


# --- settings ----------------------------------------------------------------

func test_settings_from_an_older_build_survive() -> void:
	var path: String = "user://old_settings_test.cfg"
	var old := ConfigFile.new()  # an early build's keys only: on/off colour-blind and subtitle background
	old.set_value("audio", "master", 0.4)
	old.set_value("audio", "music", 0.2)
	old.set_value("ui", "colorblind", true)
	old.set_value("subtitles", "background", true)
	old.set_value("controls", "invert_y", true)
	old.set_value("controls", "mouse_sensitivity", 0.005)
	old.set_value("ui", "scale", 1.2)
	old.set_value("ui", "language", "de")
	old.save(path)
	var keep_path: String = Settings.settings_path
	Settings.settings_path = path
	var want := {"master_volume": 0.4, "music_volume": 0.2, "colorblind": true, "subtitle_background": true,
		"invert_y": true, "mouse_sensitivity": 0.005, "ui_scale": 1.2, "language": "de"}
	var before := {}
	for k: String in want:
		before[k] = Settings.get(k)
	for pass_: int in 2:
		Settings.load_settings()
		for k: String in want:
			assert_eq(Settings.get(k), want[k], "%s, load %d" % [k, pass_ + 1])
		Settings.save_settings()
	for k: String in before:
		Settings.set(k, before[k])
	Settings.settings_path = keep_path
	DirAccess.remove_absolute(path)
