extends Node
## O125 driver. Profile 2 holds a two-planet campaign built with real production calls
## (SaveManager.save_game, Homeward.travel_to_planet, OrbitSites.prepare_arrival). Two
## profile.save images are captured: STALE (Verdance only, before the flight) and CURRENT
## (Verdance + Ochre, Ochre selected, heirloom/starseed/name markers). For every torn main
## state x every backup state the profile folder is rebuilt and four consumers are run,
## each from a pristine copy:
##   title_other  ProfileSlots.summary(2) while profile 1 is active (title / Profiles page)
##   title_active ProfileSlots.summary(2) right after profile 2 is reloaded (as the picker shows it)
##   cont         a fresh-launch Continue of profile 2 (reload_for_profile, read_continue_save, load_game)
##   ren_other    ProfileSlots.rename(2) from profile 1, then the files and a Continue
##   ren_active   ProfileSlots.rename(2) with profile 2 active (the live-profile branch), then the same
## Output: one JSON row per case to --o125-out.

const LaunchScene := preload("res://tools/opus/o125/launch_scene.gd")
const MAINS := ["ok", "missing", "tmp_only", "tmp_torn", "zero", "half", "garbage", "shape"]
const BAKS := ["current", "stale", "missing", "damaged"]
const P := 2  # the fixture profile
const Q := 1  # the other (active) profile

var _args: Dictionary = {}
var _slots: Dictionary = {}  # slot file name -> bytes
var _current: PackedByteArray
var _stale: PackedByteArray


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o125-"):
			_args[a.get_slice("=", 0).trim_prefix("--o125-")] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _dir() -> String:
	return SaveManager.profile_dir(P)


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not CradleMode.persist:
		push_error("[o125] persist is off: pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	for n: int in [Q, P]:
		var d := SaveManager.profile_dir(n)
		DirAccess.make_dir_recursive_absolute(d)
		for nm: String in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(nm))
	var seeded := await _seed()
	if seeded != 0:
		push_error("[o125] seed failed at step %d" % seeded)
		get_tree().quit(10)
		return
	var rows: Array = [{"copies": {"current": _describe_bytes(_current), "stale": _describe_bytes(_stale)},
		"slots": _slots.keys()}]
	for m: String in MAINS:
		for b: String in BAKS:
			rows.append(_case(m, b))
	var f := FileAccess.open(str(_args.get("out", "/tmp/o125.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, " "))
	f = null
	print("[o125] %d cases written" % (rows.size() - 1))
	get_tree().quit(0)


# --- fixture ---------------------------------------------------------------------------

func _seed() -> int:
	SaveManager.set_profile(P)
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()
	CradleMode.profile["name"] = "Pilot"
	(CradleMode.profile["heirlooms"] as Dictionary)["o125_marker"] = 3
	CradleMode.profile["starseeds"] = 7.0
	GameState.add_currency("cubes", BigNum.from_float(1000.0))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	GameState.stats["time_played"] = 3600.0
	if not SaveManager.save_game(false) or not CradleMode.save_profile():
		return 1
	_stale = FileAccess.get_file_as_bytes(CradleMode.profile_path())
	if await _fly(1) != 0:
		return 2
	GameState.add_currency("cubes", BigNum.from_float(12.0))
	GameState.stats["time_played"] = 1800.0
	(CradleMode.profile["heirlooms"] as Dictionary)["o125_marker"] = 5
	CradleMode.profile["starseeds"] = 9.0
	if not SaveManager.save_game(false) or not SaveManager.save_game(false) or not CradleMode.save_profile():
		return 3
	_current = FileAccess.get_file_as_bytes(CradleMode.profile_path())
	for nm: String in DirAccess.get_files_at(_dir()):
		if nm.begins_with("slot_"):
			_slots[nm] = FileAccess.get_file_as_bytes(_dir().path_join(nm))
	return 0


func _fly(k: int) -> int:
	var sc := LaunchScene.new()
	sc.launching = true
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	GameState.flags["arrived_from_rocket"] = true
	if not Homeward.travel_to_planet(k, get_tree()):
		return 20
	await get_tree().process_frame
	Loader.active = false
	get_tree().current_scene = null
	sc.queue_free()
	await get_tree().process_frame
	OrbitSites.prepare_arrival()
	return 0 if SaveManager.save_game(false) else 21


func _put(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)


func _garbage(n: int, s: int) -> PackedByteArray:
	var g := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	for i: int in maxi(n, 64):
		g.append(rng.randi() & 255)
	return g


## Rebuild profile 2's folder: the slot files as built, the profile copies as the case says.
func _restore(m: String, b: String) -> void:
	SaveManager.finish_write()
	for n: int in [Q, P]:
		var d := SaveManager.profile_dir(n)
		DirAccess.make_dir_recursive_absolute(d)
		for nm: String in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(nm))
	for nm: String in _slots:
		_put(_dir().path_join(nm), _slots[nm])
	var p := _dir().path_join(CradleMode.PROFILE_FILE)
	match m:
		"ok": _put(p, _current)
		"missing": pass
		"tmp_only": _put(p + ".tmp", _current)
		"tmp_torn": _put(p + ".tmp", _current.slice(0, _current.size() / 2))
		"zero": _put(p, PackedByteArray())
		"half": _put(p, _current.slice(0, _current.size() / 2))
		"garbage": _put(p, _garbage(_current.size(), 125))
		"shape":
			var f := FileAccess.open_compressed(p, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
			f.store_string(JSON.stringify({"version": 1, "name": "Pilot", "worlds": 3, "current": "x"}))
			f = null
	match b:
		"current": _put(p + ".bak", _current)
		"stale": _put(p + ".bak", _stale)
		"missing": pass
		"damaged": _put(p + ".bak", _garbage(_stale.size(), 7))


# --- consumers -------------------------------------------------------------------------

func _activate(n: int) -> void:
	SaveManager.finish_write()
	SaveManager.set_profile(n)
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()


func _card(s: Dictionary) -> Dictionary:
	return {"empty": bool(s.get("empty", false)), "unreadable": bool(s.get("unreadable", false)),
		"name": str(s.get("name", "")), "worlds": int(s.get("worlds", 0)), "world": str(s.get("world", "")),
		"time_s": float(s.get("time_s", 0.0)), "cubes": float(s.get("cubes", 0.0)), "parts": float(s.get("parts", 0.0))}


func _title_other() -> Dictionary:
	_activate(Q)
	return _card(ProfileSlots.summary(P))


func _continue() -> Dictionary:
	_activate(P)
	var title_active := _card(ProfileSlots.summary(P))
	var saved := CradleMode.read_continue_save()
	var shown := _card(ProfileSlots.summary_from(CradleMode.profile, saved, P))  # the Continue line's numbers
	var ok := not saved.is_empty() and SaveManager.load_game()
	var p: Dictionary = CradleMode.profile
	return {"title_active": title_active, "continue_card": shown, "ok": ok,
		"worlds": CradleMode.worlds().size(), "world": CradleMode.world_name(), "slot": SaveManager.slot,
		"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"name": str(p.get("name", "")), "heirloom": int((p.get("heirlooms", {}) as Dictionary).get("o125_marker", 0)),
		"starseeds": float(p.get("starseeds", 0.0))}


func _rename(active: bool) -> Dictionary:
	_activate(P if active else Q)
	var ok := ProfileSlots.rename(P, "Renamed")
	SaveManager.finish_write()
	var files := _profile_files()
	var after := _continue()
	return {"ok": ok, "files": files, "after": after}


func _profile_files() -> Dictionary:
	var out := {}
	var p := _dir().path_join(CradleMode.PROFILE_FILE)
	for ext: String in ["", ".tmp", ".bak", ".broken"]:
		if FileAccess.file_exists(p + ext):
			out["main" if ext == "" else ext.trim_prefix(".")] = _describe_file(p + ext)
	return out


## Known images are named by their bytes, and a cut-off prefix of one is junk by construction:
## Godot 4.7.2 can read a truncated ZSTD file back whole when a buffer with the same bytes was
## freed just before (see the report), so the probe must not decide this by reading.
func _describe_file(path: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(path)
	for img: PackedByteArray in [_current, _stale]:
		if b.size() < img.size() and img.slice(0, b.size()) == b:
			return {"junk": true, "torn": true}
	return _describe(SaveManager.read_dict(path))


func _describe_bytes(b: PackedByteArray) -> Dictionary:
	var tmp := "user://o125_probe.save"
	_put(tmp, b)
	var d := _describe(SaveManager.read_dict(tmp))
	DirAccess.remove_absolute(tmp)
	return d


## A copy: "junk" (unreadable or wrong-typed) or its worlds / markers.
func _describe(d: Dictionary) -> Dictionary:
	if d.is_empty() or not (d.get("worlds") is Array) or not (d.get("heirlooms", {}) is Dictionary):
		return {"junk": true}
	return {"worlds": (d["worlds"] as Array).size(), "current": int(d.get("current", 0)), "name": str(d.get("name", "")),
		"heirloom": int((d.get("heirlooms", {}) as Dictionary).get("o125_marker", 0)),
		"locker": d.has("locker"), "receipt": d.has(CradleMode.CampaignParts.KEY)}


func _case(m: String, b: String) -> Dictionary:
	_restore(m, b)
	var before := _profile_files()
	var t := _title_other()
	_restore(m, b)
	var c := _continue()
	_restore(m, b)
	var ro := _rename(false)
	_restore(m, b)
	var ra := _rename(true)
	_restore(m, b)
	var fl := _fly_after_continue()
	return {"main": m, "bak": b, "before": before, "title_other": t, "cont": c, "ren_other": ro, "ren_active": ra, "fly": fl}


## Continue, then fly to Ochre as the player would next: which slot it lands in, and the Parts.
func _fly_after_continue() -> Dictionary:
	_activate(P)
	if CradleMode.read_continue_save().is_empty() or not SaveManager.load_game():
		return {"ok": false}
	var parts := GameState.get_currency("parts").to_float()
	if Homeward.current_planet() == 1:
		return {"ok": true, "already_on_ochre": true, "slot": SaveManager.slot, "parts": parts}
	var sc := LaunchScene.new()
	sc.launching = true
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	var flew := Homeward.travel_to_planet(1, null)
	get_tree().current_scene = null
	sc.free()
	return {"ok": flew, "slot": SaveManager.slot, "parts_before": parts, "parts": GameState.get_currency("parts").to_float(),
		"worlds": CradleMode.worlds().size()}
